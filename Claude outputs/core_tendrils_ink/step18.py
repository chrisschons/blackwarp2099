"""A string of ink sprawling sporadically toward the top-right edge: long smooth runs broken by
bursts (curls, quick back-and-forth, hooks). Shapes packed tighter in the first third.
Otherwise as step14: grows with swells and pinches, blobs from 25% ramping up, 50% white veil at
the halfway point, purple final shape."""
import math, random, sys
import cairo

W, H = 1440, 810
START = (180, 690)
TARGET = (1750, 140)           # it heads this way (out the right edge, upper part), loosely
MARGIN = 90                    # keeps away from the top and bottom until it reaches the right edge
R0, R1, GROW = 11, 95, 25          # end size about 120 instead of 200
SPACING_FIRST, SPACING_REST = 5, 18     # px between shapes: tight in the first third, then normal
SIZE_WOBBLE, WOBBLE_EVERY = 0.32, 7
HARM = [2, 3, 4, 5, 6]
DEFORM_FROM = 0.75             # no deformation before this
STEP_SIZE = {2: 0.060, 3: 0.046, 4: 0.028, 5: 0.012, 6: 0.005}   # bigger steps: less distance to drift in
DAMP = 0.985


def sstep(a, b, x):
    k = min(max((x - a) / (b - a), 0.0), 1.0); return k * k * (3 - 2 * k)


def sprawl(rng, step=4.0, max_len=3200):
    """Grown in small steps. Calm: a little drift, steering loosely toward TARGET. Now and then a
    burst: a curl (steady hard turn), a zigzag (turn flipping side), or a hook (one sharp swing);
    bursts get likelier further along. Smoothed afterwards so the line stays fluid."""
    x, y = START
    h = math.atan2(TARGET[1] - y, TARGET[0] - x) + rng.uniform(-0.3, 0.3)
    pts = [(x, y)]; burst = None; drift = 0.0; length = 0.0
    while length < max_len:
        u = length / max_len
        if burst is None:
            drift = drift * 0.95 + rng.gauss(0, 0.012)
            to = math.atan2(TARGET[1] - y, TARGET[0] - x)
            h += drift + ((to - h + math.pi) % math.tau - math.pi) * 0.02
            # soft walls top and bottom: turn back toward the middle (not past the right edge)
            if x < W - 100:
                if y < MARGIN:
                    h += ((math.pi / 2 * 0.3 - h + math.pi) % math.tau - math.pi) * 0.06 * (1 - y / MARGIN)
                elif y > H - MARGIN:
                    h += ((-math.pi / 2 * 0.3 - h + math.pi) % math.tau - math.pi) * 0.06 * ((y - (H - MARGIN)) / MARGIN)
            if rng.random() < 0.004 + 0.012 * u:          # sporadic, more often later
                kind = rng.choice(["curl", "curl", "zigzag", "hook"])
                n = rng.randint(25, 70)
                burst = dict(kind=kind, n=n, i=0, side=rng.choice([-1, 1]),
                             rate=rng.uniform(0.06, 0.13), flip=rng.randint(6, 14))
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
    for _ in range(4):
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
        if u >= DEFORM_FROM:
            for h in HARM:
                coef[h][0] = coef[h][0] * DAMP + rng.gauss(0, STEP_SIZE[h])
                coef[h][1] = coef[h][1] * DAMP + rng.gauss(0, STEP_SIZE[h])
        env = max((u - DEFORM_FROM) / (1 - DEFORM_FROM), 0.0) ** 1.8
        base = R0 + (R1 - R0) * u + GROW * env
        walked = u * 140                                    # wobble keyed to distance, not shape count
        r = base * (1 + SIZE_WOBBLE * (1 - sstep(0.88, 1.0, u)) * wobble(walked / WOBBLE_EVERY * 1.0))
        o = outline(x, y, r, {h: (a * env, b * env) for h, (a, b) in coef.items()})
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
    sheet([render(s) for s in seeds], "step18_sheet.png")
    sheet([render(s, line=(1, 1, 1)) for s in seeds], "step18_sheet_whitelines.png")
    render(4, line=(1, 1, 1)).write_to_png("step18_whitelines.png")
