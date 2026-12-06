import os
import random
import sys
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from podsd import aap, adv, models  # noqa: E402

H = bytes.fromhex


class Aap(unittest.TestCase):
    def test_battery_captured_from_studio_buds(self):
        (ev, b), = aap.parse(H("04000400040003040164020102016400010801000401"))
        self.assertEqual(ev, "battery")
        self.assertEqual(b["left"], {"level": 100, "charging": False})
        self.assertEqual(b["right"], {"level": 100, "charging": False})
        self.assertIsNone(b["case"])  # status 04: case not connected

    def test_charging(self):
        (_, b), = aap.parse(H("040004000400010801370101"))
        self.assertEqual(b["case"], {"level": 55, "charging": True})

    def test_noise_round_trip(self):
        for mode in (1, 2, 3, 4):
            self.assertEqual(aap.parse(aap.set_noise_mode(mode)), [("noise", mode)])
        self.assertEqual(aap.set_noise_mode(2), H("0400040009000d02000000"))
        with self.assertRaises(ValueError):
            aap.set_noise_mode(9)

    def test_ignored(self):
        for pkt in ("0400040009001605050000", "01000400000001000200000007fa60f",
                    "040004000800010001", "0400040009000d09000000", "04000400040000"):
            self.assertEqual(aap.parse(H(pkt) if len(pkt) % 2 == 0 else pkt), [])

    def test_garbage(self):
        for bad in (b"", b"\x04", None, "x", b"\x04\x00\x04\x00\x04\x00" + b"\xff" * 2000):
            self.assertEqual(aap.parse(bad), [])

    def test_fuzz(self):
        rng = random.Random(1)
        for _ in range(100000):
            body = rng.randbytes(rng.randint(0, 40))
            if rng.random() < 0.8:
                body = H("04000400") + bytes([rng.choice((4, 9)), 0]) + body
            for ev, val in aap.parse(body):
                if ev == "battery":
                    for v in val.values():
                        self.assertTrue(v is None or 0 <= v["level"] <= 100)
                else:
                    self.assertIn(val, models.NOISE)


class Advert(unittest.TestCase):
    def test_studio_buds(self):
        data = bytes([0x07, 0x19, 0x01, 0x11, 0x20, 0x20, 0x98, 0x0F, 0, 1, 0]) + bytes(16)
        info = adv.parse(data)
        self.assertEqual(models.lookup(info["product"])[0], "Beats Studio Buds")
        self.assertEqual((info["left"], info["right"], info["case"]), (80, 90, None))

    def test_right_primary_swaps(self):
        data = bytes([0x07, 0x19, 0x01, 0x11, 0x20, 0x00, 0x98, 0x15, 0, 1, 0]) + bytes(16)
        info = adv.parse(data)
        self.assertEqual((info["left"], info["right"], info["case"]), (90, 80, 50))
        self.assertTrue(info["right_charging"])

    def test_rejects(self):
        for bad in (b"\x07", bytes(20), bytes([7, 0x19, 0] + [0] * 20), None):
            self.assertIsNone(adv.parse(bad))

    def test_fuzz(self):
        rng = random.Random(2)
        for _ in range(100000):
            info = adv.parse(b"\x07" + rng.randbytes(rng.randint(0, 70)))
            if info:
                for k in ("left", "right", "case"):
                    self.assertTrue(info[k] is None or 0 <= info[k] <= 100)


class Models(unittest.TestCase):
    def test_modalias(self):
        self.assertEqual(models.parse_modalias("bluetooth:v004Cp2011d0001"), (0x4C, 0x2011))
        for bad in ("", None, "usb:v004Cp2011d0001xxxx", "bluetooth:v004Cx2011d0001",
                    "bluetooth:vZZZZp2011d0001"):
            self.assertIsNone(models.parse_modalias(bad))

    def test_studio_buds(self):
        self.assertEqual(models.lookup(0x2011), ("Beats Studio Buds", ("off", "transparency", "anc"), False))
        self.assertEqual(models.lookup(0xFFFF)[1], ())


if __name__ == "__main__":
    unittest.main()
