"""Image textures for Mortimer's room (game 009). Owner: world-builder. All painted here from shapes (no photo noise).

Saturday-morning-cartoon look (owner, 2027-01-01: "more cartoony and a happier mood"): flat, clean, saturated
colours with a soft two-tone shade, rounded edges in the height maps and hardly any other normal detail.

  floor_atlas()   1024: 8 wide honey-yellow planks (one atlas column per board), a painted highlight and shade edge,
                  two or three big cartoon grain swooshes each
  wallpaper()     1024 tile = 6 x 6 studs: calm sky-blue paper with chunky white clouds (two-tone) and little dots
  beadboard()     512 x 1024 tile = 1.6 x 3.2 studs: clean cream boards, soft grooves
  knit()          512 x 1024: chunky knit rug, 1.2 studs along u (wraps) x the rug's 3-stud width (blue, white, sun
                  yellow, mint)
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
HONEY = rgb(236, 168, 78)
HONEY_HI = rgb(250, 196, 110)
HONEY_LO = rgb(206, 134, 58)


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
SKY = rgb(176, 222, 242)
CLOUD = rgb(250, 253, 255)
CLOUD_LO = rgb(218, 238, 250)
DOT = rgb(204, 234, 248)


def _cloud(d, cx, cy, s, fill):
    for (ox, oy, r) in ((-0.42, 0.06, 0.26), (-0.12, -0.14, 0.34), (0.24, -0.06, 0.3), (0.5, 0.1, 0.2)):
        d.ellipse([cx + (ox - r) * s, cy + (oy - r) * s, cx + (ox + r) * s, cy + (oy + r) * s], fill=fill)
    d.rounded_rectangle([cx - 0.62 * s, cy + 0.0 * s, cx + 0.68 * s, cy + 0.3 * s], radius=0.15 * s, fill=fill)


def wallpaper(n=1024, studs=6.0, seed=5):
    up = 2
    N = n * up
    px = N / studs
    cl = Image.new("L", (N, N), 0)
    lo = Image.new("L", (N, N), 0)
    dt = Image.new("L", (N, N), 0)
    dc, dl, dd = ImageDraw.Draw(cl), ImageDraw.Draw(lo), ImageDraw.Draw(dt)
    cell = studs / 2
    motifs = []
    for i in range(2):
        for j in range(2):
            x = (i + 0.5) * cell
            y = (j + 0.5 + 0.5 * (i % 2)) * cell
            motifs.append(("cloud" if (i + j) % 2 == 0 else "dots", x, y))
    for kind, x, y in motifs:
        for ox in (-studs, 0, studs):
            for oy in (-studs, 0, studs):
                cx, cy = (x + ox) * px, (y + oy) * px
                if not (-2 * px < cx < N + 2 * px and -2 * px < cy < N + 2 * px):
                    continue
                if kind == "cloud":
                    s = 1.55 * px
                    _cloud(dl, cx, cy, s, 255)
                    _cloud(dc, cx, cy - 0.09 * s, s * 0.97, 255)
                else:
                    for (ax, ay, r) in ((0, 0, 0.16), (-0.75, 0.55, 0.1), (0.7, -0.6, 0.1), (0.8, 0.7, 0.07),
                                        (-0.7, -0.75, 0.07)):
                        dd.ellipse([cx + (ax - r) * px, cy + (ay - r) * px, cx + (ax + r) * px, cy + (ay + r) * px],
                                   fill=255)
    f = lambda im: np.asarray(im.resize((n, n), Image.LANCZOS), float) / 255  # noqa: E731
    cl, lo, dt = f(cl), f(lo), f(dt)
    col = SKY + (DOT - SKY) * dt[..., None]
    col = col + (CLOUD_LO - col) * lo[..., None]
    col = col + (CLOUD - col) * (cl * lo)[..., None]
    h = 0.004 * lo
    rough = np.full((n, n), 0.8)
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
    blue, white, sun, mint = rgb(78, 146, 232), rgb(252, 248, 236), rgb(255, 204, 64), rgb(118, 212, 172)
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
    ys, xs = np.mgrid[0:n, 0:n].astype(float) / n
    sky = rgb(86, 168, 240) + (rgb(196, 234, 255) - rgb(86, 168, 240)) * ss(0.0, 0.75, ys)[..., None]
    col = sky.copy()
    # round cartoon sun with a soft halo (upper right)
    r = np.hypot(xs - 0.72, ys - 0.22)
    col = col + rgb(255, 250, 200) * (np.exp(-(r / 0.16) ** 2) * 0.35)[..., None]
    col = np.where((r < 0.09)[..., None], rgb(255, 222, 80), col)
    col = np.where(((r < 0.09) & (r > 0.075) & (ys > 0.22))[..., None], rgb(255, 196, 60), col)
    # a puffy two-tone cloud (upper left)
    im = Image.new("L", (n, n), 0)
    ImageDraw.Draw(im)
    _cloud(ImageDraw.Draw(im), 0.3 * n, 0.3 * n, 0.32 * n, 255)
    lo = np.asarray(im, float) / 255
    im2 = Image.new("L", (n, n), 0)
    _cloud(ImageDraw.Draw(im2), 0.3 * n, 0.3 * n - 0.03 * n, 0.31 * n, 255)
    hi = np.asarray(im2, float) / 255
    col = col + (rgb(214, 234, 250) - col) * lo[..., None]
    col = col + (rgb(255, 255, 255) - col) * (hi * lo)[..., None]
    # rolling green hills, the far one paler
    far = 0.66 + 0.05 * np.sin(xs * 7.0 + 1.0)
    near = 0.76 + 0.06 * np.sin(xs * 4.5 + 2.2)
    col = np.where((ys > far)[..., None], rgb(150, 214, 110), col)
    col = np.where((ys > near)[..., None], rgb(104, 190, 86), col)
    # his little lighthouse on the far hill (white and red stripes, a yellow lamp)
    lx, top = 0.22, 0.5
    base = 0.66 + 0.05 * np.sin(lx * 7.0 + 1.0)
    tw = 0.022 + (ys - top) * 0.05
    tower = (np.abs(xs - lx) < tw) & (ys > top) & (ys < base + 0.01)
    band = ((ys - top) / 0.035).astype(int) % 2 == 0
    col[tower & band] = rgb(250, 250, 246)
    col[tower & ~band] = rgb(226, 70, 60)
    lamp = np.hypot(xs - lx, (ys - top + 0.02) * 1.2) < 0.022
    col[lamp] = rgb(255, 220, 90)
    return np.clip(col, 0, 1)
