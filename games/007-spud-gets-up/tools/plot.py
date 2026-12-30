#!/usr/bin/env python3
"""Draw game 007's course data (owner: gameplay-engineer): grip polygons brown, slip blue, rests green lines,
catchers thick, route holds outlined black. Optional chair traces from a text file of "x,y" lines.

    python3 games/007-spud-gets-up/tools/plot.py OUT.png [--files prologue,zone1,zone2] [--box x0,y0,x1,y1]
        [--scale 8] [--trace trace.txt ...]
"""
import json
import pathlib
import sys

from PIL import Image, ImageDraw

GAME = pathlib.Path(__file__).resolve().parent.parent
COL = {"grip": (150, 100, 50), "slip": (90, 150, 220), "spring": (220, 120, 200), "rot": (120, 120, 120), "root": (80, 160, 80)}


def main():
    a = sys.argv[1:]
    out = a[0]
    files, box, scale, traces = ["prologue", "zone1", "zone2"], None, 8.0, []
    i = 1
    while i < len(a):
        if a[i] == "--files":
            files = a[i + 1].split(",")
        elif a[i] == "--box":
            box = [float(v) for v in a[i + 1].split(",")]
        elif a[i] == "--scale":
            scale = float(a[i + 1])
        elif a[i] == "--trace":
            traces.append(a[i + 1])
        i += 2
    data = [json.loads((GAME / "src/shared/Course" / f"{f}.json").read_text()) for f in files]
    if box is None:
        xs = [p[0] for d in data for q in d["polys"] for p in q["points"]]
        ys = [p[1] for d in data for q in d["polys"] for p in q["points"]]
        box = [min(xs), min(ys), max(xs), max(ys)]
    x0, y0, x1, y1 = box
    W, H = int((x1 - x0) * scale) + 1, int((y1 - y0) * scale) + 1
    img = Image.new("RGB", (W, H), (250, 248, 240))
    d = ImageDraw.Draw(img)

    def P(x, y):
        return ((x - x0) * scale, (y1 - y) * scale)

    for gx in range(int(x0 // 10) * 10, int(x1) + 1, 10):
        d.line([P(gx, y0), P(gx, y1)], fill=(230, 230, 230))
    for gy in range(int(y0 // 10) * 10, int(y1) + 1, 10):
        d.line([P(x0, gy), P(x1, gy)], fill=(230, 230, 230))
        d.text(P(x0, gy), str(gy), fill=(160, 160, 160))
    for dd in data:
        for q in dd["polys"]:
            pts = [P(*p) for p in q["points"]]
            d.polygon(pts, fill=COL.get(q["class"], (200, 0, 0)), outline=(0, 0, 0) if q.get("route") else None)
        for r in dd.get("rests", []):
            d.line([P(r["x0"], r["y"] + 0.3), P(r["x1"], r["y"] + 0.3)], fill=(0, 170, 0), width=3 if r.get("catcher") else 1)
            d.text(P(r["x0"], r["y"] + 2.5), r["id"], fill=(0, 110, 0))
    for t in traces:
        pts = [tuple(float(v) for v in ln.split(",")[:2]) for ln in pathlib.Path(t).read_text().split() if "," in ln]
        if len(pts) > 1:
            d.line([P(*p) for p in pts], fill=(220, 30, 30), width=1)
    img.save(out)
    print(out, W, H)


if __name__ == "__main__":
    main()
