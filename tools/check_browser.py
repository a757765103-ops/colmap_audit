#!/usr/bin/env python3
"""Optional offline browser checks and a full-page capture of the actual CLI report."""
import argparse
from pathlib import Path
import subprocess
import tempfile

from build_cli import ROOT


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def render(binary, model, name, expected, manifest=None):
    command = [binary, "analyze", model, "--format", "html", "--output", name]
    if manifest:
        command.extend(["--manifest", manifest])
    proc = subprocess.run(command, cwd=ROOT, capture_output=True, timeout=30)
    require(proc.returncode == expected and not proc.stdout and not proc.stderr, str(proc))
    return name.as_uri()


def check(browser, work, binary, screenshot):
    errors, requests = [], []
    context = browser.new_context(
        viewport={"width": 1264, "height": 825}, device_scale_factor=2, offline=True,
    )
    page = context.new_page()
    page.set_default_timeout(5000)
    page.on("pageerror", lambda err: errors.append(str(err)))
    page.on("console", lambda msg: errors.append(msg.text) if msg.type == "error" else None)
    page.on("request", lambda req: requests.append(req.url) if not req.url.startswith("file:") else None)
    url = render(binary, "fixtures/gap", work / "gap.html", 1, "fixtures/lists/all8.txt")
    page.goto(url)
    page.wait_for_selector("body.ready")
    require("62.5%" in page.locator(".circle").inner_text(), "wrong rate")
    require(page.locator(".miss").all_text_contents() == ["3", "4", "5"], "wrong missing run")
    png = page.screenshot(full_page=True) if screenshot else None

    for width in [320, 390, 720, 1024, 1264]:
        page.set_viewport_size({"width": width, "height": 825})
        require(page.evaluate("document.documentElement.scrollWidth <= innerWidth"),
                f"horizontal page overflow at {width}px")
    rows = page.locator("tbody tr:visible")
    page.locator("[data-key=count]").click()
    require(rows.first.locator("td").last.inner_text() == "2", "sort descending")
    page.locator("[data-key=count]").click()
    require(rows.first.locator("td").last.inner_text() == "1", "sort ascending")
    page.locator("#filter").fill("0006.JPG")
    require(rows.count() == 1 and "0006.jpg" in rows.inner_text(), "filter by name")
    page.locator("#filter").fill("57")
    require(rows.count() == 1 and "0008.jpg" in rows.inner_text(), "filter by ID")
    page.locator("#filter").fill("not found")
    require(page.locator("#empty").is_visible(), "missing no-results message")
    page.emulate_media(media="print")
    require(rows.count() == 5 and not page.locator("#print").is_visible(), "print all images")
    page.emulate_media(media="screen")

    source = ROOT / "fixtures" / "gap"
    for filename in ["images.txt", "cameras.txt", "points3D.txt"]:
        text = (source / filename).read_text(encoding="utf-8")
        (work / filename).write_text(
            text.replace("walk/0001.jpg", '航带/<img src=x onerror="alert(1)">&.jpg'), encoding="utf-8",
        )
    page.goto(render(binary, work, work / "partial.html", 3))
    require("注册率未知" in page.locator(".unknown").inner_text(), "missing manifest")
    require(page.locator("img").count() == 0 and "<img src=" in rows.first.inner_text(), "unsafe name")
    require(not requests and not errors, f"external requests or browser errors: {requests} {errors}")

    plain = browser.new_page(java_script_enabled=False, offline=True)
    plain.goto(url)
    require(plain.locator("tbody tr").count() == 5 and not plain.locator("#filter").is_visible(),
            "static fallback")
    if screenshot:
        screenshot.parent.mkdir(exist_ok=True, parents=True)
        with screenshot.open("xb") as f:
            f.write(png)
        print("Saved", screenshot)
    print("PASS offline, five viewport widths, sorting, filters, print, escaping and no-JS fallback")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--binary", required=True, type=Path)
    parser.add_argument("--channel", help="Use an installed browser, e.g. chrome or msedge")
    parser.add_argument("--screenshot", type=Path, help="New PNG path, never overwritten")
    args = parser.parse_args()
    from playwright.sync_api import sync_playwright

    with tempfile.TemporaryDirectory() as tmp, sync_playwright() as p:
        browser = p.chromium.launch(channel=args.channel, headless=True)
        try:
            check(browser, Path(tmp).resolve(), args.binary.resolve(strict=True), args.screenshot)
        finally:
            browser.close()


if __name__ == "__main__":
    main()
