#!/usr/bin/env python3
"""Build the M1 gun meshes: GLB per gun + offline previews + the preview sheet.

    python3 games/003-vacuum-champ/assets/guns/build.py [--tiers 1,2,3] [--out DIR] [--res 1024] [--sheet PATH]

Writes <out>/gun<tier>.glb, <out>/gun<tier>_preview.png and the sheet (default <out>/guns-m1-preview.png). Upload:
    python3 scripts/upload_asset.py <out>/gun1.glb --name "003 gun Pop Pistol"
then put the ids in src/shared/GunAssetIds.luau.
"""
import argparse
import pickle
import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bake import bake_gun, export  # noqa: E402
from guns import GUNS, painter  # noqa: E402
from render import supersample  # noqa: E402


def views(spec, baked, W=640, H=400):
    allv = np.vstack([nd["v"] for nd in baked["nodes"]])
    lo, hi = allv.min(0), allv.max(0)
    c = (lo + hi) / 2
    L = np.linalg.norm(hi - lo)
    d = L * 2.3
    cams = [
        ("right", c + np.array([d, 0.05 * L, 0.0]), 24),
        ("front34", c + np.array([d * 0.62, d * 0.28, -d * 0.72]), 26),
        ("left34", c + np.array([-d * 0.75, d * 0.35, d * 0.55]), 26),
    ]
    kw = dict(glow_col=spec["glow_col"], glow_alpha=spec["glow_alpha"])
    return [supersample(baked, eye, c, W, H, fov, **kw) for _, eye, fov in cams]


def font(size):
    for f in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/usr/share/fonts/dejavu/DejaVuSans-Bold.ttf"):
        try:
            return ImageFont.truetype(f, size)
        except OSError:
            pass
    return ImageFont.load_default()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--tiers", default="1,2,3")
    ap.add_argument("--out", default=str(Path(__file__).resolve().parent / "out"))
    ap.add_argument("--res", type=int, default=1024)
    ap.add_argument("--sheet", default=None)
    ap.add_argument("--cached", action="store_true", help="re-render from the cached bakes")
    a = ap.parse_args()
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    rows = []
    for tier in [int(t) for t in a.tiers.split(",")]:
        spec = GUNS[tier]()
        pk = out / f"gun{tier}.pkl"
        t0 = time.time()
        if a.cached and pk.exists():
            baked = pickle.loads(pk.read_bytes())
        else:
            baked = bake_gun(spec["nodes"], spec["glow"], spec["mats"], spec["height"], a.res, painter(spec))
            pk.write_bytes(pickle.dumps(baked))
            tris = export(baked, out / f"gun{tier}.glb")
            per = {nd["name"]: len(nd["f"]) for nd in baked["nodes"] + baked["glow"]}
            allv = np.vstack([nd["v"] for nd in baked["nodes"]])
            print(f"gun{tier} {spec['name']}: {tris} tris {per} size {np.round(allv.max(0) - allv.min(0), 3)} "
                  f"bake {time.time() - t0:.1f}s")
            for i, nm in enumerate(("color", "normal", "mr")):
                Image.fromarray(baked["atlas"][i]).save(out / f"gun{tier}_{nm}.png")
        imgs = views(spec, baked)
        row = np.concatenate(imgs, 1)
        Image.fromarray(row).save(out / f"gun{tier}_preview.png")
        rows.append((spec["name"], tier, row))
    W = rows[0][2].shape[1]
    lab = 46
    sheet = Image.new("RGB", (W, sum(r[2].shape[0] + lab for r in rows)), (22, 16, 16))
    dr = ImageDraw.Draw(sheet)
    y = 0
    for name, tier, row in rows:
        dr.text((16, y + 8), f"TIER {tier}  {name.upper()}", fill=(255, 196, 56), font=font(28))
        sheet.paste(Image.fromarray(row), (0, y + lab))
        y += row.shape[0] + lab
    sp = Path(a.sheet) if a.sheet else out / "guns-m1-preview.png"
    sheet.save(sp)
    print("sheet", sp)


if __name__ == "__main__":
    main()
