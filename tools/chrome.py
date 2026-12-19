"""Renders the liquid-chrome artwork: python tools/chrome.py [wordmark|device|icon|og ...]

A black/white mask is inflated into a height field (Poisson equation, like a balloon),
its normals reflect a made-up studio (sky, horizon, soft boxes), one studio per theme.
"""
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi
from scipy.sparse import coo_matrix
from scipy.sparse.linalg import cg

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "docs" / "assets"
TTF = ROOT / "tools" / "ttf"


def inflate(mask, work=520):
    """Height field (pixels) of a balloon with the mask's outline."""
    h, w = mask.shape
    k = min(1.0, work / max(h, w) * 1.6)
    small = np.asarray(Image.fromarray((mask * 255).astype("uint8")).resize((max(2, int(w * k)), max(2, int(h * k))), Image.LANCZOS)) / 255.0
    inside = small > 0.5
    idx = -np.ones(inside.shape, int)
    n = int(inside.sum())
    idx[inside] = np.arange(n)
    pad = np.pad(idx, 1, constant_values=-1)
    here = pad[1:-1, 1:-1][inside]
    rows, cols = [here], [here]
    vals = [np.full(n, 4.0)]
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        nb = pad[1 + dy:pad.shape[0] - 1 + dy, 1 + dx:pad.shape[1] - 1 + dx][inside]
        ok = nb >= 0
        rows.append(here[ok]); cols.append(nb[ok]); vals.append(np.full(ok.sum(), -1.0))
    A = coo_matrix((np.concatenate(vals), (np.concatenate(rows), np.concatenate(cols))), shape=(n, n)).tocsr()
    x, _ = cg(A, np.ones(n), rtol=1e-4, maxiter=1500)
    f = np.zeros(inside.shape)
    f[inside] = np.maximum(x, 0)
    big = ndi.zoom(f, (h / f.shape[0], w / f.shape[1]), order=1)
    big = ndi.gaussian_filter(big, 1.2 / k)
    return np.sqrt(np.maximum(big, 0) * 2) / k


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ramp(x, stops):
    xs = [s[0] for s in stops]
    cs = np.array([s[1] for s in stops], float)
    return np.stack([np.interp(x, xs, cs[:, c]) for c in range(3)], -1)


STUDIO = {
    # elevation (-1 floor .. 1 ceiling) -> colour
    "light": [(-1, (60, 74, 190)), (-.62, (238, 240, 255)), (-.34, (132, 150, 248)), (-.12, (24, 30, 160)),
              (-.02, (6, 6, 58)), (.05, (52, 92, 246)), (.15, (214, 232, 255)), (.40, (255, 255, 255)),
              (.60, (150, 166, 252)), (.80, (30, 38, 186)), (1, (196, 206, 255))],
    "dark": [(-1, (6, 8, 16)), (-.66, (130, 148, 196)), (-.46, (12, 16, 30)), (-.20, (1, 2, 8)),
             (-.02, (0, 0, 0)), (.04, (40, 80, 230)), (.12, (246, 250, 255)), (.30, (168, 190, 236)),
             (.46, (16, 24, 60)), (.68, (2, 3, 10)), (.86, (190, 210, 255)), (1, (255, 255, 255))],
}


def shade(height, theme, gain=1.0, ripple=0.16, seed=3):
    h, w = height.shape
    gy, gx = np.gradient(height * gain)
    nz = 1 / np.sqrt(1 + gx**2 + gy**2)
    nx, ny = -gx * nz, -gy * nz
    # reflection of a viewer looking straight down -z
    rx, ry, rz = 2 * nz * nx, 2 * nz * ny, 2 * nz * nz - 1
    yy, xx = np.mgrid[0:h, 0:w] / max(h, w)
    # low-frequency swirls in the room are what makes it read as liquid
    warp = (np.sin(rx * 3.1 + xx * 7 + seed) * .5 + np.sin(rx * 5.3 - yy * 9 + seed * 2) * .3 + np.sin((rx + ry) * 4 + xx * 4) * .3)
    el = np.clip(-ry + ripple * warp + .10 * rz, -1, 1)
    col = ramp(el, STUDIO[theme])
    # two soft boxes
    for (cx, cy, sx, sy, p) in ((-.55, -.62, .20, .13, 1.0), (.62, -.40, .07, .30, .8)):
        box = smooth(1.25, .75, np.abs((rx - cx) / sx)) * smooth(1.25, .75, np.abs((ry - cy) / sy)) * p
        col = col * (1 - box[..., None]) + 255 * box[..., None]
    edge = (1 - nz) ** 3
    rim = np.array([90, 130, 255] if theme == "dark" else [36, 44, 190], float)
    col = col * (1 - .45 * edge[..., None]) + rim * .45 * edge[..., None]
    return np.clip(col, 0, 255)


def chrome(mask, theme, **kw):
    """mask: float 0..1 at 2x size -> RGBA image at 1x"""
    col = shade(inflate(mask), theme, **kw)
    rgba = np.dstack([col, mask * 255]).astype("uint8")
    h, w = mask.shape
    im = Image.fromarray(rgba, "RGBA")
    a = np.asarray(im, float) / 255
    pre = np.dstack([a[..., :3] * a[..., 3:], a[..., 3]])
    pre = np.dstack([np.asarray(Image.fromarray(pre[..., c].astype("f")).resize((w // 2, h // 2), Image.BOX)) for c in range(4)])
    al = np.maximum(pre[..., 3:], 1e-4)
    return Image.fromarray((np.clip(np.dstack([pre[..., :3] / al, pre[..., 3]]), 0, 1) * 255).astype("uint8"), "RGBA")


def star(draw, cx, cy, r, pinch=.10):
    """four-point sparkle"""
    pts = []
    for i in range(360):
        t = np.radians(i)
        k = (abs(np.cos(t)) ** (2 / 3.4) , abs(np.sin(t)) ** (2 / 3.4))
        d = 1 / ((abs(np.cos(t)) ** .52 + abs(np.sin(t)) ** .52) ** (1 / .52))
        pts.append((cx + r * d * np.cos(t), cy + r * d * np.sin(t)))
    draw.polygon(pts, fill=255)


def melt(im, r):
    """round every corner and let close shapes run together"""
    a = np.asarray(im, float) / 255
    a = ndi.gaussian_filter(a, r)
    return smooth(.44, .56, a)


def text_mask(lines, size, pad, shear=.16, leading=.86, sparkle=None):
    font = ImageFont.truetype(str(TTF / "Unbounded.ttf"), size)
    font.set_variation_by_axes([900])
    boxes = [font.getbbox(t) for t in lines]
    lh = int(size * leading)
    w = max(b[2] for b in boxes) + pad * 2 + int(shear * lh * len(lines)) + pad
    h = lh * len(lines) + pad * 2 + int(size * .18)
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    for i, t in enumerate(lines):
        d.text((pad, pad + i * lh - int(size * .16)), t, font=font, fill=255)
    im = im.transform(im.size, Image.AFFINE, (1, shear, -shear * h * .5 - 0, 0, 1, 0), Image.BICUBIC)
    if sparkle:
        d = ImageDraw.Draw(im)
        bb = im.getbbox()
        for fx, fy, r in sparkle:
            star(d, bb[0] + fx * (bb[2] - bb[0]), bb[1] + fy * (bb[3] - bb[1]), r * size)
    m = melt(im, size * .020)
    ys, xs = np.where(m > .02)
    p = 8
    y0, y1, x0, x1 = max(0, ys.min() - p), ys.max() + p, max(0, xs.min() - p), xs.max() + p
    m = m[y0:y1, x0:x1]
    return m[: m.shape[0] // 2 * 2, : m.shape[1] // 2 * 2]


def save(im, name, width=None, q=86):
    if width:
        im = im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)
    OUT.mkdir(parents=True, exist_ok=True)
    im.save(OUT / name, quality=q, method=6)
    print(name, im.size, (OUT / name).stat().st_size // 1024, "KB", flush=True)


def wordmark(theme):
    m = text_mask(["stanler nvim"], 560, 60)
    save(chrome(m, theme), f"wordmark-{theme}.webp", 1800)


def wordmark_tall(theme):
    m = text_mask(["stanler", "nvim"], 480, 60, leading=1.04)
    save(chrome(m, theme), f"wordmark-tall-{theme}.webp", 1000)


def device(theme):
    """Player shell, 1200x1000 units. Screen and buttons are cut out / raised; HTML sits on top."""
    S = 2
    W, H = 1200 * S, 1000 * S

    def blank():
        im = Image.new("L", (W, H), 0)
        return im, ImageDraw.Draw(im)

    def rr(d, x0, y0, x1, y1, r, fill=255):
        d.rounded_rectangle([x0 * S, y0 * S, x1 * S, y1 * S], r * S, fill=fill)

    # body: a slab with swollen grips left and right, fins on top
    im, d = blank()
    rr(d, 70, 60, 1130, 930, 190)
    d.ellipse([10 * S, 190 * S, 420 * S, 900 * S], fill=255)
    d.ellipse([780 * S, 190 * S, 1190 * S, 900 * S], fill=255)
    body = melt(im, 26 * S)
    flat = inflate(body)
    hbody = 96 * S * (1 - np.exp(-flat / (70 * S)))  # pillow with a flattish top
    # well the screen sits in
    im, d = blank(); rr(d, 148, 118, 1052, 668, 92)
    well = np.asarray(im, float) / 255
    well = ndi.gaussian_filter(well, 7 * S)
    hbody = hbody - 34 * S * well
    col = shade(hbody, theme, gain=1.0, ripple=.13)
    alpha = body.copy()

    # raised chrome ring around the well
    im, d = blank(); rr(d, 138, 108, 1062, 678, 102); rr(d, 176, 146, 1024, 640, 66, 0)
    ring = melt(im, 2.5 * S)
    cr = shade(inflate(ring, 900), theme, ripple=.2, seed=5)
    col = col * (1 - ring[..., None]) + cr * ring[..., None]

    # buttons
    def raise_(shape, **kw):
        nonlocal col
        im, d = blank(); shape(d)
        m = melt(im, 3 * S)
        sh = ndi.shift(ndi.gaussian_filter(m, 9 * S), (8 * S, 0)) * .55
        col = col * (1 - (sh * (1 - m))[..., None])
        groove = smooth(0.02, .5, ndi.gaussian_filter(m, 4 * S)) * (1 - m)
        col = col * (1 - .8 * groove[..., None])
        c = shade(inflate(m, 800) * .8, theme, **kw)
        col = col * (1 - m[..., None]) + c * m[..., None]

    raise_(lambda d: rr(d, 200, 748, 400, 852, 52), ripple=.10, seed=1)   # up
    raise_(lambda d: rr(d, 424, 748, 624, 852, 52), ripple=.10, seed=2)   # down
    raise_(lambda d: rr(d, 648, 748, 848, 852, 52), ripple=.10, seed=4)   # toggle
    raise_(lambda d: d.ellipse([876 * S, 730 * S, 1016 * S, 870 * S], fill=255), ripple=.12, seed=6)  # all/none

    rgba = np.dstack([np.clip(col, 0, 255), alpha * 255]).astype("uint8")
    save(Image.fromarray(rgba, "RGBA").resize((1200, 1000), Image.LANCZOS), f"device-{theme}.webp", q=84)


def icon(theme):
    """favicon / logo: a chrome prompt caret"""
    S = 1024
    im = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(im)
    star(d, S / 2, S / 2, S * .495)
    d.ellipse([S * .30, S * .30, S * .70, S * .70], fill=255)
    ic = chrome(melt(im, 12), theme)
    if theme == "light":
        for s in (32, 180, 512):
            bg = Image.new("RGBA", (s, s), (0, 0, 0, 0) if s != 180 else (236, 240, 245, 255))
            g = ic.resize((s, s), Image.LANCZOS) if s != 180 else ic.resize((150, 150), Image.LANCZOS)
            bg.alpha_composite(g, ((s - g.width) // 2,) * 2)
            bg.save(OUT / f"icon-{s}.png", optimize=True)
    save(ic, f"star-{theme}.webp", 220)


def disc(theme):
    """holographic compact disc"""
    n = 1400
    y, x = (np.mgrid[0:n, 0:n] - n / 2 + .5) / (n / 2 - 4)
    r, t = np.hypot(x, y), np.arctan2(y, x)
    sector = lambda at, width: np.exp(-(np.angle(np.exp(1j * (t - at))) / width) ** 2)
    base = 168 + 52 * np.sin(2 * t + 1.1) + 26 * np.sin(5 * t - .4)
    if theme == "dark":
        base = base * .55
    col = np.dstack([base * .96, base, base * 1.12])
    hue = (t / (2 * np.pi) * 3 + r * .55) % 1
    rainbow = np.stack([.5 + .5 * np.cos(2 * np.pi * (hue - o)) for o in (0, 1 / 3, 2 / 3)], -1) * 255
    k = np.clip(sector(-2.3, .5) + sector(.85, .55) + .6 * sector(2.6, .3) + .5 * sector(-.5, .25), 0, 1)[..., None] * .82
    col = col * (1 - k) + rainbow * k
    glare = (sector(-1.75, .13) + sector(1.4, .11))[..., None]
    col = col + glare * 150 + (np.sin(r * 620) * 5)[..., None]
    px = 2 / n * 1.6
    edge = lambda at: smooth(at - px, at + px, r)
    hub = 1 - edge(.335)
    col = col * (1 - hub[..., None]) + (col * .35 + (210 if theme == "light" else 70) * .65) * hub[..., None]
    for ring in (.335, .24, .985):
        col = col + (np.exp(-((r - ring) / .006) ** 2) * 120)[..., None]
    alpha = (1 - edge(.995)) * edge(.135) * (1 - .55 * hub * edge(.2))
    rgba = np.dstack([np.clip(col, 0, 255), alpha * 255]).astype("uint8")
    save(Image.fromarray(rgba, "RGBA").resize((600, 600), Image.LANCZOS), f"disc-{theme}.webp", q=82)


JOBS = {"disc": disc, "wordmark": wordmark, "tall": wordmark_tall, "device": device, "icon": icon}


def run(job):
    JOBS[job[0]](job[1])


if __name__ == "__main__":
    names = sys.argv[1:] or list(JOBS)
    with ProcessPoolExecutor(8) as ex:
        list(ex.map(run, [(n, t) for n in names for t in STUDIO]))
