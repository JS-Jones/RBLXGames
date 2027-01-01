"""Image textures for Mortimer's room (game 009). Owner: world-builder. All painted here from noise and shapes.

  floor_atlas()   1024: 8 worn walnut floorboards (1.6 x 12.8 studs each), grain, knots, scratches, dirty edges, sheen
  wallpaper()     1024 tile = 3 x 3 studs: dusty sage paper, hand-printed little sailboats, scallop shells and starfish
                  (half-drop repeat, slightly crooked stamps, misregistered coral ink, faded ink coverage), paper seams
  beadboard()     512 x 1024 tile = 1.6 x 3.2 studs: cream-painted tongue-and-groove, brush strokes, scuffed foot
  knit()          512 x 1024: chunky knit rug, 1.2 studs along u (wraps) x the rug's 3-stud width (cream, navy, saffron)
  window_view()   512: the evening outside (golden low sky, the sea, a headland with his old lighthouse)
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
def floor_atlas(n=1024, boards=8, seed=3):
    rng = RNG(seed)
    bw = n // boards
    ys, xs = np.mgrid[0:n, 0:n].astype(float)
    col_i = (xs // bw).astype(int)
    lx = xs - col_i * bw                       # 0..bw within the board
    big = pnoise(n, n, 6, 220, seed)           # long wavy grain warp
    mid = pnoise(n, n, 2.5, 40, seed + 1)
    fine = pnoise(n, n, 0.8, 9, seed + 2)
    fig = pnoise(n, n, 40, 160, seed + 3)
    tone = rng.uniform(0, 1, boards)
    period = rng.uniform(7, 14, boards)
    phase = rng.uniform(0, 1, boards)
    t = lx / period[col_i] + phase[col_i] + big * 1.6 + mid * 0.25 + 0.012 * ys * np.sin(col_i * 1.7)
    # knots: distort the grain round them and darken
    knot = np.zeros((n, n))
    for b in range(boards):
        for _ in range(rng.integers(0, 3)):
            kx, ky = b * bw + rng.uniform(25, bw - 25), rng.uniform(40, n - 40)
            rx, ry = rng.uniform(5, 10), rng.uniform(10, 22)
            d2 = ((xs - kx) / rx) ** 2 + ((ys - ky) / ry) ** 2
            inb = col_i == b
            t = t + np.where(inb, 2.2 * np.exp(-d2 * 0.25) * np.sign(xs - kx), 0)
            knot = np.maximum(knot, np.where(inb, np.exp(-d2 * 1.5), 0))
    fr = t % 1.0
    grain = ss(0.62, 0.9, fr) * (1 - ss(0.9, 1.0, fr))
    grain = np.clip(grain * 0.85 + np.abs(fine) * 0.18, 0, 1)
    lo, hi = rgb(78, 48, 30), rgb(126, 84, 52)
    base = lo + (hi - lo) * (tone[col_i][..., None] * 0.7 + 0.3 * (fig[..., None] * 0.35 + 0.5))
    colr = base * (1 - 0.3 * grain[..., None]) * (1 - 0.55 * knot[..., None])
    # wear: paler, smoother lanes down the middle of some boards
    wear = np.clip(pnoise(n, n, 30, 260, seed + 9) * 0.6 + 0.1, 0, 1) * ss(0, 30, lx) * ss(0, 30, bw - lx)
    colr = colr * (1 + 0.16 * wear[..., None])
    # scratches and dents
    img = Image.new("L", (n, n), 0)
    dr = ImageDraw.Draw(img)
    for _ in range(420):
        x0, y0 = rng.uniform(0, n), rng.uniform(0, n)
        ang = rng.normal(np.pi / 2, 0.5) if rng.random() < 0.7 else rng.uniform(0, np.pi)
        ln = rng.uniform(8, 70)
        dr.line([(x0, y0), (x0 + np.cos(ang) * ln, y0 + np.sin(ang) * ln)], fill=int(rng.uniform(90, 220)), width=1)
    for _ in range(160):
        x0, y0, r = rng.uniform(0, n), rng.uniform(0, n), rng.uniform(1, 2.5)
        dr.ellipse([x0 - r, y0 - r, x0 + r, y0 + r], fill=255)
    scr = np.asarray(img, float) / 255
    colr = colr * (1 + 0.22 * scr[..., None])
    # dirty, darkened board edges and the gap shadow
    edge = 1 - ss(0, 7, lx) * ss(0, 7, bw - 1 - lx)
    colr = colr * (1 - 0.45 * edge[..., None])
    h = -0.0045 * grain - 0.003 * scr - 0.03 * (1 - ss(0, 6, lx) * ss(0, 6, bw - 1 - lx)) - 0.006 * knot
    h += 0.002 * fig
    rough = np.clip(0.36 + 0.22 * grain + 0.25 * edge + 0.18 * scr - 0.1 * wear, 0.2, 0.95)
    return np.clip(colr, 0, 1), h, rough


# ------------------------------------------------------------------ wallpaper
SAGE = rgb(140, 156, 126)
INK = rgb(184, 190, 162)
CORAL = rgb(170, 132, 110)
TEAL = rgb(92, 118, 112)


def _boat(d, cx, cy, s, ang, fill, accent):
    def P(pts):
        c, sn = np.cos(ang), np.sin(ang)
        return [(cx + (x * c - y * sn) * s, cy + (x * sn + y * c) * s) for x, y in pts]
    d.polygon(P([(-0.5, 0.18), (0.5, 0.18), (0.36, 0.36), (-0.34, 0.36)]), fill=accent)       # hull
    d.polygon(P([(0.02, -0.55), (0.02, 0.12), (0.42, 0.12)]), fill=fill)                       # mainsail
    d.polygon(P([(-0.04, -0.42), (-0.04, 0.12), (-0.36, 0.12)]), fill=fill)                    # jib
    d.line(P([(0.0, -0.6), (0.0, 0.18)]), fill=accent, width=max(1, int(s * 0.05)))
    d.polygon(P([(0.0, -0.62), (0.16, -0.57), (0.0, -0.52)]), fill=accent)                     # pennant
    for k, ox in enumerate((-0.35, 0.05)):
        d.arc([cx + (ox - 0.18) * s, cy + 0.38 * s, cx + (ox + 0.18) * s, cy + 0.56 * s], 200, 340, fill=fill,
              width=max(1, int(s * 0.045)))


def _shell(d, cx, cy, s, ang, fill, line):
    a0 = np.degrees(ang)
    d.pieslice([cx - 0.42 * s, cy - 0.4 * s, cx + 0.42 * s, cy + 0.44 * s], 200 + a0, 340 + a0, fill=fill)
    for k in range(7):
        a = np.radians(205 + a0 + k * 21.6)
        d.line([(cx, cy + 0.02 * s), (cx + np.cos(a) * 0.4 * s, cy + 0.02 * s + np.sin(a) * 0.42 * s)], fill=line,
               width=max(1, int(s * 0.035)))
    d.polygon([(cx - 0.14 * s, cy + 0.02 * s), (cx + 0.14 * s, cy + 0.02 * s), (cx + 0.1 * s, cy + 0.16 * s),
               (cx - 0.1 * s, cy + 0.16 * s)], fill=fill)


def _star(d, cx, cy, s, ang, fill):
    pts = []
    for k in range(10):
        r = 0.3 if k % 2 == 0 else 0.12
        a = ang + k * np.pi / 5 - np.pi / 2
        pts.append((cx + np.cos(a) * r * s, cy + np.sin(a) * r * s))
    d.polygon(pts, fill=fill)


def wallpaper(n=1024, studs=3.0, seed=5):
    rng = RNG(seed)
    up = 2
    N = n * up
    px = N / studs                              # px per stud at the drawing scale
    main = Image.new("L", (N, N), 0)
    acc = Image.new("L", (N, N), 0)
    dm, da = ImageDraw.Draw(main), ImageDraw.Draw(acc)
    # half-drop grid: 2 x 2 cells per tile, odd columns dropped by half a cell
    cell = studs / 2
    motifs = []
    for i in range(2):
        for j in range(2):
            x = (i + 0.5) * cell
            y = (j + 0.5 + 0.5 * (i % 2)) * cell
            motifs.append(("boat" if (i + j) % 2 == 0 else "shell", x, y))
            motifs.append(("star", x + cell * 0.5, y + cell * 0.02))
    for kind, x, y in motifs:
        for ox in (-studs, 0, studs):          # draw wrapped copies so the tile repeats seamlessly
            for oy in (-studs, 0, studs):
                cx, cy = (x + ox) * px, (y + oy) * px
                if not (-px < cx < N + px and -px < cy < N + px):
                    continue
                r2 = np.random.default_rng(int((x * 13 + y * 7) * 100))
                ang = r2.normal(0, 0.09)
                if kind == "boat":
                    _boat(dm, cx, cy, 0.72 * px, ang, 255, 0)
                    _boat(da, cx + 3, cy + 2, 0.72 * px, ang, 0, 255)
                elif kind == "shell":
                    _shell(dm, cx, cy, 0.62 * px, ang, 255, 0)
                else:
                    _star(da, cx, cy, 0.34 * px, ang + 0.3, 255)
    main = np.asarray(main.resize((n, n), Image.LANCZOS), float) / 255
    acc = np.asarray(acc.resize((n, n), Image.LANCZOS), float) / 255
    # hand-printed: patchy ink coverage
    cov = np.clip(0.75 + 0.35 * pnoise(n, n, 6, seed=seed + 1) + 0.15 * pnoise(n, n, 1.2, seed=seed + 2), 0.25, 1)
    main, acc = main * cov, acc * np.clip(cov + 0.1, 0, 1)
    ys, xs = np.mgrid[0:n, 0:n].astype(float)
    strip = (xs >= n / 2).astype(float)
    paper = SAGE * (1 + 0.025 * (strip[..., None] - 0.5)) * (1 + 0.018 * pnoise(n, n, 60, seed=seed + 3)[..., None])
    fib = pnoise(n, n, 0.7, 3.0, seed + 4)
    paper = paper * (1 + 0.025 * fib[..., None])
    col = paper * (1 - main[..., None]) + INK * main[..., None]
    col = col * (1 - acc[..., None]) + CORAL * acc[..., None]
    seam = np.exp(-((xs % (n / 2)) / 1.5) ** 2) + np.exp(-(((n / 2) - (xs % (n / 2))) / 1.5) ** 2)
    col = col * (1 - 0.08 * seam[..., None])
    h = 0.0015 * main + 0.0012 * acc + 0.0006 * fib + 0.002 * seam
    rough = np.clip(0.82 - 0.14 * main - 0.1 * acc, 0, 1)
    return np.clip(col, 0, 1), h, rough


# ------------------------------------------------------------------ beadboard (cream wainscoting)
CREAM = rgb(206, 186, 150)


def beadboard(w=512, hgt=1024, boards=4, seed=8):
    ys, xs = np.mgrid[0:hgt, 0:w].astype(float)
    bw = w / boards
    lx = xs % bw
    bi = (xs // bw).astype(int)
    groove = np.exp(-(lx / 2.2) ** 2) + np.exp(-((bw - lx) / 2.2) ** 2)
    bead = np.exp(-((lx - bw * 0.5) / 2.0) ** 2) * 0.6
    brush = pnoise(hgt, w, 0.6, 30, seed)
    blot = pnoise(hgt, w, 50, seed=seed + 1)
    tone = 1 + 0.03 * np.sin(bi * 2.3)[..., None] if False else (1 + 0.025 * np.sin(bi * 2.3))
    col = CREAM * (tone * (1 + 0.025 * brush + 0.03 * blot))[..., None]
    col = col * (1 - 0.35 * groove[..., None])
    # scuffs and grime toward the floor (v = 1 at the bottom)
    foot = ss(0.75, 1.0, ys / hgt)
    grime = np.clip(pnoise(hgt, w, 14, seed=seed + 2) * 0.5 + 0.4, 0, 1) * foot
    col = col * (1 - 0.18 * grime[..., None])
    h = -0.012 * groove - 0.004 * bead + 0.0008 * brush
    rough = np.clip(0.5 + 0.06 * brush + 0.25 * groove + 0.2 * grime, 0, 1)
    return np.clip(col, 0, 1), h, rough


# ------------------------------------------------------------------ knitted rug
def knit(w=512, hgt=1024, cols_u=10, rows=24, seed=11):
    """Chunky stockinette: columns of V stitches along the rug's length (u); colour stripes across its width (v)."""
    ys, xs = np.mgrid[0:hgt, 0:w].astype(float)
    # stitch grid: stitch columns run along u (the rug's length); each stitch is a pair of slanted loops
    su = w / cols_u
    sv = hgt / rows
    cu = (xs % su) / su                         # 0..1 inside a stitch (along the length)
    cv = (ys % sv) / sv                         # across: two legs of the V
    leg = np.where(cv < 0.5, cv * 2, (1 - cv) * 2)   # 0 at the V's edge, 1 at its spine
    # each leg is a slanted, puffy loop
    slant = (cu + (leg - 0.5) * 0.6) % 1.0
    loop = np.sin(np.pi * slant) ** 1.6 * np.sin(np.pi * np.clip(leg * 1.02, 0, 1)) ** 0.5
    fuzz = pnoise(hgt, w, 0.7, seed=seed)
    ply = 0.5 + 0.5 * np.sin((slant * 6 + leg * 2) * np.pi)
    row = (ys // sv).astype(int)
    v = (row + 0.5) / rows
    navy, cream, saffron, sage, rose = rgb(44, 58, 92), rgb(196, 176, 142), rgb(222, 160, 52), rgb(122, 142, 112), rgb(196, 122, 112)
    stripe = np.zeros(v.shape + (3,)) + cream
    def band(a, b, c):
        m = ((v > a) & (v < b)) | ((v > 1 - b) & (v < 1 - a))
        stripe[m] = c
    band(0.0, 0.13, navy)
    band(0.17, 0.21, saffron)
    band(0.25, 0.3, navy)
    band(0.46, 0.54, rose)
    band(0.49, 0.51, cream)
    col = stripe * (0.55 + 0.45 * loop)[..., None] * (1 + 0.06 * fuzz + 0.05 * ply)[..., None]
    h = 0.07 * loop + 0.006 * ply + 0.003 * fuzz
    rough = np.full(h.shape, 0.95)
    return np.clip(col, 0, 1), h, rough


# ------------------------------------------------------------------ the evening outside
def window_view(n=512, seed=13):
    ys, xs = np.mgrid[0:n, 0:n].astype(float) / n
    hz = 0.6
    sky_hi, sky_mid, sky_lo = rgb(120, 118, 150), rgb(236, 150, 104), rgb(255, 206, 132)
    t = np.clip(ys / hz, 0, 1)
    sky = sky_hi + (sky_mid - sky_hi) * ss(0.0, 0.75, t)[..., None]
    sky = sky + (sky_lo - sky) * ss(0.7, 1.0, t)[..., None]
    sun = np.exp(-(((xs - 0.62) ** 2 + (ys - 0.53) ** 2) / 0.0025))
    sky = sky + sun[..., None] * rgb(255, 240, 200) * 1.2
    cloud = np.clip(pnoise(n, n, 40, 8, seed) * 0.6 - 0.2, 0, 1) * ss(0.1, 0.5, t) * (1 - ss(0.75, 0.95, t))
    sky = sky * (1 - cloud[..., None] * 0.25) + cloud[..., None] * rgb(250, 170, 130) * 0.25
    sea_d, sea_l = rgb(46, 70, 92), rgb(96, 110, 126)
    st = np.clip((ys - hz) / (1 - hz), 0, 1)
    sea = sea_l + (sea_d - sea_l) * st[..., None]
    glit = np.clip(pnoise(n, n, 6, 1.2, seed + 1), 0, None) * np.exp(-((xs - 0.62) / (0.05 + 0.2 * st)) ** 2)
    sea = sea + glit[..., None] * rgb(255, 200, 120) * 0.7
    col = np.where((ys < hz)[..., None], sky, sea)
    # a headland on the left with his old lighthouse
    land = hz - 0.08 * ss(0.4, 0.0, xs) - 0.01 * np.sin(xs * 40) * (xs < 0.4)
    m = (ys > land) & (ys < hz + 0.02) & (xs < 0.42)
    col[m] = rgb(70, 64, 80)
    lh = (np.abs(xs - 0.16) < 0.012 + (ys - 0.42) * 0.03) & (ys > 0.42) & (ys < land + 0.01)
    col[lh] = rgb(96, 88, 104)
    beam = np.exp(-((ys - 0.43) / 0.006) ** 2) * ss(0.16, 0.5, xs) * (1 - ss(0.3, 0.55, xs))
    col = col + beam[..., None] * rgb(255, 230, 170) * 0.5
    lamp = np.exp(-(((xs - 0.16) ** 2 + (ys - 0.425) ** 2) / 0.00006))
    col = col + lamp[..., None] * rgb(255, 240, 190)
    return np.clip(col, 0, 1.4)
