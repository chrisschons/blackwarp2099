"""Strung paths + Chris's SVG cross-sections + the plane + topo contour lines.

Each tendril picks a sequence of shapes (calm set and varied set) and morphs from one to the next
every `KEY_LEN` screen px; across the plane the calm sequence blends into the varied one. Shapes
turn with the path's heading (plus a random offset per key, sometimes mirrored)."""
import math, random, sys
import numpy as np
import cairo
import proto, plane, strung
import shapes_svg as S

CALM, _ = S.load("shapes-calm.svg")
VARIED, _ = S.load("shapes-varied.svg")
KEY_LEN = 260.0          # screen px between shape keys
SPACING = 7.0            # screen px between rings
RSCALE = 1.0
DEPTH_SPAN = plane.DEPTH_SPAN
TH = np.linspace(0, math.tau, S.N, endpoint=False)


def keyseq(rng, pool, n):
    out = []
    for _ in range(n):
        p = pool[rng.randrange(len(pool))]
        if rng.random() < 0.5:
            p = p[::-1].copy()
        out.append((p, rng.uniform(0, math.tau)))
    return out


def rotated(prof, rot):
    """prof sampled at angle th - rot."""
    return np.interp((TH - rot) % math.tau, np.append(TH, math.tau), np.append(prof, prof[0]))


def tendril(rng, front=(150, 900), kw=None):
    A = proto.anchor_for(rng)
    C = (proto.CX + rng.uniform(-0.6, 0.6) * proto.W, proto.CY + rng.uniform(-0.6, 0.6) * proto.H)
    knob = rng.random() < 0.5
    flen = rng.uniform(*front) if not knob else rng.uniform(80, 240)
    fdepth = 1600 if not knob else rng.uniform(80, 700)
    beh, d_beh, fr, d_fr = strung.strung(rng, A, C, flen, fdepth, **(kw or {}))
    pts = [(p[0], p[1], d) for p, d in zip(beh, d_beh)]
    for p, d in zip(fr, d_fr):
        s = proto.scale_at(d)
        pts.append((proto.CX + (p[0] - proto.CX) * s, proto.CY + (p[1] - proto.CY) * s, d))
    # resample by screen length
    P = np.array(pts)
    seg = np.hypot(np.diff(P[:, 0]), np.diff(P[:, 1]))
    cum = np.concatenate([[0], np.cumsum(seg)]); total = cum[-1]
    ss = np.arange(0, total, SPACING)
    xs = np.interp(ss, cum, P[:, 0]); ys = np.interp(ss, cum, P[:, 1]); ds = np.interp(ss, cum, P[:, 2])
    # radius: grows toward the front, slow swell and pinch
    r1 = rng.uniform(55, 130) * RSCALE; r0 = r1 * 0.22
    nz = proto.Noise1(rng)
    u = ss / max(total, 1)
    plane_u = np.interp(0, ds, u) if ds.max() >= 0 else 1.0
    grow = np.clip(u / max(plane_u, 1e-3), 0, None)
    R = (r0 + (r1 - r0) * np.minimum(grow, 1) ** 0.9) * (1 + 0.35 * np.maximum(grow - 1, 0))
    R = R * np.array([1 + 0.18 * nz(s / 140.0) for s in ss]) * np.array([proto.scale_at(d) for d in ds])
    # knob end: swell, then close in shrinking rings (the summit)
    if knob and len(R) > 10:
        n_cap = 10
        hx, hy = xs[-1] - xs[-4], ys[-1] - ys[-4]; hl = math.hypot(hx, hy) or 1
        Rend = R[-1] * 1.25
        R[-6:] = np.linspace(R[-6], Rend, 6)
        ext_x = [xs[-1] + hx / hl * (k + 1) * 3 for k in range(n_cap)]
        ext_y = [ys[-1] + hy / hl * (k + 1) * 3 for k in range(n_cap)]
        ext_R = [Rend * math.sqrt(max(1 - ((k + 1) / (n_cap + 1)) ** 2, 0.02)) for k in range(n_cap)]
        xs = np.append(xs, ext_x); ys = np.append(ys, ext_y); R = np.append(R, ext_R)
        ds = np.append(ds, [ds[-1] + 25 * (k + 1) for k in range(n_cap)])
        ss = np.append(ss, [ss[-1] + 3 * (k + 1) for k in range(n_cap)])
    # shapes
    nk = int(ss[-1] / KEY_LEN) + 3
    calm = keyseq(rng, CALM, nk); wild = keyseq(rng, VARIED, nk)
    rings = []
    for i in range(len(ss)):
        j0, j1 = max(i - 3, 0), min(i + 3, len(ss) - 1)
        head = math.atan2(ys[j1] - ys[j0], xs[j1] - xs[j0])
        kf = ss[i] / KEY_LEN; k0 = int(kf); f = kf - k0; f = f * f * (3 - 2 * f)
        def at(seq):
            a = rotated(seq[k0][0], seq[k0][1] + head); b = rotated(seq[k0 + 1][0], seq[k0 + 1][1] + head)
            return a + (b - a) * f
        front = plane.sstep(*plane.PLANE_W, ds[i])
        prof = at(calm) * (1 - front) + at(wild) * front
        rings.append(dict(x=xs[i], y=ys[i], R=R[i], d=ds[i], front=front, prof=prof))
    return dict(rings=rings, hue=rng.random(), near=ds.max())


def fields(rings, box):
    x0, y0, x1, y1 = box
    hh = np.full((y1 - y0, x1 - x0), -np.inf, np.float32); ff = np.zeros_like(hh)
    for rg in rings:
        Rmax = rg["R"] * rg["prof"].max() + 2
        ax0, ax1 = int(max(x0, rg["x"] - Rmax)), int(min(x1, rg["x"] + Rmax + 1))
        ay0, ay1 = int(max(y0, rg["y"] - Rmax)), int(min(y1, rg["y"] + Rmax + 1))
        if ax1 <= ax0 or ay1 <= ay0:
            continue
        X, Y = np.meshgrid(np.arange(ax0, ax1) + 0.5 - rg["x"], np.arange(ay0, ay1) + 0.5 - rg["y"])
        th = np.arctan2(Y, X) % math.tau
        Rb = rg["R"] * np.interp(th, np.append(TH, math.tau), np.append(rg["prof"], rg["prof"][0]))
        q = np.hypot(X, Y) / np.maximum(Rb, 1e-3)
        hc = (rg["d"] - proto.ROOT_DEPTH) / -proto.ROOT_DEPTH * DEPTH_SPAN
        val = np.where(q < 1, hc + rg["R"] * np.sqrt(np.clip(1 - q * q, 0, 1)), -np.inf)
        sh = hh[ay0 - y0:ay1 - y0, ax0 - x0:ax1 - x0]; sf = ff[ay0 - y0:ay1 - y0, ax0 - x0:ax1 - x0]
        win = val > sh
        sh[win] = val[win]; sf[win] = rg["front"]
    return hh, ff


def render(seed, n=10, label=None, front=(150, 900), kw=None, step=12.0):
    rng = random.Random(seed)
    W, H = proto.W, proto.H
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H); ctx = cairo.Context(surf)
    ctx.set_source_rgb(*proto.BG); ctx.paint(); proto.draw_globe(ctx)
    ts = sorted((tendril(rng, front, kw) for _ in range(n)), key=lambda t: t["near"])
    for t in ts:
        rs = t["rings"]
        box = (int(max(0, min(r["x"] - r["R"] * r["prof"].max() for r in rs) - 6)),
               int(max(0, min(r["y"] - r["R"] * r["prof"].max() for r in rs) - 6)),
               int(min(W, max(r["x"] + r["R"] * r["prof"].max() for r in rs) + 6)),
               int(min(H, max(r["y"] + r["R"] * r["prof"].max() for r in rs) + 6)))
        if box[2] - box[0] < 4 or box[3] - box[1] < 4:
            continue
        hh, ff = fields(rs, box)
        plane.draw(surf, hh, ff, box, t["hue"], step)
    if label:
        c = cairo.Context(surf); c.set_source_rgba(1, 1, 1, 0.9); c.select_font_face("Sans", 0, 1)
        c.set_font_size(26); c.move_to(20, 40); c.show_text(label)
    return surf


if __name__ == "__main__":
    for seed in (3, 11):
        render(seed, label=f"your shapes, strung paths, plane  seed {seed}").write_to_png(f"out/final_{seed}.png")
