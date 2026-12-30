#!/usr/bin/env python3
"""Exercise a real native executable on file, process and serialization boundaries."""
import base64
import hashlib
import json
import re
from pathlib import Path
import subprocess
import tempfile
import unittest

from build_cli import ROOT, build_cli


class AnalyzeCLI(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.binary = build_cli()

    def run_analysis(self, *args, code):
        result = subprocess.run(
            [self.binary, "analyze", *args], cwd=ROOT,
            capture_output=True, timeout=15, encoding="utf-8",
        )
        self.assertEqual(result.returncode, code, result)
        if code == 2:
            self.assertEqual(result.stdout, "")
            return result.stderr
        self.assertEqual(result.stderr, "")
        return result.stdout

    def diagnostic(self, *args):
        obj = json.loads(self.run_analysis(*args, "--format", "json", code=2))
        self.assertEqual(obj["status"], "error")
        self.assertTrue(obj["message"].strip())
        self.assertNotIn("counts", obj)
        return obj

    def test_help_and_invalid_arguments(self):
        self.assertIn("--min-gap", self.run_analysis("--help", code=0))
        for flags in [("--min-gap", "0"), ("--min-gap", "1.5"), ("--manifest",),
                      ("--invalid", "x"), ("--format", "text")]:
            with self.subTest(flags=flags):
                obj = self.diagnostic("fixtures/gap", *flags)
                self.assertEqual(obj["code"], "BAD_ARGS")
                self.assertIsNone(obj["line"])

    def test_standalone_html_preserves_status_and_limits_scripts(self):
        args = ("fixtures/gap", "--format", "html")
        html = self.run_analysis(*args, "--manifest", "fixtures/lists/all8.txt", code=1)
        self.assertTrue(html.startswith("<!doctype html>"))
        self.assertIn("62.5%", html)
        self.assertIn("walk/0003.jpg", html)
        self.assertIn("walk/0005.jpg", html)
        self.assertEqual(html.count('class="miss"'), 3)
        self.assertIn("default-src 'none'", html)
        scripts = re.findall(r"<script>(.*?)</script>", html, re.S)
        self.assertEqual(len(scripts), 1)
        digest = base64.b64encode(hashlib.sha256(scripts[0].encode()).digest()).decode()
        self.assertIn(f"script-src 'sha256-{digest}'", html)
        self.assertNotRegex(html, r"\s(src|href)=")
        partial = self.run_analysis(*args, code=3)
        self.assertIn("注册率未知", partial)
        self.assertEqual(scripts, re.findall(r"<script>(.*?)</script>", partial, re.S))
        self.assertIn("100.0%", self.run_analysis(
            *args, "--manifest", "fixtures/lists/registered.txt", code=0))

    def test_new_report_only_after_validation_and_never_overwrite(self):
        with tempfile.TemporaryDirectory() as folder:
            dest = Path(folder) / "检查 1.html"
            flags = ("--output", dest, "--format", "html")
            error = self.run_analysis("fixtures/broken_track", *flags, code=2)
            self.assertIn("TRACK_MISMATCH", error)
            self.assertFalse(dest.exists())
            args = ("fixtures/gap", "--manifest", "fixtures/lists/all8.txt")
            self.assertEqual(self.run_analysis(*args, *flags, code=1), "")
            saved = dest.read_bytes()
            self.assertEqual(saved.decode(), self.run_analysis(*args, "--format", "html", code=1))
            diagnostic = self.diagnostic("fixtures/gap", "--output", dest)
            self.assertEqual(diagnostic["code"], "WRITE_FAILED")
            self.assertEqual(diagnostic["file"], dest.name)
            self.assertEqual(saved, dest.read_bytes())
            target = Path(folder) / "output.json"
            self.assertEqual(self.run_analysis("fixtures/gap", "--format", "json",
                                               "--output", target, code=3), "")
            self.assertEqual(json.loads(target.read_bytes())["status"], "partial")

    def test_text_reports_and_exit_codes(self):
        args = ("fixtures/gap", "--manifest", "fixtures/lists/all8.txt")
        text = self.run_analysis(*args, code=1)
        self.assertIn("Matched 5/8 (62.5%)", text)
        self.assertIn("Missing 3-5: walk/0003.jpg .. walk/0005.jpg", text)
        self.assertIn("LONG_GAP", text)
        relaxed = self.run_analysis(*args, "--min-gap", "4", code=0)
        self.assertIn("Missing 3-5", relaxed)
        self.assertNotIn("LONG_GAP", relaxed)
        partial = self.run_analysis("fixtures/gap", code=3)
        self.assertIn("NO_MANIFEST", partial)
        self.assertNotIn("Matched", partial)
        error = self.run_analysis("fixtures/broken_track", code=2)
        self.assertIn("points3D.txt:2: TRACK_MISMATCH", error)
        for context in ["101", "image 11", "index 0", "-1"]:
            self.assertIn(context, error)

    def test_missing_binary_only_and_mixed_exports(self):
        with tempfile.TemporaryDirectory() as folder:
            model = Path(folder)
            obj = self.diagnostic(model)
            self.assertEqual((obj["code"], obj["file"]), ("READ_FAILED", "cameras.txt"))
            self.assertNotIn(folder, str(obj))
            for stem in ["cameras", "images", "points3D"]:
                (model / (stem + ".bin")).write_bytes(b"")
            self.assertEqual(self.diagnostic(model)["code"], "BINARY_ONLY")
            (model / "cameras.txt").write_bytes(b"")
            obj = self.diagnostic(model)
            self.assertEqual((obj["code"], obj["file"]), ("READ_FAILED", "images.txt"))
            (model / "images.txt").write_bytes(b"")
            self.assertEqual(self.diagnostic(model)["file"], "points3D.txt")

    def test_bad_manifest_is_distinct_from_no_manifest(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "capture list.txt"
            args = ("fixtures/gap", "--manifest", path)
            self.assertEqual(self.diagnostic(*args)["code"], "READ_FAILED")
            path.write_bytes(b"")
            obj = self.diagnostic(*args)
            self.assertEqual((obj["code"], obj["file"]), ("EMPTY_MANIFEST", path.name))
            path.write_bytes(b"first.jpg\r\n../second.jpg")
            self.assertEqual(self.diagnostic(*args)["line"], 2)

    def test_unicode_names_large_ids_and_repeated_output(self):
        with tempfile.TemporaryDirectory() as folder:
            model = Path(folder) / "文本模型 1"
            model.mkdir()
            name = '航带 A/图 "一".jpg'
            (model / "cameras.txt").write_bytes(b"1 PINHOLE 32 32 5 5 16 16\n")
            (model / "images.txt").write_bytes(
                (f"\ufeff4000000000 1 0 0 0 0 0 0 1 {name}\r\n"
                 "0 0 -1 1 1 9007199254740992 2 2 9007199254740993\r\n").encode()
            )
            p1 = "9007199254740992 0 0 1 1 2 3 0.5 4000000000 1\n"
            p2 = "9007199254740993 1 0 1 1 2 3 0.75 4000000000 2\n"
            points = model / "points3D.txt"
            points.write_bytes((p2 + p1).encode())
            manifest = model / "清单.txt"
            manifest.write_bytes(("./" + name).encode())
            args = (model, "--format", "json", "--manifest", manifest)
            out = self.run_analysis(*args, code=0)
            self.assertEqual(self.run_analysis(*args, code=0), out)
            points.write_bytes((p1 + p2).encode())
            self.assertEqual(self.run_analysis(*args, code=0), out)
            report = json.loads(out)
            self.assertEqual(report["images"], [
                {"id": "4000000000", "name": name, "observations": 2},
            ])
            self.assertEqual(report["registration"]["matched"], 1)
            self.assertEqual(report["error_px"]["mean"], 0.625)

    def test_long_observation_line_and_terminal_empty_record(self):
        with tempfile.TemporaryDirectory() as folder:
            model = Path(folder)
            (model / "cameras.txt").write_bytes(b"1 SIMPLE_PINHOLE 64 64 20 32 32\n")
            (model / "images.txt").write_bytes(
                b"1 1 0 0 0 0 0 0 1 first.jpg\n" + b"1 1 -1 " * 10000 +
                b"1 2 99\n2 1 0 0 0 0 0 0 1 last.jpg\n\n"
            )
            (model / "points3D.txt").write_bytes(b"99 1 1 1 10 20 30 -1 1 10000\n")
            obj = json.loads(self.run_analysis(model, "--format", "json", code=3))
            self.assertEqual(obj["findings"], ["NO_MANIFEST", "UNESTIMATED_ERROR"])
            self.assertEqual(obj["counts"]["observations"], 1)
            self.assertIsNone(obj["error_px"]["mean"])
            self.assertEqual(obj["images"][1]["observations"], 0)

    def test_distinct_features_and_reused_observations(self):
        with tempfile.TemporaryDirectory() as folder:
            model = Path(folder)
            (model / "cameras.txt").write_bytes(b"1 PINHOLE 32 32 5 5 16 16\n")
            (model / "images.txt").write_bytes(
                b"2 1 0 0 0 0 0 0 1 a.jpg\n1 1 17 2 2 17\n"
            )
            points = model / "points3D.txt"
            prefix = b"17 0 0 2 0 0 0 0.25 2 0 "
            points.write_bytes(prefix + b"2 1\n")
            report = json.loads(self.run_analysis(model, "--format", "json", code=3))
            self.assertFalse(report["rules"]["strict_tracks"])
            self.assertEqual(report["counts"]["observations"], 2)
            self.assertEqual(report["mean_track_length"], 2)
            strict = self.diagnostic(model, "--strict-tracks")
            self.assertEqual((strict["code"], strict["file"], strict["line"]),
                             ("DUPLICATE_TRACK", "points3D.txt", 1))

            points.write_bytes(prefix + b"2 0\n")
            for flags in [(), ("--strict-tracks",)]:
                with self.subTest(flags=flags):
                    self.assertEqual(self.diagnostic(model, *flags)["code"], "DUPLICATE_TRACK")


if __name__ == "__main__":
    unittest.main()
