"""Small, offline byte and identity checks for the material-plane converter."""
import base64
import json
from pathlib import Path
import tempfile
import unittest

from tools.worlds import convert_donor as donor


class DonorTest(unittest.TestCase):
    raw = bytes([7, 0, 0, 7, 5, 0, 0, 7, 5])
    labels = {"0": "empty", "5": "frost-block", "7": "steel-plate"}
    crop = bytes([5, 0, 7, 5])

    def options(self):
        return dict(size=[3, 3], crop=[1, 1, 2, 2], namespace="lab", source_id="01",
                    sha256=donor.digest(self.raw), crop_sha256=donor.digest(self.crop),
                    layer="effects", model="hand", orientation="west")

    def test_named_mapping_and_lossless_crop(self):
        with tempfile.TemporaryDirectory() as folder:
            source, labels, dest = (Path(folder) / name for name in ("part.u8", "labels.json", "out.json"))
            source.write_bytes(self.raw)
            labels.write_text(json.dumps(self.labels), encoding="utf-8")
            donor.main([str(source), str(dest), "--size", "3", "3", "--crop", "1", "1", "2", "2",
                        "--labels", str(labels), "--namespace", "lab", "--id", "01", "--layer", "effects",
                        "--model", "hand", "--orientation", "west", "--sha256", donor.digest(self.raw),
                        "--crop-sha256", donor.digest(self.crop)])
            part = json.loads(dest.read_bytes())
            self.assertEqual(part, donor.convert(self.raw, self.labels, **self.options()))
            self.assertEqual(source.read_bytes(), self.raw)
        self.assertEqual(part["id"], "lab/01")
        self.assertEqual(part["size"], [2, 2])
        self.assertEqual(part["ids"], [260, 0, 62, 260])
        self.assertEqual(part["material_sha256"], donor.digest(bytes([4, 1, 0, 0, 62, 0, 4, 1])))
        self.assertEqual(part["finish_sha256"], donor.digest(bytes(4)))
        original = part["legacy"]
        self.assertEqual(base64.b64decode(original["crop_u8_base64"]), self.crop)
        self.assertEqual(original["parent_sha256"], donor.digest(self.raw))
        self.assertEqual(original["mapping"]["5"], {"label": "frost-block", "id": 260})
        self.assertEqual(original["crop_xywh"], [1, 1, 2, 2])

    def test_refuse_unverified_conversions(self):
        for change in ({"crop": [1, 1, 3, 1]}, {"crop": [0, 0, 2, 2]}, {"size": [4, 3]},
                       {"sha256": donor.digest(self.crop)}, {"layer": "auto"}):
            with self.subTest(change=change), self.assertRaises(ValueError):
                donor.convert(self.raw, self.labels, **(self.options() | change))
        for labels in ({"0": "empty"}, self.labels | {"5": "invalid"}, self.labels | {"7": "empty"},
                       self.labels | {"0": "water"}, self.labels | {"5": "Frost Block"}):
            with self.subTest(labels=labels), self.assertRaises(ValueError):
                donor.convert(self.raw, labels, **self.options())
        with self.assertRaises(ValueError):
            json.loads('{"5":"sand","5":"steel-plate"}', object_pairs_hook=donor.unique)


if __name__ == "__main__":
    unittest.main()
