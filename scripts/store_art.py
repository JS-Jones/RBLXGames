#!/usr/bin/env python3
"""Compose store art (icon + thumbnails) for a game from its renders.

Usage:
    python3 scripts/store_art.py <game> [--title "..."] [--tagline "..."] [--accent "#ffcc33"]
                                 [--text "#ffffff"] [--icon-src path.png] [--thumbs a.png,b.png,c.png]

Defaults:
  title    game.json "name"            tagline  game.json "tagline" (or the first sentence of "description")
  features game.json "features" (up to 3 short selling points, shown on thumbnail 2)
  icon     reviews/renders/icon.png if it exists (make one with render_map.py --shot icon:...:1024x1024),
           otherwise a centre crop of hero.png
  thumbs   reviews/renders/hero.png, hero_alt.png, iso.png
Writes <game>/store/icon.png (512x512) and thumb_1..3.png (1920x1080). Upload and apply with store_page.py.
The art director can also hand-compose store images with PIL; anything in store/ named icon.png or thumb_*.png is used.
"""

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

from roblox_api import game_dir

FONT_CANDIDATES = [
    "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf",
    "/usr/share/fonts/opentype/inter/InterDisplay-Bold.otf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    "/usr/share/fonts/truetype/freefont/FreeSansBold.ttf",
]


def font(size: int):
    for path in FONT_CANDIDATES:
        if Path(path).is_file():
            return ImageFont.truetype(path, size)
    return ImageFont.load_default(size=size)


def hexcol(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def fit_font(draw, text, max_w, start, minimum=18):
    size = start
    while size > minimum:
        f = font(size)
        if draw.textlength(text, font=f) <= max_w:
            return f
        size -= 4
    return font(minimum)


def outlined(img, xy, text, f, fill, stroke=(15, 12, 25), anchor="la"):
    draw = ImageDraw.Draw(img)
    sw = max(3, f.size // 11)
    shadow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).text((xy[0] + sw, xy[1] + sw * 1.5), text, font=f, fill=(0, 0, 0, 160),
                                stroke_width=sw, stroke_fill=(0, 0, 0, 160), anchor=anchor)
    img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(sw)))
    draw.text(xy, text, font=f, fill=fill, stroke_width=sw, stroke_fill=stroke, anchor=anchor)


def pill(img, xy, text, f, bg, fg):
    draw = ImageDraw.Draw(img)
    w = draw.textlength(text, font=f)
    pad = f.size * 0.6
    x, y = xy
    draw.rounded_rectangle([x, y, x + w + pad * 2, y + f.size * 1.6], radius=f.size * 0.8, fill=bg)
    draw.text((x + pad, y + f.size * 0.8), text, font=f, fill=fg, anchor="lm")
    return y + f.size * 1.6


def cover(src: Path, size: tuple[int, int]) -> Image.Image:
    im = Image.open(src).convert("RGBA")
    sw, sh = im.size
    tw, th = size
    scale = max(tw / sw, th / sh)
    im = im.resize((int(sw * scale + 1), int(sh * scale + 1)), Image.LANCZOS)
    x, y = (im.width - tw) // 2, (im.height - th) // 2
    return im.crop((x, y, x + tw, y + th))


def vignette(img: Image.Image, strength=0.55) -> Image.Image:
    w, h = img.size
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).ellipse([-w * 0.25, -h * 0.25, w * 1.25, h * 1.25], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(min(w, h) // 6))
    dark = Image.new("RGBA", (w, h), (0, 0, 0, int(255 * strength)))
    out = img.copy()
    out.alpha_composite(Image.composite(Image.new("RGBA", (w, h), (0, 0, 0, 0)), dark, mask))
    return out


def main() -> int:
    argv = sys.argv[1:]
    opts = {}
    for flag in ("--title", "--tagline", "--accent", "--text", "--icon-src", "--thumbs"):
        if flag in argv:
            i = argv.index(flag)
            opts[flag] = argv[i + 1]
            del argv[i:i + 2]
    if len(argv) != 1:
        print(__doc__)
        return 2
    gdir = game_dir(argv[0])
    meta = json.loads((gdir / "game.json").read_text()) if (gdir / "game.json").is_file() else {}
    title = opts.get("--title") or meta.get("name") or gdir.name
    tagline = opts.get("--tagline") or meta.get("tagline") or (meta.get("description", "").split(".")[0])[:60]
    features = meta.get("features", [])[:3]
    accent = hexcol(opts.get("--accent", meta.get("accent", "#ffcc33")))
    textc = hexcol(opts.get("--text", "#ffffff"))
    renders = gdir / "reviews" / "renders"
    out = gdir / "store"
    out.mkdir(parents=True, exist_ok=True)

    thumbs = [Path(p) for p in opts["--thumbs"].split(",")] if "--thumbs" in opts else \
        [renders / "hero.png", renders / "hero_alt.png", renders / "iso.png"]
    thumbs = [p for p in thumbs if p.is_file()]
    if not thumbs:
        print(f"No renders found in {renders}. Run render_map.py first.")
        return 1

    W, H = 1920, 1080
    for i, src in enumerate(thumbs, 1):
        img = vignette(cover(src, (W, H)), 0.45)
        draw = ImageDraw.Draw(img)
        tf = fit_font(draw, title.upper(), W - 160, 150)
        outlined(img, (80, 60), title.upper(), tf, textc + (255,))
        y = 60 + tf.size * 1.25
        if i == 1 and tagline:
            pill(img, (80, H - 170), tagline, fit_font(draw, tagline, W - 300, 64), accent + (240,), (20, 16, 30))
        elif i == 2 and features:
            ff = font(54)
            yy = H - 110 - len(features) * ff.size * 1.9
            for feat in features:
                yy = pill(img, (80, yy), "★ " + feat, ff, (20, 16, 30, 215), accent + (255,)) + ff.size * 0.3
        elif tagline:
            pill(img, (80, y + 10), tagline, fit_font(draw, tagline, W - 300, 48), accent + (230,), (20, 16, 30))
        img.convert("RGB").save(out / f"thumb_{i}.png")
        print(f"wrote {out / f'thumb_{i}.png'}")

    icon_src = Path(opts["--icon-src"]) if "--icon-src" in opts else renders / "icon.png"
    if not icon_src.is_file():
        icon_src = thumbs[0]
    S = 512
    icon = vignette(cover(icon_src, (S, S)), 0.4)
    short = meta.get("iconText") or title.split(":")[0]
    words = short.upper().split()
    lines = [" ".join(words[: (len(words) + 1) // 2]), " ".join(words[(len(words) + 1) // 2:])] if len(short) > 12 else [short.upper()]
    lines = [ln for ln in lines if ln]
    draw = ImageDraw.Draw(icon)
    f = fit_font(draw, max(lines, key=len), S - 60, 110, 28)
    y = S - 40 - len(lines) * f.size * 1.05
    for ln in lines:
        outlined(icon, (S // 2, y), ln, f, textc + (255,), anchor="ma")
        y += f.size * 1.05
    ImageDraw.Draw(icon).rounded_rectangle([4, 4, S - 5, S - 5], radius=48, outline=accent + (255,), width=10)
    icon.convert("RGB").save(out / "icon.png")
    print(f"wrote {out / 'icon.png'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
