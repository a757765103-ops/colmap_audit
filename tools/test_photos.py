#!/usr/bin/env python3
"""Exercise the built-in gallery with a tiny, disposable COLMAP database."""
import base64
from contextlib import closing
import hashlib
import json
from pathlib import Path
import re
import sqlite3
import struct
import subprocess
import tempfile
import unittest

from build_cli import build_cli


# A 64 x 48 solid PNG. No field photographs or external packages are needed.
PNG = base64.b64decode(
    "iVBORw0KGgoAAAANSUhEUgAAAEAAAAAwCAIAAAAuKetIAAAAQ0lEQVR42u3PQQkAAAgEsMtl"
    "KXPY2gp+hcEKLNXzWgQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQErhblzVjTGrnXNwAAAABJRU5ErkJggg=="
)
NAMES = ["walk/a.png", "walk/转角 #2 & 100%.png", "walk/c.png", "walk/missing.png"]
STRIDE = 2147483647


def make_scene(root):
    folder = root / "原图 #100%"
    (folder / "walk").mkdir(parents=True)
    for name in NAMES[:3]:
        (folder / name).write_bytes(PNG)
    (root / "list.txt").write_text("\n".join(NAMES), encoding="utf-8")
    for model, rows in [("main", (0, 2)), ("other", (0, 3))]:
        directory = root / model
        directory.mkdir()
        (directory / "cameras.txt").write_bytes(b"1 PINHOLE 64 48 50 50 32 24\n")
        (directory / "images.txt").write_text(
            "".join(f"{j} 1 0 0 0 0 0 0 1 {NAMES[k]}\n12 20 1\n"
                    for j, k in enumerate(rows, 1)), encoding="utf-8")
        (directory / "points3D.txt").write_bytes(b"1 0 0 4 80 80 80 0.3 1 0 2 0\n")
    db = root / "验证.db"
    with closing(sqlite3.connect(db)) as conn, conn:
        conn.executescript("""
            CREATE TABLE cameras(camera_id INTEGER PRIMARY KEY,width INTEGER,height INTEGER);
            INSERT INTO cameras VALUES(5,64,48);
            CREATE TABLE images(image_id INTEGER PRIMARY KEY,name TEXT,camera_id INTEGER);
            CREATE TABLE keypoints(image_id INTEGER PRIMARY KEY, rows INTEGER,cols INTEGER,data BLOB);
            CREATE TABLE two_view_geometries(pair_id INTEGER PRIMARY KEY,rows INTEGER,cols INTEGER,data BLOB);
        """)
        # Deliberately unrelated image IDs, shuffled in capture order.
        for i, (ident, columns) in enumerate([(35, 2), (7, 6), (81, 4)]):
            conn.execute("INSERT INTO images VALUES(?,?,5)", (ident, NAMES[i]))
            data = b"".join(struct.pack(f"<{columns}f", 10*i+k+0.25, k+0.5, *([0]*(columns-2)))
                            for k in range(20))
            conn.execute("INSERT INTO keypoints VALUES(?,20,?,?)", (ident, columns, data))
        for a, b, n in [(7, 35, 18), (7, 81, 4), (35, 81, 1)]:
            blob = b"".join(struct.pack("<II", k, 19-k) for k in range(n))
            conn.execute("INSERT INTO two_view_geometries VALUES(?,?,2,?)", (a*STRIDE+b, n, blob))
    return folder, db


def review(html):
    return json.loads(re.search(r'<script type="application/json" id="photo-data".*?>(.*?)</script>',
                                html, re.S)[1])


class PhotosCLI(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.binary = build_cli()

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.work = Path(tmp.name).resolve()
        self.folder, self.db = make_scene(self.work)
        self.out = self.work / "报告.html"

    def render(self, *args, code=0, listed=True, folder=None):
        cmd = [self.binary, "analyze", "main", "--format", "html",
               "--images", folder or self.folder, "--output", self.out.name, *args]
        if listed:
            cmd.extend(["--manifest", "list.txt"])
        r = subprocess.run(cmd, cwd=self.work, capture_output=True, encoding="utf-8", timeout=15)
        self.assertEqual(r.returncode, code, r.stderr)
        self.assertEqual(r.stdout, "")
        if code == 2:
            self.assertFalse(self.out.exists())
            return r.stderr
        self.assertEqual(r.stderr, "")
        return self.out.read_text(encoding="utf-8")

    def test_name_join_overlap_missing_photo_and_reversed_indices(self):
        original = self.db.read_bytes()
        html = self.render("--also-model", "other", "--database", self.db, "--min-gap", "1", code=1)
        self.assertEqual(self.db.read_bytes(), original)
        self.assertNotIn(str(self.work), html)
        self.assertNotIn("data:image", html)
        self.assertIn("主模型质量报告", html)
        self.assertIn("50.0%", html)
        scripts = re.findall(r"<script>(.*?)</script>", html, re.S)
        self.assertEqual(len(scripts), 2)
        for script in scripts:
            h = base64.b64encode(hashlib.sha256(script.encode()).digest()).decode()
            self.assertIn(f"'sha256-{h}'", html)
        doc = review(html)
        self.assertEqual(doc["model_count"], 2)
        self.assertEqual(doc["folder"], self.folder.name)
        photos = doc["photos"]
        self.assertEqual([f["name"] for f in photos], NAMES)
        self.assertEqual([f["models"] for f in photos], [[0,1], [], [0], [1]])
        self.assertEqual([f["available"] for f in photos], [True,True,True,False])
        self.assertEqual([p["best"]["other"] for p in photos[:3]], [1,0,1])
        self.assertEqual([p["best"]["count"] for p in photos[:3]], [18,18,4])
        self.assertEqual(len(photos[1]["best"]["lines"]), 16)
        self.assertEqual(photos[0]["best"]["lines"][0], [19.25,19.5,10.25,0.5])
        self.assertEqual(photos[1]["best"]["lines"][0], [10.25,0.5,19.25,19.5])

    def test_no_manifest_or_database_and_unsafe_names(self):
        html = self.render(listed=False, code=3)
        self.assertIn("注册率未知", html)
        self.assertFalse(review(html)["database"])
        self.assertEqual([p["name"] for p in review(html)["photos"]], [NAMES[0],NAMES[2]])
        self.out.unlink()
        unsafe = ["bad/</script><img src=x>.png", "https:example.jpg", "x.svg"]
        (self.work/"list.txt").write_text("\n".join(unsafe),encoding="utf-8")
        html = self.render(code=1)
        self.assertNotIn("</script><img",html)
        photos = review(html)["photos"]
        self.assertEqual([p["name"] for p in photos],unsafe)
        self.assertFalse(any(p["available"] for p in photos))

    def test_no_verified_pairs_is_a_valid_report(self):
        with closing(sqlite3.connect(self.db)) as db, db:
            db.execute("DELETE FROM two_view_geometries")
        doc = review(self.render("--database", self.db))
        self.assertTrue(all(p.get("best") is None for p in doc["photos"]))

    def test_errors_leave_no_report_or_new_database(self):
        self.assertIn("IMAGE_DIR", self.render(code=2, folder="no-such-folder"))
        self.assertIn("DATABASE", self.render("--database","absent.db",code=2))
        self.assertFalse((self.work/"absent.db").exists())
        self.assertIn("DATABASE", self.render("--database","list.txt",code=2))
        self.assertIn("READ_FAILED",self.render("--also-model","absent",code=2))
        for change in [
            "UPDATE images SET name='unrelated.png'",
            "UPDATE keypoints SET cols=5",
            "UPDATE keypoints SET data=X'00'",
            "UPDATE two_view_geometries SET data=X'00'",
            "UPDATE two_view_geometries SET data=zeroblob(rows*8),cols=4",
            "UPDATE two_view_geometries SET rows=1,data=X'FFFFFFFF00000000'",
        ]:
            with self.subTest(change=change):
                old = self.db.read_bytes()
                with closing(sqlite3.connect(self.db)) as db, db:
                    db.execute(change)
                self.assertIn("DATABASE", self.render("--database",self.db,code=2))
                self.db.write_bytes(old)

    def test_symlink_outside_photo_folder(self):
        other = self.work / "outside.png"
        other.write_bytes(PNG)
        try:
            (self.folder / NAMES[3]).symlink_to(other)
        except OSError:
            self.skipTest("cannot create symlinks on this host")
        self.assertFalse(review(self.render())["photos"][3]["available"])


if __name__ == "__main__":
    unittest.main()
