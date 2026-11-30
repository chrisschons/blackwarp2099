"""Step 18 turned around: the string starts thick and scales down toward its end (the opposite of
growing), the end deforms less, and the path breaks up more often (shorter, more frequent bursts,
plus quick jolts). A pink metablob sits at the player layer: drawn at the halfway plane, after the
faded shapes and before the full-strength ones."""
import math, random, sys
import cairo
import numpy as np

W, H = 1440, 810
START = (180, 690)
TARGET = (1750, 140)           # it heads this way (out the right edge, upper part), loosely
MARGIN = 90                    # keeps away from the top and bottom until it reaches the right edge
R0, R1, GROW = 80, 12, 0           # opposite of step 18: thick at the start, scaling down to the end
SPACING_FIRST, SPACING_REST = 5, 18     # px between shapes: tight in the first third, then normal
SIZE_WOBBLE, WOBBLE_EVERY = 0.32, 7
HARM = [2, 3, 4, 5, 6]
DEFORM_FROM = 0.75             # no deformation before this
DEFORM_AMOUNT = 0.35           # step 18 was 1.0: much calmer end
BLOB_COLOR = (1.0, 0.36, 0.72) # the pink metablob at the player layer
STEP_SIZE = {2: 0.060, 3: 0.046, 4: 0.028, 5: 0.012, 6: 0.005}   # bigger steps: less distance to drift in
DAMP = 0.985


def sstep(a, b, x):
    k = min(max((x - a) / (b - a), 0.0), 1.0); return k * k * (3 - 2 * k)


def sprawl(rng, step=4.0, max_len=4200):
    """Grown in small steps. Calm: a little drift, steering loosely toward TARGET. Now and then a
    burst: a curl (steady hard turn), a zigzag (turn flipping side), or a hook (one sharp swing);
    bursts get likelier further along. Smoothed afterwards so the line stays fluid."""
    x, y = START
    h = math.atan2(TARGET[1] - y, TARGET[0] - x) + rng.uniform(-0.3, 0.3)
    pts = [(x, y)]; burst = None; drift = 0.0; length = 0.0
    while length < max_len:
        u = length / max_len
        if burst is None:
            drift = drift * 0.93 + rng.gauss(0, 0.018)
            to = math.atan2(TARGET[1] - y, TARGET[0] - x)
            h += drift + ((to - h + math.pi) % math.tau - math.pi) * (0.02 + 0.03 * u)
            # soft walls top and bottom: turn back toward the middle (not past the right edge)
            if x < W - 100:
                if y < MARGIN:
                    h += ((math.pi / 2 * 0.3 - h + math.pi) % math.tau - math.pi) * 0.06 * (1 - y / MARGIN)
                elif y > H - MARGIN:
                    h += ((-math.pi / 2 * 0.3 - h + math.pi) % math.tau - math.pi) * 0.06 * ((y - (H - MARGIN)) / MARGIN)
            if rng.random() < 0.003:                      # a jolt: one quick kick, no burst
                h += rng.choice([-1, 1]) * rng.uniform(0.35, 0.9)
            if rng.random() < 0.010 + 0.022 * u:          # sporadic, more often later
                kind = rng.choice(["curl", "zigzag", "zigzag", "hook", "hook"])
                n = rng.randint(10, 45)
                burst = dict(kind=kind, n=n, i=0, side=rng.choice([-1, 1]),
                             rate=rng.uniform(0.05, 0.18), flip=rng.randint(4, 12))
        else:
            b = burst; b["i"] += 1
            if b["kind"] == "curl":
                h += b["side"] * b["rate"] * math.sin(math.pi * b["i"] / b["n"]) * 1.6
            elif b["kind"] == "zigzag":
                if b["i"] % b["flip"] == 0:
                    b["side"] = -b["side"]
                h += b["side"] * b["rate"] * 0.9
            else:  # hook: one swing, then straighten
                h += b["side"] * b["rate"] * 2.2 * max(0.0, 1 - b["i"] / (b["n"] * 0.4))
            if b["i"] >= b["n"]:
                burst = None
        x += math.cos(h) * step; y += math.sin(h) * step; length += step
        pts.append((x, y))
        if x > W + 260 or y < -400 or y > H + 400:                         # well past the edge
            break
    # smooth (moving average, a few passes): fluid ink, no corners
    for _ in range(3):
        pts = [pts[0]] + [((a[0] + 2 * b[0] + c[0]) / 4, (a[1] + 2 * b[1] + c[1]) / 4)
                          for a, b, c in zip(pts[:-2], pts[1:-1], pts[2:])] + [pts[-1]]
    return pts


def place(pts):
    """Positions along the line: tight spacing for the first third, easing to normal."""
    cum = [0.0]
    for a, b in zip(pts[:-1], pts[1:]):
        cum.append(cum[-1] + math.dist(a, b))
    total = cum[-1]; out = []; s = 0.0; j = 0
    while s <= total:
        while j < len(cum) - 2 and cum[j + 1] < s:
            j += 1
        f = (s - cum[j]) / max(cum[j + 1] - cum[j], 1e-6)
        p = (pts[j][0] + (pts[j + 1][0] - pts[j][0]) * f, pts[j][1] + (pts[j + 1][1] - pts[j][1]) * f)
        u = s / total
        out.append((p, u))
        s += SPACING_FIRST + (SPACING_REST - SPACING_FIRST) * sstep(0.28, 0.40, u)
    return out


def outline(x, y, r, coef, n=96):
    o = []
    for k in range(n):
        th = k / n * math.tau
        m = 1 + sum(a * math.cos(hh * th) + b * math.sin(hh * th) for hh, (a, b) in coef.items())
        o.append((x + math.cos(th) * r * max(m, 0.35), y + math.sin(th) * r * max(m, 0.35)))
    return o


def metablob(c, x, y, r, rng, line):
    """A pink metaball: a few circles around (x, y) whose fields merge into one soft shape."""
    balls = [(x, y, r * 1.5)]
    a0 = rng.uniform(0, math.tau)
    for k in range(5):
        a = a0 + k * math.tau / 5 + rng.uniform(-0.4, 0.4); d = r * rng.uniform(1.6, 2.4)
        balls.append((x + math.cos(a) * d, y + math.sin(a) * d, r * rng.uniform(0.6, 1.0)))
    pad = int(r * 5)
    x0, y0 = max(int(x) - pad, 0), max(int(y) - pad, 0)
    x1, y1 = min(int(x) + pad, W), min(int(y) + pad, H)
    if x1 <= x0 or y1 <= y0:
        return
    gy, gx = np.mgrid[y0:y1, x0:x1].astype(float) + 0.5
    f = np.zeros_like(gx)
    for bx, by, br in balls:
        f += br * br / ((gx - bx) ** 2 + (gy - by) ** 2 + 1.0)
    f = np.minimum(f, 3.0)                                       # flat inside: no stray edge marks
    gyf, gxf = np.gradient(f)
    d = (f - 1.0) / np.maximum(np.hypot(gxf, gyf), 1e-6)       # ~signed distance to the edge, px
    inside = np.clip(d + 0.5, 0, 1)
    edge = np.clip(2.5 - np.abs(d), 0, 1) * (f < 2.0)          # a ~4 px outline
    rgb = np.array(BLOB_COLOR)[None, None, :] * (1 - edge)[..., None] + np.array(line)[None, None, :] * edge[..., None]
    a = np.maximum(inside, edge)
    argb = np.zeros((y1 - y0, x1 - x0, 4), np.uint8)              # BGRA, premultiplied
    argb[..., 0] = (rgb[..., 2] * a * 255).astype(np.uint8)
    argb[..., 1] = (rgb[..., 1] * a * 255).astype(np.uint8)
    argb[..., 2] = (rgb[..., 0] * a * 255).astype(np.uint8)
    argb[..., 3] = (a * 255).astype(np.uint8)
    stride = cairo.ImageSurface.format_stride_for_width(cairo.FORMAT_ARGB32, x1 - x0)
    buf = np.zeros((y1 - y0, stride), np.uint8); buf[:, :(x1 - x0) * 4] = argb.reshape(y1 - y0, -1)
    s = cairo.ImageSurface.create_for_data(memoryview(buf), cairo.FORMAT_ARGB32, x1 - x0, y1 - y0, stride)
    c.set_source_surface(s, x0, y0); c.paint()


def render(seed, fill=(0, 0, 0, 1), line=(0, 0, 0), cap=(0.48, 0.18, 0.78, 1), show_path=False):
    rng = random.Random(seed)
    pts = sprawl(rng)
    shapes = place(pts)
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H); c = cairo.Context(surf)
    c.set_source_rgb(1, 1, 1); c.paint()
    wob = [rng.uniform(-1, 1) for _ in range(256)]
    def wobble(v):
        i0 = int(v); f = v - i0; f = f * f * (3 - 2 * f)
        return wob[i0 % 256] + (wob[(i0 + 1) % 256] - wob[i0 % 256]) * f
    coef = {h: [0.0, 0.0] for h in HARM}
    half = next(i for i, (_, u) in enumerate(shapes) if u >= 0.5)
    walked = 0.0
    for i, ((x, y), u) in enumerate(shapes):
        if i == half:
            c.rectangle(0, 0, W, H); c.set_source_rgba(1, 1, 1, 0.5); c.fill()
            metablob(c, x, y, R0 + (R1 - R0) * u, random.Random(seed * 31 + 5), line)
        if u >= DEFORM_FROM:
            for h in HARM:
                coef[h][0] = coef[h][0] * DAMP + rng.gauss(0, STEP_SIZE[h])
                coef[h][1] = coef[h][1] * DAMP + rng.gauss(0, STEP_SIZE[h])
        env = max((u - DEFORM_FROM) / (1 - DEFORM_FROM), 0.0) ** 1.8
        base = R0 + (R1 - R0) * u + GROW * env
        walked = u * 140                                    # wobble keyed to distance, not shape count
        r = base * (1 + SIZE_WOBBLE * (1 - sstep(0.88, 1.0, u)) * wobble(walked / WOBBLE_EVERY * 1.0))
        o = outline(x, y, r, {h: (a * env * DEFORM_AMOUNT, b * env * DEFORM_AMOUNT) for h, (a, b) in coef.items()})
        c.move_to(*o[0])
        for q in o[1:]:
            c.line_to(*q)
        c.close_path()
        last = i == len(shapes) - 1
        c.set_source_rgba(*(cap if last else fill)); c.fill_preserve()
        c.set_source_rgb(*line); c.set_line_width(5 if last else 1.2); c.stroke()
    if show_path:
        c.set_source_rgba(1, 0, 0, 0.8); c.set_line_width(1)
        c.move_to(*pts[0])
        for p in pts[1:]:
            c.line_to(*p)
        c.stroke()
    return surf


def sheet(surfs, out):
    s = cairo.ImageSurface(cairo.FORMAT_RGB24, W + 6, H + 6); c = cairo.Context(s)
    c.set_source_rgb(0.8, 0.8, 0.8); c.paint()
    for i, sf in enumerate(surfs):
        c.save(); c.translate((i % 2) * (W / 2 + 6), (i // 2) * (H / 2 + 6)); c.scale(0.5, 0.5)
        c.set_source_surface(sf, 0, 0); c.paint(); c.restore()
    s.write_to_png(out)


if __name__ == "__main__":
    seeds = (4, 7, 12, 21)
    sheet([render(s) for s in seeds], "step19_sheet.png")
    sheet([render(s, line=(1, 1, 1)) for s in seeds], "step19_sheet_whitelines.png")
    render(4, line=(1, 1, 1)).write_to_png("step19_whitelines.png")
