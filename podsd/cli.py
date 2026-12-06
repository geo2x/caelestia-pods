"""pods: command-line client for caelestia-podsd."""

import json
import os
import socket
import sys

USAGE = "usage: pods [status | json | noise off|transparency|adaptive|anc | cycle | connect | disconnect]"


def _connect():
    base = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    try:
        s.connect(os.path.join(base, "caelestia-pods", "podsd.sock"))
    except OSError:
        sys.exit("caelestia-podsd is not running (systemctl --user start caelestia-podsd)")
    return s, s.makefile("r", encoding="utf-8")


def _batt(b):
    return "--" if not b else f"{b['level']}%" + (" charging" if b["charging"] else "")


def status(st):
    d = st["device"]
    if not st["powered"]:
        print("Bluetooth is off")
    if not d:
        print("no paired Apple or Beats headset")
        return
    print(f"{d['name']} ({d['model']}): {'connected' if d['connected'] else 'not connected'}")
    b = d["battery"]
    if d["single_battery"]:
        print(f"  battery {_batt(b['headset'] or b['left'] or b['right'])}")
    elif d["connected"]:
        print(f"  left {_batt(b['left'])}   right {_batt(b['right'])}   case {_batt(b['case'])}")
    if d["noise"]:
        print(f"  noise   {d['noise']}  ({', '.join(d['noise_modes'])})")


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    cmd = argv[0] if argv else "status"
    if cmd not in ("status", "json", "noise", "cycle", "connect", "disconnect") \
            or (cmd == "noise") != (len(argv) == 2) or len(argv) > 2:
        sys.exit(USAGE)
    s, f = _connect()
    st = json.loads(f.readline())
    if cmd == "status":
        return status(st)
    if cmd == "json":
        return print(json.dumps(st, indent=2))
    s.sendall(json.dumps({"cmd": cmd, "mode": argv[1] if len(argv) == 2 else None}).encode() + b"\n")
    for line in f:
        msg = json.loads(line)
        if msg["type"] == "reply":
            if msg["error"]:
                sys.exit(msg["error"])
            return


if __name__ == "__main__":
    main()
