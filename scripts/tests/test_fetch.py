"""python3 -m unittest discover -s scripts/tests"""
import hashlib
import io
import json
import sys
import tarfile
import tempfile
import unittest
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import fetch


class FetchTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.source = self.root / "source.bin"

    def entry(self, data: bytes, **extra) -> dict:
        self.source.write_bytes(data)
        return {"url": self.source.as_uri(), "sha256": hashlib.sha256(data).hexdigest(), "dest": "out/file", **extra}

    def test_download_then_reuse(self):
        e = self.entry(b"modele")
        self.assertEqual(fetch.fetch_file(e, self.root), "téléchargé")
        self.assertEqual((self.root / "out/file").read_bytes(), b"modele")
        self.source.unlink()
        self.assertEqual(fetch.fetch_file(e, self.root), "déjà présent")

    def test_corrupted_local_file_is_replaced(self):
        e = self.entry(b"modele")
        fetch.fetch_file(e, self.root)
        (self.root / "out/file").write_bytes(b"abime")
        self.assertEqual(fetch.fetch_file(e, self.root), "téléchargé")
        self.assertEqual((self.root / "out/file").read_bytes(), b"modele")

    def test_wrong_checksum_leaves_nothing(self):
        e = self.entry(b"pirate") | {"sha256": "0" * 64}
        with self.assertRaises(fetch.ChecksumError):
            fetch.fetch_file(e, self.root)
        self.assertEqual(list((self.root / "out").iterdir()), [])

    def test_zip_keeps_only_listed_files(self):
        buffer = io.BytesIO()
        with zipfile.ZipFile(buffer, "w") as z:
            z.writestr("garde.txt", "a")
            z.writestr("jette.txt", "b")
        fetch.fetch_file(self.entry(buffer.getvalue(), extract=True, only=["garde.txt"]), self.root)
        self.assertTrue((self.root / "out/file/garde.txt").is_file())
        self.assertFalse((self.root / "out/file/jette.txt").exists())

    def test_tar_cannot_escape_destination(self):
        buffer = io.BytesIO()
        with tarfile.open(fileobj=buffer, mode="w:gz") as t:
            t.addfile(tarfile.TarInfo("../../evade.txt"), io.BytesIO())
        with self.assertRaises(tarfile.OutsideDestinationError):
            fetch.fetch_file(self.entry(buffer.getvalue(), extract=True), self.root)
        self.assertFalse((self.root / "evade.txt").exists())

    def test_manifest_is_complete(self):
        manifest = json.loads(fetch.MANIFEST.read_text(encoding="utf-8"))
        for e in manifest["files"]:
            with self.subTest(e["name"]):
                self.assertRegex(e["sha256"], r"^[0-9a-f]{64}$")
                self.assertTrue(e["url"].startswith("https://"))
                self.assertTrue(e["license"])


if __name__ == "__main__":
    unittest.main()
