"""Checks the generated Pet Dance Pal art: every file the panel loads exists, at the right size and colours."""
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PNG = os.path.join(ROOT, "assets", "png")
fails = []


def check(cond, name):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond:
        fails.append(name)


def near(px, hexcol, tol=6):
    want = tuple(int(hexcol[i:i + 2], 16) for i in (1, 3, 5))
    return all(abs(a - b) <= tol for a, b in zip(px[:3], want))


expected = {}
for w in ("wc", "kt", "mb", "ms", "ds"):
    for st in ("off", "on", "now", "off_lock", "on_lock", "now_lock"):
        expected[f"world_{w}_{st}.png"] = (44, 44)
for d in ("up", "dn", "lt", "rt"):
    for st in ("read", "done", "now", "paused"):
        expected[f"tile_{d}_{st}.png"] = (42, 42)
expected["tile_empty.png"] = (42, 42)
expected["tile_empty_paused.png"] = (42, 42)
expected["logo30.png"] = (30, 30)

for name, size in expected.items():
    path = os.path.join(PNG, name)
    ok = os.path.exists(path)
    check(ok, f"exists {name}")
    if ok:
        check(Image.open(path).size == size, f"size {name} {size}")

ico = os.path.join(ROOT, "assets", "icon.ico")
check(os.path.exists(ico), "exists icon.ico")
if os.path.exists(ico):
    sizes = {s[0] for s in Image.open(ico).info.get("sizes", set())}
    check({16, 24, 32, 48, 256} <= sizes, f"icon sizes {sorted(sizes)}")

if os.path.exists(os.path.join(PNG, "world_wc_on.png")):
    im = Image.open(os.path.join(PNG, "world_wc_on.png")).convert("RGB")
    check(near(im.getpixel((1, 1)), "#F7FAF8"), "world tile corner is panel background")
    check(near(im.getpixel((22, 8)), "#0F3B3A"), "selected world is teal")
if os.path.exists(os.path.join(PNG, "tile_up_now.png")):
    im = Image.open(os.path.join(PNG, "tile_up_now.png")).convert("RGB")
    check(near(im.getpixel((6, 21)), "#F5B83D"), "now tile is marigold")
    check(near(im.getpixel((0, 0)), "#0F3B3A", 10), "tile corner is floor teal")
if os.path.exists(os.path.join(PNG, "tile_lt_paused.png")):
    im = Image.open(os.path.join(PNG, "tile_lt_paused.png")).convert("RGB")
    check(near(im.getpixel((0, 0)), "#5a4a12", 10), "paused tile corner is paused floor")

print("ALL PASS" if not fails else f"{len(fails)} FAILED")
sys.exit(1 if fails else 0)
