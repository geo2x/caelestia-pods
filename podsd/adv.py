"""Apple proximity-pairing advert (manufacturer 0x004C, type 0x07).

Headsets broadcast it whenever the case is open. It carries the model and
battery in 10 percent steps. The trailing 16 bytes are encrypted and ignored.
"""


def _pct(nibble):
    return None if nibble > 10 else nibble * 10


def parse(data):
    if not isinstance(data, (bytes, bytearray)) or not 11 <= len(data) <= 64:
        return None
    if data[0] != 0x07 or data[2] == 0x00:  # 0x00: pairing-mode layout
        return None
    status, pods, flags_case = data[5], data[6], data[7]
    flipped = not status & 0x20  # right bud is primary: nibbles swap
    lo, hi = pods & 0x0F, pods >> 4
    left, right = (hi, lo) if flipped else (lo, hi)
    flags = flags_case >> 4
    return {
        "product": data[3] | data[4] << 8,
        "left": _pct(left),
        "right": _pct(right),
        "case": _pct(flags_case & 0x0F),
        "left_charging": bool(flags & (0x02 if flipped else 0x01)),
        "right_charging": bool(flags & (0x01 if flipped else 0x02)),
        "case_charging": bool(flags & 0x04),
    }
