"""Apple Accessory Protocol over L2CAP PSM 0x1001: just battery and noise control.

parse() never raises. Every byte here comes off the radio.
"""

PSM = 0x1001
MAX_PACKET = 1024

HANDSHAKE = bytes.fromhex("00000400010002000000000000000000")
SET_FEATURES = bytes.fromhex("040004004d00ff00000000000000")
REQUEST_NOTIFICATIONS = bytes.fromhex("040004000f00ffffffff")

_HDR = b"\x04\x00\x04\x00"
_COMPONENTS = {0x01: "headset", 0x02: "right", 0x04: "left", 0x08: "case"}
_CHARGING, _DISCONNECTED = 0x01, 0x04


def set_noise_mode(mode):
    if mode not in (1, 2, 3, 4):
        raise ValueError("bad noise mode")
    return _HDR + bytes([0x09, 0x00, 0x0D, mode, 0x00, 0x00, 0x00])


def parse(pkt):
    """Return a list of ("battery", {...}) and ("noise", 1..4) events."""
    if not isinstance(pkt, (bytes, bytearray)) or not 6 < len(pkt) <= MAX_PACKET:
        return []
    if pkt[:4] != _HDR or pkt[5] != 0:
        return []
    op, body = pkt[4], pkt[6:]
    if op == 0x09 and len(body) >= 2 and body[0] == 0x0D and body[1] in (1, 2, 3, 4):
        return [("noise", body[1])]
    if op == 0x04:
        return _battery(body)
    return []


def _battery(body):
    count = body[0]
    if not 0 < count <= 4 or len(body) < 1 + count * 5:
        return []
    out = {}
    for i in range(count):
        comp, _, level, status, _ = body[1 + i * 5: 6 + i * 5]
        name = _COMPONENTS.get(comp)
        if name is None or level > 100:
            continue
        out[name] = None if status == _DISCONNECTED else {
            "level": level, "charging": status == _CHARGING}
    return [("battery", out)] if out else []
