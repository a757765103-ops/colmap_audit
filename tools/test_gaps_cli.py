"""Run the native gaps command against the repository's two-list examples."""
import json
from pathlib import Path
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]
LISTS = ROOT / "fixtures" / "lists"


class GapsCLI(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        build = subprocess.check_output(
            ["moon", "run", "--target", "native", "--build-only", "cmd/main"],
            cwd=ROOT,
        )
        # Moon supplies the executable path for the host platform.
        cls.binary, = json.loads(build)["artifacts_path"]

    def run_cli(self, *args, exit_code=0):
        result = subprocess.run(
            [self.binary, *args], cwd=ROOT, capture_output=True,
            encoding="utf-8", timeout=10,
        )
        self.assertEqual(result.returncode, exit_code, result)
        if exit_code:
            self.assertEqual(result.stdout, "")
            return result.stderr
        self.assertEqual(result.stderr, "")
        return result.stdout

    def test_argument_handling(self):
        self.assertIn("gaps MANIFEST REGISTERED", self.run_cli("--help"))
        self.assertIn("--help", self.run_cli("--unknown", exit_code=2))
        self.assertIn("MANIFEST", self.run_cli("gaps", exit_code=2))

    def test_examples_follow_the_model_fixtures(self):
        for case, names in [("T02_gap", "registered"), ("T03_scattered", "scattered")]:
            with self.subTest(case=case):
                expected = json.loads(
                    (ROOT / "expected" / f"{case}.json").read_text(encoding="utf-8")
                )
                registered = LISTS / f"{names}.txt"
                self.assertCountEqual(
                    registered.read_text(encoding="utf-8").splitlines(),
                    [image["name"] for image in expected["images"]],
                )
                output = self.run_cli("gaps", LISTS / "all8.txt", registered)
                lines = ["Matched 5/8 (62.5%)"]
                for gap in expected["registration"]["missing_runs"]:
                    first, last = gap["first"], gap["last"]
                    start, end = gap["start_name"], gap["end_name"]
                    if first == last:
                        lines.append(f"Missing {first}: {start}")
                    else:
                        lines.append(f"Missing {first}-{last}: {start} .. {end}")
                self.assertEqual(output.splitlines(), lines)

    def test_extra_image(self):
        output = self.run_cli("gaps", LISTS / "incomplete.txt", LISTS / "registered.txt")
        self.assertEqual(output, "Matched 4/4 (100.0%)\nOutside manifest: walk/0008.jpg\n")

    def test_bad_inputs(self):
        manifest = LISTS / "all8.txt"
        duplicate = LISTS / "duplicate.txt"
        self.assertIn("MANIFEST:2: DUPLICATE_NAME",
                      self.run_cli("gaps", duplicate, manifest, exit_code=2))
        self.assertIn("REGISTERED:2: DUPLICATE_NAME",
                      self.run_cli("gaps", manifest, duplicate, exit_code=2))
        self.assertIn("REGISTERED: READ_FAILED",
                      self.run_cli("gaps", manifest, LISTS / "absent.txt", exit_code=2))

    def test_unicode_and_empty_registered_list(self):
        with tempfile.TemporaryDirectory() as folder:
            manifest = Path(folder) / "input list.txt"
            registered = Path(folder) / "registered.txt"
            manifest.write_bytes("\ufeff左\\1.jpg\r\n右/2.jpg\r\n".encode("utf-8"))
            registered.write_bytes(b"")
            self.assertEqual(
                self.run_cli("gaps", manifest, registered),
                "Matched 0/2 (0.0%)\nMissing 1-2: 左/1.jpg .. 右/2.jpg\n",
            )
            self.assertIn("EMPTY_MANIFEST",
                          self.run_cli("gaps", registered, manifest, exit_code=2))


if __name__ == "__main__":
    unittest.main()
