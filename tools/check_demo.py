#!/usr/bin/env python3
"""Rebuild the lighthouse demo from the bundled synthetic inputs, offline."""
import argparse
import json
from pathlib import Path
import re
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
ARCHIVE = ROOT / "docs" / "lighthouse-demo.zip"
PHOTOS = [f"coast-{i:02d}.jpg" for i in range(1, 9)]
INPUTS = ["manifest.txt", "matches.db", "model/cameras.txt",
          "model/images.txt", "model/points3D.txt"] + ["images/" + p for p in PHOTOS]

# Only the title and a short provenance notice differ from the raw CLI report.
NOTICE = """<aside style="margin-top:20px;padding:12px 18px;border:1px solid #c4e2dc;border-radius:12px;background:#eaf6f3;color:#234e4c">
<strong>海角灯塔 · 合成演示</strong>
<div>8 张图都参与了特征匹配。为了演示连续缺口，重建时只选了第 1、2、6、7、8 张。试试第 3 张下方的 15 号连线，看看两张图里的同一扇窗。</div>
</aside>"""


def require(ok, message):
    if not ok:
        raise ValueError(message)


def build(binary, folder):
    command = [binary, "analyze", "model", "--manifest", "manifest.txt",
               "--format", "html", "--images", "images", "--database", "matches.db",
               "--output", "index.html"]
    result = subprocess.run(command, cwd=folder, capture_output=True, timeout=60)
    require(result.returncode == 1 and not result.stdout and not result.stderr,
            f"Expected review for the three-photo gap, got {result}")
    index = folder / "index.html"
    content = index.read_text(encoding="utf-8")
    marker = '<main class="wrap">'
    require(content.count(marker) == 1, "Missing report container")
    content = content.replace(marker, marker + NOTICE, 1)
    content = content.replace("<title>", "<title>海角灯塔 · 合成演示 · ", 1)
    index.write_bytes(content.encode("utf-8"))
    data = json.loads(re.search(r'id="photo-data" [^>]*>(.*?)</script>', content, re.S)[1])
    photos = data["photos"]
    require(data["folder"] == "images" and [p["name"] for p in photos] == PHOTOS,
            "Unexpected photo paths")
    require([i for i, p in enumerate(photos, 1) if not p["models"]] == [3, 4, 5],
            "Incorrect registration gap")
    require(all(p["available"] and len(p["best"]["lines"]) == 16 for p in photos),
            "Missing image or sampled match")
    pair = photos[2]["best"]
    require(pair["other"] == 1 and pair["count"] == 833 and "62.5%" in content,
            "Demo results no longer match the guide")
    return content


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--binary", required=True, type=Path)
    parser.add_argument("--output-dir", type=Path, help="Keep the new demo in a fresh directory")
    args = parser.parse_args()
    binary = args.binary.resolve(strict=True)
    with tempfile.TemporaryDirectory() as tmp, zipfile.ZipFile(ARCHIVE) as archive:
        folder = Path(tmp)
        if args.output_dir:
            folder = args.output_dir.resolve()
            folder.mkdir(parents=True, exist_ok=False)
        require(sorted(archive.namelist()) == sorted([*INPUTS, "index.html"]),
                "Unexpected or missing demo files")
        for name in INPUTS:
            archive.extract(name, folder)
        built = build(binary, folder)
        bundled = archive.read("index.html").decode("utf-8")
        require(bundled == built, "Bundled report differs from current CLI output")
        if args.output_dir:
            print(folder / "index.html")
    print("PASS lighthouse: 5/8 registered, gap 3-5, 833 matches, offline report up to date")


if __name__ == "__main__":
    main()
