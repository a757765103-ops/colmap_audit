#!/usr/bin/env python3
"""Optional offline browser checks and a full-page capture of the actual CLI report."""
import argparse
from contextlib import closing
from pathlib import Path
import sqlite3
import subprocess
import tempfile

from build_cli import ROOT
from test_photos import make_scene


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


def check_highlight(page):
    """Exercise both endpoints, the line, the numbered controls and a resize."""
    page.locator("#pairImages").evaluate("node => node.scrollIntoView({block:'center'})")
    lines = page.locator("#overlay line")
    colors = lines.evaluate_all("nodes => nodes.map(n => getComputedStyle(n).stroke)")
    require(len(set(colors)) == 16, "match colors should be distinct")
    chips = page.locator("#matchPicks button")
    require(chips.count() == 16, "each displayed match needs a numbered control")
    coords = lines.first.evaluate("""line => {
        const box = line.ownerSVGElement.getBoundingClientRect();
        return [line.x1.baseVal.value+box.left, line.y1.baseVal.value+box.top,
                line.x2.baseVal.value+box.left, line.y2.baseVal.value+box.top];
    }""")
    x, y, u, v = coords
    for a, b in [(x,y), (u,v), ((x+u)/2,(y+v)/2)]:
        page.mouse.move(a,b)
        require(page.locator("#overlay .chosen circle[r='7']").count() == 2,
                "hover should highlight both endpoints")
        require(page.locator("#matchPicks .chosen").inner_text() == "1", "wrong active match")
        require(page.locator(".lens b").all_text_contents() == ["1","1"], "missing detail numbers")
        require(page.locator("#overlay g:not(.chosen)").first.evaluate(
            "node=>Number(getComputedStyle(node).opacity)<.2"), "inactive lines still prominent")
        page.mouse.move(1,1)
        require(page.locator(".lens").count() == 0, "hover persisted outside image")
    page.mouse.click(x,y)
    page.mouse.move(1,1)
    require(not page.locator("#viewer").is_visible(), "clicking a match opened the photo")
    require(chips.first.get_attribute("aria-pressed") == "true", "click did not pin match")
    page.set_viewport_size({"width":390, "height":825})
    page.wait_for_function("""() => {
        const zooms = [...document.querySelectorAll('.lens')];
        const ends = [...document.querySelectorAll('#overlay .chosen circle')];
        return zooms.length === 2 && ends.length === 2 && zooms.every((z,i)=>{
          const r = z.getBoundingClientRect(), e = ends[i].getBoundingClientRect();
          return r.width<70 && (r.right<e.left||r.left>e.right||r.top>e.bottom||r.bottom<e.top);
        });
    }""")
    page.keyboard.press("Escape")
    require(page.locator("#overlay .chosen").count() == 0, "Escape should clear pin")
    chips.nth(9).focus()
    page.keyboard.press("Enter")
    require(page.locator(".lens b").all_text_contents() == ["10","10"], "keyboard pin")
    page.set_viewport_size({"width": 1024, "height": 825})
    page.wait_for_function("() => document.querySelector('.lens')?.offsetWidth > 80")
    require(chips.nth(9).evaluate("e => document.activeElement === e"),
            "resize lost keyboard focus")
    require(page.locator(".lens b").all_text_contents() == ["10","10"], "resize lost pin")
    chips.nth(9).click()
    require(page.locator("#overlay .chosen").count() == 0, "second click should unpin")
    chips.nth(3).click()


def check_photos(page, binary, work):
    """Check the offline gallery, including the actual line endpoints."""
    folder, db = make_scene(work)
    target = work / "review.html"
    result = subprocess.run([
        binary, "analyze", "main", "--also-model", "other", "--manifest", "list.txt",
        "--format", "html", "--images", folder, "--database", db, "--output", target,
    ], cwd=work, capture_output=True, timeout=15)
    require(result.returncode == 0 and not result.stderr, str(result))
    page.goto(target.as_uri())
    page.wait_for_selector("#overlay line", state="attached")
    require(page.locator("#rate").inner_text() == "75.00%", "double-counted a shared image")
    require(page.locator("#strip button").count() == 4, "incorrect timeline")
    require("未注册" in page.locator("#photoHeading").inner_text(), "initial photo")
    require(page.locator("#overlay line").count() == 16, "line cap")
    require(page.locator("#cards img").count() == 3, "missing image placeholder")
    for width in (320, 390, 720, 1024, 1264):
        page.set_viewport_size({"width": width, "height": 825})
        page.wait_for_function("""() => {
          const [a,b] = [...document.querySelectorAll('#pairImages img')].map(x => x.getBoundingClientRect());
          const r = document.querySelector('#overlay').getBoundingClientRect();
          const line = document.querySelector('#overlay line');
          return line && Math.abs(line.x1.baseVal.value - (a.left-r.left+a.width*10.25/64)) < .5
            && Math.abs(line.y2.baseVal.value - (b.top-r.top+b.height*19.5/48)) < .5;
        }""")
        require(page.evaluate("document.documentElement.scrollWidth <= innerWidth"),
                f"photo gallery overflow at {width}px")
    check_highlight(page)
    page.locator("#lines").uncheck()
    require(not page.locator("#overlay line").count(), "hide lines")
    require(not page.locator(".lens").count() and not page.locator("#matchTools").is_visible(),
            "hide numbered controls and magnifiers")
    page.locator("#lines").check()
    require(page.locator("#overlay .chosen").count() == 0, "stale match selection")
    page.locator("#browse").click()
    page.wait_for_selector("#viewer img")
    require("转角 #2 & 100%.png" in page.locator("#viewerTitle").inner_text(), "path escaping")
    page.keyboard.press("ArrowRight")
    require("c.png" in page.locator("#viewerTitle").inner_text(), "gallery navigation")
    page.keyboard.press("Escape")
    page.wait_for_function("() => document.querySelector('#pick').value === '2'")
    page.locator("#pick").select_option("3")
    require("不可用" in page.locator("#pairText").inner_text(), "no pair fallback")
    page.locator("#strip button").nth(2).click()
    page.wait_for_selector("#overlay line", state="attached")
    require(page.locator("#overlay line").count() == 4, "wrong pair after navigation")
    page.locator("#filter").fill("c.png")
    require(page.locator("tbody tr:visible").count() == 1, "gallery interfered with table")
    # Simulate a folder of resized copies without changing the input images.
    with closing(sqlite3.connect(db)) as connection, connection:
        connection.execute("UPDATE cameras SET width=128")
    mismatch = work / "mismatch.html"
    subprocess.run([binary, "analyze", "main", "--manifest", "list.txt", "--format", "html",
                    "--images", folder, "--database", db, "--output", mismatch],
                   cwd=work, check=True, timeout=15)
    page.goto(mismatch.as_uri())
    page.wait_for_function("() => document.querySelector('#pairNote').textContent.includes('尺寸')")
    require(not page.locator("#overlay line").count(), "incorrectly aligned resized photos")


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
    check_photos(page, binary, work)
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
    print("PASS offline, five widths, filters, print, escaping, photos, match colors, hover, magnifiers and pinning")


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
