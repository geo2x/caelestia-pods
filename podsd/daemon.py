"""caelestia-podsd: Apple/Beats headset state on a local socket.

No network code. The only sockets opened are AF_BLUETOOTH (the headset) and
AF_UNIX (clients running as the same user).
"""

import fcntl
import json
import os
import socket
import sys
import threading
import time

import gi

gi.require_version("Gio", "2.0")
from gi.repository import GLib  # noqa: E402

from . import aap, adv, models  # noqa: E402
from .bluez import DEVICE, BlueZ  # noqa: E402

AAP_UUID = "74ec2172-0bad-4d01-8f77-997b2be0722a"
NEARBY_TTL = 12
MAX_CLIENTS = 8
MAX_LINE = 1024


def log(*a):
    print(*a, file=sys.stderr, flush=True)


def runtime_dir():
    base = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
    path = os.path.join(base, "caelestia-pods")
    os.makedirs(path, mode=0o700, exist_ok=True)
    st = os.lstat(path)
    if st.st_uid != os.getuid() or not os.path.isdir(path) or os.path.islink(path):
        raise SystemExit(f"refusing to use {path}")
    os.chmod(path, 0o700)
    return path


class Session:
    """One AAP connection. connect() blocks, so it runs on a worker thread."""

    def __init__(self, address, on_packet, on_closed):
        self.on_packet, self.on_closed = on_packet, on_closed
        self.sock = self.watch = None
        self.closed = False
        threading.Thread(target=self._connect, args=(address,), daemon=True).start()

    def _connect(self, address):
        s = socket.socket(socket.AF_BLUETOOTH, socket.SOCK_SEQPACKET, socket.BTPROTO_L2CAP)
        s.settimeout(8)
        try:
            s.connect((address, aap.PSM))
            for pkt in (aap.HANDSHAKE, aap.SET_FEATURES, aap.REQUEST_NOTIFICATIONS):
                s.send(pkt)
                time.sleep(0.15)
        except OSError as e:
            s.close()
            GLib.idle_add(self.close, str(e))
            return
        GLib.idle_add(self._ready, s)

    def _ready(self, s):
        if self.closed:
            s.close()
            return False
        s.setblocking(False)
        self.sock = s
        self.watch = GLib.io_add_watch(s.fileno(), GLib.PRIORITY_DEFAULT,
                                       GLib.IO_IN | GLib.IO_HUP | GLib.IO_ERR, self._read)
        self.on_packet(None)
        return False

    def _read(self, _fd, cond):
        try:
            data = self.sock.recv(aap.MAX_PACKET + 1) if cond & GLib.IO_IN else b""
        except BlockingIOError:
            return True
        except OSError:
            data = b""
        if not data:
            self.watch = None
            self.close("hangup")
            return False
        self.on_packet(data)
        return True

    def send(self, pkt):
        try:
            self.sock.send(pkt)
        except (OSError, AttributeError):
            self.close("send failed")

    def close(self, why):
        if self.closed:
            return False
        self.closed = True
        if self.watch:
            GLib.source_remove(self.watch)
        if self.sock:
            self.sock.close()
        self.on_closed(why)
        return False


class Daemon:
    def __init__(self):
        self.clients = {}
        self.session = None
        self.retry_at = self.retries = self.asked = 0
        self.scanning = self.push_queued = False
        self.nearby = None
        self.dev = self._blank()
        self.bz = BlueZ(self._changed)
        self._listen()
        self._changed(None, ())
        GLib.timeout_add_seconds(2, self._tick)

    @staticmethod
    def _blank():
        return {"path": None, "address": None, "name": None, "model": None,
                "product": None, "connected": False, "aap": False, "noise": None,
                "noise_modes": [], "single_battery": False,
                "battery": {"left": None, "right": None, "case": None, "headset": None}}

    def state(self):
        _, a = self.bz.adapter()
        n = self.nearby
        if n and time.monotonic() - n["seen"] > NEARBY_TTL:
            n = self.nearby = None
        return {"type": "state",
                "powered": bool(a.get("Powered")),
                "device": {k: v for k, v in self.dev.items() if k != "path"}
                if self.dev["address"] else None,
                "nearby": {k: v for k, v in n.items() if k != "seen"} if n else None}

    # BlueZ

    def _pick(self):
        best = None
        for path, p in self.bz.devices():
            ids = models.parse_modalias(p.get("Modalias"))
            apple = (ids and ids[0] == models.APPLE) or AAP_UUID in p.get("UUIDs", [])
            if p.get("Paired") and apple and (best is None or p.get("Connected")):
                best = (path, p, ids[1] if ids else None)
        return best

    def _changed(self, path, keys):
        if "ManufacturerData" in keys:
            self._advert(path)
        pick = self._pick()
        if not pick:
            self._drop_session("no headset")
            self.dev = self._blank()
        else:
            dpath, p, product = pick
            name, modes, single = models.lookup(product)
            if self.dev["path"] != dpath:
                self._drop_session("switched")
                self.dev = self._blank()
                self.dev.update(noise_modes=list(modes), single_battery=single)
            alias = p.get("Alias") or p.get("Name") or name
            self.dev.update(path=dpath, address=p.get("Address"), model=name,
                            product=product, connected=bool(p.get("Connected")),
                            name=alias[3:] if alias.startswith("LE-") else alias)
            if not self.dev["connected"]:
                self._drop_session("disconnected")
                self.dev.update(aap=False, noise=None,
                                battery=dict.fromkeys(self.dev["battery"]))
                self.retries = 0
        self._ensure_session()
        self._ensure_scan()
        self.push()

    def _advert(self, path):
        p = self.bz.objects.get(path, {}).get(DEVICE, {})
        raw = (p.get("ManufacturerData") or {}).get(models.APPLE)
        info = adv.parse(bytes(raw)) if raw is not None else None
        if not info or info["product"] != self.dev["product"]:
            return
        info["name"] = self.dev["name"]
        info["seen"] = time.monotonic()
        self.nearby = info

    def _ensure_scan(self):
        _, a = self.bz.adapter()
        want = bool(a.get("Powered")) and bool(self.dev["address"]) and not self.dev["aap"]
        if want != self.scanning:
            self.scanning = want
            self.bz.scan(want)

    # AAP

    def _ensure_session(self):
        d = self.dev
        if d["connected"] and not self.session and time.monotonic() >= self.retry_at:
            self.session = Session(d["address"], self._packet, self._closed)

    def _drop_session(self, why):
        if self.session:
            self.session.close(why)

    def _closed(self, why):
        log("AAP closed:", why)
        self.session = None
        self.dev["aap"] = False
        if self.dev["connected"]:
            self.retries += 1
            self.retry_at = time.monotonic() + min(30, 2 ** self.retries)
        self._ensure_scan()
        self.push()

    def _packet(self, data):
        d = self.dev
        if data is None:  # connected
            log("AAP up:", d["model"])
            d["aap"], self.retries, self.asked = True, 0, 0
            GLib.timeout_add(1500, self._ask_noise)
            self._ensure_scan()
        for ev, val in aap.parse(data) if data else ():
            if ev == "battery":
                d["battery"].update(val)
            elif ev == "noise":
                d["noise"] = models.NOISE[val]
                if d["noise"] not in d["noise_modes"]:
                    d["noise_modes"] = [m for m in ("off", "transparency", "adaptive", "anc")
                                        if m in d["noise_modes"] or m == d["noise"]]
        self.push()

    def _ask_noise(self):
        # Some firmware only reports the current mode after a second request.
        d = self.dev
        if not (self.session and d["aap"]) or d["noise"] or not d["noise_modes"] or self.asked >= 3:
            return False
        self.asked += 1
        self.session.send(aap.REQUEST_NOTIFICATIONS)
        return True

    def _tick(self):
        self._ensure_session()
        if self.nearby and time.monotonic() - self.nearby["seen"] > NEARBY_TTL:
            self.nearby = None
            self.push()
        return True

    # commands

    def command(self, cmd, arg):
        d = self.dev
        if cmd == "status":
            return None
        if cmd in ("connect", "disconnect"):
            if not d["path"]:
                return "no paired headset"
            self.retry_at = 0
            self.bz.call(d["path"], DEVICE, cmd.capitalize())
            return None
        if cmd == "cycle":
            modes = [m for m in d["noise_modes"] if m != "off"] or d["noise_modes"]
            if not modes:
                return "no noise control"
            i = modes.index(d["noise"]) + 1 if d["noise"] in modes else 0
            cmd, arg = "noise", modes[i % len(modes)]
        if cmd == "noise":
            if arg not in models.NOISE_IDS:
                return "unknown mode"
            if not (self.session and d["aap"]):
                return "not connected"
            if arg not in d["noise_modes"]:
                return "not supported by this headset"
            self.session.send(aap.set_noise_mode(models.NOISE_IDS[arg]))
            return None
        return "unknown command"

    # local socket: one JSON object per line each way

    def _listen(self):
        path = os.path.join(runtime_dir(), "podsd.sock")
        if os.path.exists(path):
            os.unlink(path)
        srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        old = os.umask(0o177)
        try:
            srv.bind(path)
        finally:
            os.umask(old)
        srv.listen(4)
        srv.setblocking(False)
        self.srv = srv
        GLib.io_add_watch(srv.fileno(), GLib.PRIORITY_DEFAULT, GLib.IO_IN, self._accept)

    def _accept(self, *_):
        try:
            conn, _ = self.srv.accept()
        except OSError:
            return True
        cred = conn.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12)
        if int.from_bytes(cred[4:8], sys.byteorder) != os.getuid() or len(self.clients) >= MAX_CLIENTS:
            conn.close()
            return True
        conn.setblocking(False)
        fd = conn.fileno()
        watch = GLib.io_add_watch(fd, GLib.PRIORITY_DEFAULT,
                                  GLib.IO_IN | GLib.IO_HUP | GLib.IO_ERR, self._client)
        self.clients[fd] = [conn, b"", watch]
        self._send(fd, self.state())
        return True

    def _client(self, fd, cond):
        c = self.clients.get(fd)
        if not c:
            return False
        try:
            data = c[0].recv(MAX_LINE) if cond & GLib.IO_IN else b""
        except BlockingIOError:
            return True
        except OSError:
            data = b""
        c[1] += data
        if not data or len(c[1]) > MAX_LINE:
            self._drop(fd, keep_watch=False)
            return False
        while b"\n" in c[1] and fd in self.clients:
            line, c[1] = c[1].split(b"\n", 1)
            try:
                msg = json.loads(line)
                err = self.command(msg.get("cmd"), msg.get("mode"))
            except (ValueError, AttributeError, TypeError):
                err = "bad request"
            self._send(fd, {"type": "reply", "error": err})
        return fd in self.clients

    def _send(self, fd, obj):
        c = self.clients.get(fd)
        if c:
            try:
                c[0].sendall(json.dumps(obj, separators=(",", ":")).encode() + b"\n")
            except OSError:
                self._drop(fd)

    def _drop(self, fd, keep_watch=True):
        c = self.clients.pop(fd, None)
        if c:
            if keep_watch:
                GLib.source_remove(c[2])
            c[0].close()

    def push(self):
        if not self.push_queued:
            self.push_queued = True
            GLib.timeout_add(50, self._flush)

    def _flush(self):
        self.push_queued = False
        state = self.state()
        for fd in list(self.clients):
            self._send(fd, state)
        return False


def main():
    lock = open(os.path.join(runtime_dir(), "podsd.lock"), "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        raise SystemExit("caelestia-podsd is already running")
    Daemon()
    loop = GLib.MainLoop()
    for sig in (2, 15):
        GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, sig, loop.quit)
    loop.run()


if __name__ == "__main__":
    main()
