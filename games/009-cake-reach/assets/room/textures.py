"""Image textures for Mortimer's room (game 009). Owner: world-builder. All painted here from shapes (no photo noise).

Stylised grown-up cottage (owner, 2027-01-01: "more cartoony and a happier mood", then "not for a baby"): flat, clean, saturated
colours with a soft two-tone shade, rounded edges in the height maps and hardly any other normal detail.

  floor_atlas()   1024: 8 wide honey-yellow planks (one atlas column per board), a painted highlight and shade edge,
                  two or three big cartoon grain swooshes each
  wallpaper()     1024 tile = 3 x 3 studs: warm sage paper with one quiet tone-on-tone sprig
  beadboard()     512 x 1024 tile = 1.6 x 3.2 studs: clean cream boards, soft grooves
  knit()          512 x 1024: chunky knit rug, 1.2 studs along u (wraps) x the rug's 3-stud width (navy, cream,
                  mustard, brick)
  window_view()   512: a bright day outside (blue sky, a puffy cloud, a round sun, green hills, his little lighthouse)
Each returns (col 0..1 HxWx3, height studs HxW, rough HxW[, metal]).
"""
import numpy as np
from PIL import Image, ImageDraw

RNG = np.random.default_rng


def pnoise(h, w, sx, sy=None, seed=0):
    """Periodic smooth noise (FFT-filtered white noise), unit variance. sx, sy = feature size in px."""
    sy = sx if sy is None else sy
    r = RNG(seed).standard_normal((h, w))
    ky = np.fft.fftfreq(h)[:, None]
    kx = np.fft.fftfreq(w)[None, :]
    filt = np.exp(-((kx * sx * np.pi) ** 2 + (ky * sy * np.pi) ** 2))
    n = np.real(np.fft.ifft2(np.fft.fft2(r) * filt))
    return (n - n.mean()) / (n.std() + 1e-9)


def ss(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def rgb(*c):
    return np.array(c, float) / 255


# ------------------------------------------------------------------ floor
HONEY = rgb(242, 188, 96)
HONEY_HI = rgb(255, 214, 128)
HONEY_LO = rgb(214, 150, 70)


def floor_atlas(n=1024, boards=8, seed=3):
    rng = RNG(seed)
    bw = n // boards
    ys, xs = np.mgrid[0:n, 0:n].astype(float)
    col_i = (xs // bw).astype(int)
    lx = xs - col_i * bw
    tone = 1 + rng.uniform(-0.05, 0.05, boards)[col_i]
    col = HONEY * tone[..., None]
    # painted two-tone bevel: a light stripe on the left edge, a shade on the right
    hi = ss(14, 4, lx)
    lo = ss(bw - 16, bw - 3, lx)
    col = col + (HONEY_HI - HONEY) * hi[..., None] * 0.9
    col = col + (HONEY_LO - HONEY) * lo[..., None]
    # a few big cartoon grain swooshes per board (soft darker lines)
    line = np.zeros((n, n))
    for b in range(boards):
        for k in range(rng.integers(2, 4)):
            y0 = rng.uniform(0, n)
            ln = rng.uniform(160, 340)
            x0 = rng.uniform(bw * 0.3, bw * 0.7)
            amp = rng.uniform(6, 14)
            sel = col_i == b
            t = (ys - y0) / ln
            xc = x0 + amp * np.sin(np.clip(t, 0, 1) * np.pi * 2)
            m = sel & (t > 0) & (t < 1) & (np.abs(lx - xc) < 1.8 + 1.2 * np.sin(np.clip(t, 0, 1) * np.pi))
            line[m] = 1
    line = np.asarray(Image.fromarray((line * 255).astype(np.uint8)).resize((n, n)), float) / 255
    col = col * (1 - 0.13 * line[..., None])
    edge = 1 - ss(0, 9, lx) * ss(0, 9, bw - 1 - lx)
    h = -0.03 * edge ** 2
    rough = np.full((n, n), 0.55)
    return np.clip(col, 0, 1), h, rough


# ------------------------------------------------------------------ wallpaper
SAGE = rgb(160, 184, 152)
SPRIG = rgb(170, 194, 162)


def _cloud(d, cx, cy, s, fill):
    for (ox, oy, r) in ((-0.42, 0.06, 0.26), (-0.12, -0.14, 0.34), (0.24, -0.06, 0.3), (0.5, 0.1, 0.2)):
        d.ellipse([cx + (ox - r) * s, cy + (oy - r) * s, cx + (ox + r) * s, cy + (oy + r) * s], fill=fill)
    d.rounded_rectangle([cx - 0.62 * s, cy + 0.0 * s, cx + 0.68 * s, cy + 0.3 * s], radius=0.15 * s, fill=fill)


def _sprig(d, cx, cy, s, fill):
    """A quiet little four-leaf sprig (tone-on-tone)."""
    for ang in (0, 90, 180, 270):
        a = np.radians(ang + 45)
        ex, ey = cx + np.cos(a) * 0.16 * s, cy + np.sin(a) * 0.16 * s
        d.ellipse([ex - 0.1 * s, ey - 0.1 * s, ex + 0.1 * s, ey + 0.1 * s], fill=fill)
    d.ellipse([cx - 0.05 * s, cy - 0.05 * s, cx + 0.05 * s, cy + 0.05 * s], fill=fill)


def wallpaper(n=1024, studs=3.0, seed=5):
    """Warm sage paper with one very quiet tone-on-tone sprig on a half-drop grid."""
    up = 2
    N = n * up
    px = N / studs
    im = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(im)
    cell = studs / 2
    for i in range(2):
        for j in range(2):
            x = (i + 0.5) * cell
            y = (j + 0.5 + 0.5 * (i % 2)) * cell
            for ox in (-studs, 0, studs):
                for oy in (-studs, 0, studs):
                    _sprig(d, (x + ox) * px, (y + oy) * px, 0.9 * px, 255)
    m = np.asarray(im.resize((n, n), Image.LANCZOS), float) / 255
    col = SAGE + (SPRIG - SAGE) * m[..., None]
    h = 0.0015 * m
    rough = np.full((n, n), 0.85)
    return np.clip(col, 0, 1), h, rough


# ------------------------------------------------------------------ beadboard (cream wainscoting)
CREAM = rgb(252, 242, 216)


def beadboard(w=512, hgt=1024, boards=4, seed=8):
    ys, xs = np.mgrid[0:hgt, 0:w].astype(float)
    bw = w / boards
    lx = xs % bw
    groove = np.exp(-(lx / 3.0) ** 2) + np.exp(-((bw - lx) / 3.0) ** 2)
    shade = ss(bw * 0.55, bw, lx) * 0.05
    col = CREAM * (1 - shade - 0.22 * groove)[..., None]
    h = -0.01 * groove
    rough = np.full(h.shape, 0.55)
    return np.clip(col, 0, 1), h, rough


# ------------------------------------------------------------------ knitted rug
def knit(w=512, hgt=1024, cols_u=10, rows=24, seed=11):
    """Chunky stockinette: columns of V stitches along the rug's length (u); colour stripes across its width (v)."""
    ys, xs = np.mgrid[0:hgt, 0:w].astype(float)
    su = w / cols_u
    sv = hgt / rows
    cu = (xs % su) / su
    cv = (ys % sv) / sv
    leg = np.where(cv < 0.5, cv * 2, (1 - cv) * 2)
    slant = (cu + (leg - 0.5) * 0.6) % 1.0
    loop = np.sin(np.pi * slant) ** 1.6 * np.sin(np.pi * np.clip(leg * 1.02, 0, 1)) ** 0.5
    row = (ys // sv).astype(int)
    v = (row + 0.5) / rows
    blue, white, sun, mint = rgb(48, 64, 104), rgb(236, 224, 198), rgb(214, 162, 58), rgb(168, 72, 54)
    stripe = np.zeros(v.shape + (3,)) + white

    def band(a, b, c):
        m = ((v > a) & (v < b)) | ((v > 1 - b) & (v < 1 - a))
        stripe[m] = c
    band(0.0, 0.14, blue)
    band(0.19, 0.25, sun)
    band(0.3, 0.36, blue)
    band(0.44, 0.56, mint)
    col = stripe * (0.8 + 0.2 * loop)[..., None]
    h = 0.03 * loop
    rough = np.full(h.shape, 0.95)
    return np.clip(col, 0, 1), h, rough


# ------------------------------------------------------------------ the bright day outside
def window_view(n=512, seed=13):
    """Seen through the back window (roughly u 0.37..0.63, v 0.29..0.59 of the picture): sky, the sun, a cloud, the
    sea, a headland with his little lighthouse, green hills in front."""
    ys, xs = np.mgrid[0:n, 0:n].astype(float) / n
    hz = 0.47
    sky = rgb(96, 170, 236) + (rgb(200, 232, 250) - rgb(96, 170, 236)) * ss(0.2, hz, ys)[..., None]
    col = sky.copy()
    r = np.hypot(xs - 0.56, ys - 0.34)
    col = col + rgb(255, 246, 210) * (np.exp(-(r / 0.06) ** 2) * 0.35)[..., None]
    col = np.where((r < 0.026)[..., None], rgb(255, 236, 170), col)
    im = Image.new("L", (n, n), 0)
    _cloud(ImageDraw.Draw(im), 0.43 * n, 0.37 * n, 0.08 * n, 255)
    lo = np.asarray(im, float) / 255
    im2 = Image.new("L", (n, n), 0)
    _cloud(ImageDraw.Draw(im2), 0.43 * n, 0.37 * n - 0.008 * n, 0.078 * n, 255)
    hi = np.asarray(im2, float) / 255
    col = col + (rgb(222, 236, 246) - col) * lo[..., None]
    col = col + (rgb(250, 250, 246) - col) * (hi * lo)[..., None]
    sea = (ys > hz)
    col = np.where(sea[..., None], rgb(64, 128, 160) + (rgb(90, 150, 176) - rgb(64, 128, 160)) * ss(hz, 0.56, ys)[..., None], col)
    head = (ys > hz - 0.025 * ss(0.66, 0.58, xs) - 0.004) & (xs > 0.55)
    col = np.where((head & (ys < hz + 0.03))[..., None], rgb(112, 140, 92), col)
    lx, top = 0.61, hz - 0.06
    tower = (np.abs(xs - lx) < 0.006 + (ys - top) * 0.05) & (ys > top) & (ys < hz)
    band = ((ys - top) / 0.012).astype(int) % 2 == 0
    col[tower & band] = rgb(240, 232, 212)
    col[tower & ~band] = rgb(168, 72, 54)
    col[np.hypot(xs - lx, ys - top + 0.004) < 0.006] = rgb(236, 200, 110)
    far = 0.53 + 0.015 * np.sin(xs * 22 + 1.0)
    near = 0.57 + 0.02 * np.sin(xs * 14 + 2.2)
    col = np.where((ys > far)[..., None], rgb(140, 184, 104), col)
    col = np.where((ys > near)[..., None], rgb(104, 160, 84), col)
    return np.clip(col, 0, 1)
