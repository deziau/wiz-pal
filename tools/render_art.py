"""Renders Pet Dance Pal's panel art from the SVGs in assets/ into assets/png/*.png and assets/icon.ico.

Only needed when the art changes; the outputs are committed. Uses Microsoft Edge (headless) to draw the SVGs
on one sheet at 4x size, then Pillow to crop, downscale and save. Every PNG is opaque with its background
colour baked in, so the AutoIt panel can show it without transparency tricks.
"""
import os
import subprocess
import sys
import tempfile

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets")
OUT = os.path.join(ASSETS, "png")
EDGE = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
SCALE = 4

TEAL, MARIGOLD, SEA, PANEL = "#0F3B3A", "#F5B83D", "#7FD1C3", "#F7FAF8"
BORDER, OFF_ICON = "#c9d6d2", "#8aa09b"
PAUSED_FLOOR, PAUSED_TILE, PAUSED_ARROW, PAUSED_DASH = "#5a4a12", "#6e5c1c", "#e9d9a0", "#8a7426"
READ_TILE, DASH = "#164d4b", "#2b6461"
WORLDS = ["wc", "kt", "mb", "ms", "ds"]
ARROWS = ["up", "dn", "lt", "rt"]


def svg(path, color, size, width):
    """Inline an icon SVG at a given colour, pixel size and stroke width."""
    s = open(path, encoding="utf-8").read().strip()
    s = s.replace("<svg ", f'<svg width="{size}" height="{size}" style="color:{color};display:block" ', 1)
    return s.replace('stroke-width="1.6"', f'stroke-width="{width}"')


def world_cell(wid, state):
    on = state.startswith(("on", "now"))
    lock = state.endswith("_lock")
    icon = svg(os.path.join(ASSETS, "worlds", wid + ".svg"), MARIGOLD if on else OFF_ICON, 24, 1.6)
    circle = (f'<div style="position:absolute;left:0;top:2px;width:40px;height:40px;border-radius:50%;box-sizing:border-box;'
              f'border:2px solid {TEAL if on else BORDER};background:{TEAL if on else "#fff"};display:grid;place-items:center">{icon}</div>')
    badge = (f'<div style="position:absolute;left:28px;top:28px;width:16px;height:16px;border-radius:50%;box-sizing:border-box;'
             f'background:{SEA};border:2px solid {PANEL};color:{TEAL};font:800 10px Segoe UI;display:grid;place-items:center">&#10003;</div>'
             if on else "")
    dot = (f'<div style="position:absolute;left:30px;top:0;width:12px;height:12px;border-radius:50%;box-sizing:border-box;'
           f'background:{MARIGOLD};border:2px solid {PANEL}"></div>' if state.startswith("now") else "")
    inner = circle + badge + dot
    if lock:
        inner = f'<div style="position:absolute;inset:0;opacity:.5">{inner}</div>'
    return 44, 44, PANEL, inner


def tile_cell(direction, state):
    fill, arrow, floor = {
        "read": (READ_TILE, SEA, TEAL),
        "done": (SEA, TEAL, TEAL),
        "now": (MARIGOLD, TEAL, TEAL),
        "paused": (PAUSED_TILE, PAUSED_ARROW, PAUSED_FLOOR),
    }[state]
    icon = svg(os.path.join(ASSETS, "arrows", direction + ".svg"), arrow, 24, 2.4)
    inner = (f'<div style="position:absolute;inset:0;border-radius:8px;background:{fill};display:grid;place-items:center">{icon}</div>')
    return 42, 42, floor, inner


def empty_cell(paused):
    floor, dash = (PAUSED_FLOOR, PAUSED_DASH) if paused else (TEAL, DASH)
    inner = f'<div style="position:absolute;inset:0;border-radius:8px;border:2px dashed {dash};box-sizing:border-box"></div>'
    return 42, 42, floor, inner


def logo_cell():
    uri = "file:///" + os.path.join(ASSETS, "icon.svg").replace("\\", "/")
    inner = f'<img src="{uri}" style="position:absolute;inset:0;width:30px;height:30px;border-radius:7px">'
    return 30, 30, PANEL, inner


def screenshot(html, w, h, out_png, transparent=False):
    tmp = tempfile.mkdtemp(prefix="pdp_art_")
    page = os.path.join(tmp, "sheet.html")
    open(page, "w", encoding="utf-8").write(html)
    args = [EDGE, "--headless=new", "--disable-gpu", "--hide-scrollbars", f"--user-data-dir={os.path.join(tmp, 'profile')}",
            f"--force-device-scale-factor={SCALE}", f"--window-size={w},{h}", "--allow-file-access-from-files",
            f"--screenshot={out_png}", "file:///" + page.replace("\\", "/")]
    if transparent:
        args.insert(1, "--default-background-color=00000000")
    subprocess.run(args, check=True, capture_output=True, timeout=120)
    if not os.path.exists(out_png):
        sys.exit("Edge did not write the screenshot: " + out_png)


def main():
    if not os.path.exists(EDGE):
        sys.exit("Microsoft Edge not found at " + EDGE)
    os.makedirs(OUT, exist_ok=True)

    cells = {}
    for w in WORLDS:
        for st in ("off", "on", "now", "off_lock", "on_lock", "now_lock"):
            cells[f"world_{w}_{st}.png"] = world_cell(w, st)
    for d in ARROWS:
        for st in ("read", "done", "now", "paused"):
            cells[f"tile_{d}_{st}.png"] = tile_cell(d, st)
    cells["tile_empty.png"] = empty_cell(False)
    cells["tile_empty_paused.png"] = empty_cell(True)
    cells["logo30.png"] = logo_cell()

    # Lay every cell out on one sheet, 60 px apart, 10 per row.
    pos, parts = {}, []
    for i, (name, (w, h, bg, inner)) in enumerate(cells.items()):
        x, y = (i % 10) * 60 + 8, (i // 10) * 60 + 8
        pos[name] = (x, y, w, h)
        parts.append(f'<div style="position:absolute;left:{x}px;top:{y}px;width:{w}px;height:{h}px;background:{bg};overflow:hidden">{inner}</div>')
    sheet_w, sheet_h = 10 * 60 + 16, ((len(cells) + 9) // 10) * 60 + 16
    html = ('<!DOCTYPE html><html><body style="margin:0;background:#808080;position:relative;'
            f'width:{sheet_w}px;height:{sheet_h}px">' + "".join(parts) + "</body></html>")
    tmp_png = os.path.join(tempfile.mkdtemp(prefix="pdp_sheet_"), "sheet.png")
    screenshot(html, sheet_w, sheet_h, tmp_png)
    sheet = Image.open(tmp_png).convert("RGB")
    for name, (x, y, w, h) in pos.items():
        crop = sheet.crop((x * SCALE, y * SCALE, (x + w) * SCALE, (y + h) * SCALE))
        crop.resize((w, h), Image.LANCZOS).save(os.path.join(OUT, name))

    # App icon: 256 css px at 4x on a transparent page, rounded corners, then a multi-size .ico.
    uri = "file:///" + os.path.join(ASSETS, "icon.svg").replace("\\", "/")
    icon_html = ('<!DOCTYPE html><html><body style="margin:0;background:transparent">'
                 f'<img src="{uri}" style="display:block;width:256px;height:256px;border-radius:44px"></body></html>')
    icon_png = os.path.join(tempfile.mkdtemp(prefix="pdp_icon_"), "icon.png")
    screenshot(icon_html, 256, 256, icon_png, transparent=True)
    big = Image.open(icon_png).convert("RGBA").resize((256, 256), Image.LANCZOS)
    big.save(os.path.join(ASSETS, "icon.ico"), sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (256, 256)])
    write_install_list(sorted(pos))
    print(f"wrote {len(pos)} PNGs to {OUT}, assets/icon.ico and src/ArtFiles.au3")


def write_install_list(names):
    """FileInstall needs literal paths, so the AutoIt list of art files is generated here."""
    lines = ["#include-once",
             "; Generated by tools/render_art.py - do not edit. Paths are relative to PetDancePal.au3.",
             "Func _PD_InstallArt($sDir)",
             "\tDirCreate($sDir)"]
    for n in names:
        lines.append(f'\tFileInstall(".\\assets\\png\\{n}", $sDir & "\\{n}", 1)')
    lines.append('\tFileInstall(".\\assets\\icon.ico", $sDir & "\\icon.ico", 1)')
    lines.append("EndFunc")
    with open(os.path.join(ROOT, "src", "ArtFiles.au3"), "w", encoding="utf-8", newline="\r\n") as f:
        f.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
