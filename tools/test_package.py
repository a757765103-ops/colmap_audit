#!/usr/bin/env python3
"""Check the local archive and exercise its public API from an independent module."""
from pathlib import Path
import re
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]


def moon(cwd, *args):
    subprocess.run(["moon", *args], cwd=cwd, check=True, timeout=180)


def main():
    meta = (ROOT / "moon.mod").read_text(encoding="utf-8")
    name = re.search(r'^name\s*=\s*"([^"]+)"', meta, re.M)[1]
    version = re.search(r'^version\s*=\s*"([^"]+)"', meta, re.M)[1]
    moon(ROOT, "package", "--list")
    archive = ROOT / "_build" / "publish" / f"{name.replace('/', '-')}-{version}.zip"
    with tempfile.TemporaryDirectory(prefix="consumer-", dir=ROOT / "_build") as folder:
        workspace = Path(folder)
        library, consumer = workspace / "lib", workspace / "client"
        with zipfile.ZipFile(archive) as module:
            allowed = {"README.md", "LICENSE", "moon.mod", "cmd/main/sqlite_reader.c"}
            for base in [ROOT, ROOT / "cmd" / "main"]:
                for item in base.iterdir():
                    if item.suffix in {".mbt", ".mbti"} or item.name == "moon.pkg":
                        allowed.add(item.relative_to(ROOT).as_posix())
            differences = set(module.namelist()) ^ allowed
            if differences:
                raise RuntimeError(f"Unexpected or missing archive entries: {sorted(differences)}")
            module.extractall(library)
        consumer.mkdir()
        (consumer / "moon.mod").write_text(
            f'name = "local/audit_client"\nversion = "0.1.0"\nimport {{ "{name}@{version}" }}\n',
            encoding="utf-8",
        )
        (consumer / "moon.pkg").write_text(
            f'import {{ "{name}" }} for "test"\n', encoding="utf-8"
        )
        readme = (library / "README.md").read_text(encoding="utf-8")
        examples = re.findall(r"^```moonbit\n(.*?)^```", readme, re.M | re.S)
        if not examples:
            raise RuntimeError("Missing runnable MoonBit example in the packaged README")
        (consumer / "usage_test.mbt").write_text("\n".join(examples), encoding="utf-8")
        (consumer / "checks_test.mbt").write_text(r'''///|
test "use the archive from another module" {
  let m : @colmap_audit.ModelText = {
    cameras: "7 PINHOLE 4 4 2 2 2 2",
    images: "9 1 0 0 0 0 0 0 7 a.jpg\n0 0 -1 1 1 456",
    points3d: "456 0 0 2 1 2 3 0.5 9 1",
  }
  let r = @colmap_audit.analyze(m, manifest="a.jpg").unwrap()
  assert_eq(r.counts.observations, 1)
  assert_eq(r.status.exit_code(), 0)
  let page = r.render_photo_html({
    folder: "photos", database: false, model_count: 1,
    photos: [{
      name: "a.jpg", available: true, models: [0], size: None,
      keypoints: None, best: None,
    }],
  })
  assert_true(page.contains("photo-data"))
  let bad = { ..m, points3d: "456 0 0 2 1 2 3 0.5 9 0" }
  guard @colmap_audit.analyze(bad) is Err(d) else { fail("accepted bad link") }
  assert_eq(d.code, "TRACK_MISMATCH")
}
''', encoding="utf-8")
        # Isolate the test from any workspace containing the source checkout.
        (workspace / "moon.work").write_text(
            'members = ["./lib", "./client"]\n', encoding="utf-8"
        )
        moon(consumer, "test", ".", "--target", "native", "--deny-warn")
    print(f"Verified local {name}@{version}, README examples and external API.")


if __name__ == "__main__":
    main()
