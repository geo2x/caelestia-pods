"""Apple and Beats headsets by Bluetooth PnP product ID (vendor 0x004C).

A model missing here still works: noise modes are learned the first time the
headset reports one.
"""

APPLE = 0x004C
NOISE = {1: "off", 2: "anc", 3: "transparency", 4: "adaptive"}
NOISE_IDS = {v: k for k, v in NOISE.items()}

_STD = ("off", "transparency", "anc")
_ADAPT = ("off", "transparency", "adaptive", "anc")

# product: (name, noise modes, one battery instead of left/right/case)
MODELS = {
    0x2002: ("AirPods (1st gen)", (), False),
    0x200F: ("AirPods (2nd gen)", (), False),
    0x2013: ("AirPods (3rd gen)", (), False),
    0x2019: ("AirPods 4", (), False),
    0x201B: ("AirPods 4 (ANC)", _ADAPT, False),
    0x2030: ("AirPods 5", _ADAPT, False),
    0x2036: ("AirPods 5", _ADAPT, False),
    0x200E: ("AirPods Pro", _STD, False),
    0x2014: ("AirPods Pro 2", _ADAPT, False),
    0x2024: ("AirPods Pro 2", _ADAPT, False),
    0x2027: ("AirPods Pro 3", _ADAPT, False),
    0x200A: ("AirPods Max", _STD, True),
    0x201F: ("AirPods Max", _STD, True),
    0x2003: ("Powerbeats3", (), False),
    0x2005: ("BeatsX", (), False),
    0x2006: ("Beats Solo3", (), True),
    0x2009: ("Beats Studio3", _STD, True),
    0x200B: ("Powerbeats Pro", (), False),
    0x200C: ("Beats Solo Pro", _STD, True),
    0x200D: ("Powerbeats", (), False),
    0x2010: ("Beats Flex", (), False),
    0x2011: ("Beats Studio Buds", _STD, False),
    0x2012: ("Beats Fit Pro", _STD, False),
    0x2016: ("Beats Studio Buds +", _STD, False),
    0x2017: ("Beats Studio Pro", _STD, True),
}


def lookup(product):
    return MODELS.get(product, ("Apple headset", (), False))


def parse_modalias(modalias):
    """'bluetooth:v004Cp2011d0001' -> (0x004C, 0x2011), or None."""
    if not isinstance(modalias, str) or len(modalias) < 20:
        return None
    if not modalias.startswith("bluetooth:v") or modalias[15] != "p":
        return None
    try:
        return int(modalias[11:15], 16), int(modalias[16:20], 16)
    except ValueError:
        return None
