"""final.py with smoother morphs and a black-and-white debug look.
Smoothing: every shape is turned so its long axis points along 0 before use (so any two shapes
blend in the same orientation), the twist per key is small (±0.35 rad) and interpolated as an angle,
the heading is low-passed, each profile gets a slight circular blur, rings every 4 px.
Look: white page; behind the plane gray lines and no fill (see-through); past it black lines on a
white fill that hides what's behind."""
import math, random
import numpy as np, cairo, contourpy
import proto, plane, strung, final
import shapes_svg as S

TH = final.TH
TWIST = 0.35
final.SPACING = 4.0


def align(prof):
    """Turn a radius profile so its long axis is at angle 0 (second moment of the outline)."""
    x, y = prof * np.cos(TH), prof * np.sin(TH)
    a = 0.5 * math.atan2(2 * np.sum(x * y), np.sum(x * x - y * y))
    return final.rotated(prof, -a)


def blur(prof, k=2):
    w = np.exp(-np.arange(-k * 2, k * 2 + 1) ** 2 / (2 * k * k)); w /= w.sum()
    return np.convolve(np.concatenate([prof[-len(w):], prof, prof[:len(w)]]), w, "same")[len(w):-len(w)]


CALM = [blur(align(p)) for p in final.CALM]
VARIED = [blur(align(p), 1) for p in final.VARIED]


def keyseq(rng, pool, n):
    out = []
    for _ in range(n):
        p = pool[rng.randrange(len(pool))]
        if rng.random() < 0.5:
            p = np.roll(p[::-1], 1)              # mirror across the long axis
        if rng.random() < 0.5:
            p = final.rotated(p, math.pi)        # or flipped end for end
        out.append((p, rng.uniform(-TWIST, TWIST)))
    return out


def smooth_heading(xs, ys, win=12, sigma=10):
    n = len(xs)
    h = np.array([math.atan2(ys[min(i + win, n - 1)] - ys[max(i - win, 0)], xs[min(i + win, n - 1)] - xs[max(i - win, 0)]) for i in range(n)])
    h = np.unwrap(h)
    k = np.exp(-np.arange(-3 * sigma, 3 * sigma + 1) ** 2 / (2 * sigma * sigma)); k /= k.sum()
    pad = np.concatenate([np.full(3 * sigma, h[0]), h, np.full(3 * sigma, h[-1])])
    return np.convolve(pad, k, "same")[3 * sigma:-3 * sigma]


def reshape(t, rng):
    """Replace a final.tendril's ring profiles with the smoothed version."""
    rs = t["rings"]
    xs = np.array([r["x"] for r in rs]); ys = np.array([r["y"] for r in rs])
    head = smooth_heading(xs, ys)
    ss = np.concatenate([[0], np.cumsum(np.hypot(np.diff(xs), np.diff(ys)))])
    nk = int(ss[-1] / final.KEY_LEN) + 3
    calm = keyseq(rng, CALM, nk); wild = keyseq(rng, VARIED, nk)
    for i, r in enumerate(rs):
        kf = ss[i] / final.KEY_LEN; k0 = int(kf); f = kf - k0; f = f * f * (3 - 2 * f)
        def at(seq):
            shape = seq[k0][0] * (1 - f) + seq[k0 + 1][0] * f           # blend in the aligned frame
            twist = seq[k0][1] * (1 - f) + seq[k0 + 1][1] * f
            return final.rotated(shape, head[i] + twist)
        r["prof"] = at(calm) * (1 - r["front"]) + at(wild) * r["front"]
    return t


def draw_bw(surf, hh, ff, box, step=12.0):
    x0, y0, x1, y1 = box
    mask = np.isfinite(hh)
    if not mask.any():
        return
    W, H = proto.W, proto.H
    surf.flush()
    arr = np.ndarray(shape=(H, W, 4), dtype=np.uint8, buffer=surf.get_data())
    sub = arr[y0:y1, x0:x1, :3].astype(np.float32) / 255.0
    a = (ff * 0.92 * mask)[..., None]                                   # white fill only past the plane
    arr[y0:y1, x0:x1, :3] = (np.clip(sub * (1 - a) + 1.0 * a, 0, 1) * 255).astype(np.uint8)
    surf.mark_dirty()
    ctx = cairo.Context(surf); ctx.translate(x0, y0)
    ctx.set_line_cap(cairo.LINE_CAP_ROUND)
    gen = contourpy.contour_generator(z=np.where(mask, hh, -1e4).astype(np.float64), name="serial")
    fin = hh[mask]
    def style(kf):
        g = 0.62 * (1 - kf)
        ctx.set_source_rgb(g, g, g)
    for L in np.arange(math.ceil(fin.min() / step) * step, fin.max(), step):
        for seg in gen.lines(L):
            if len(seg) < 3:
                continue
            for p, q in zip(seg[:-1], seg[1:]):
                ix = int(min(max(p[0], 0), hh.shape[1] - 1)); iy = int(min(max(p[1], 0), hh.shape[0] - 1))
                kf = ff[iy, ix]
                style(kf); ctx.set_line_width(0.9 + 1.0 * kf)
                ctx.move_to(*p); ctx.line_to(*q); ctx.stroke()
    mg = contourpy.contour_generator(z=mask.astype(np.float64), name="serial")
    for seg in mg.lines(0.5):
        for p, q in zip(seg[:-1], seg[1:]):
            ix = int(min(max((p[0] + q[0]) / 2, 0), hh.shape[1] - 1)); iy = int(min(max((p[1] + q[1]) / 2, 0), hh.shape[0] - 1))
            kf = ff[max(iy - 3, 0):iy + 4, max(ix - 3, 0):ix + 4].max()
            style(kf); ctx.set_line_width(1.6 + 2.6 * kf)
            ctx.move_to(*p); ctx.line_to(*q); ctx.stroke()


def render(seed, n=10, label=None, rscale=0.6):
    final.RSCALE = rscale
    rng = random.Random(seed)
    W, H = proto.W, proto.H
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H); ctx = cairo.Context(surf)
    ctx.set_source_rgb(1, 1, 1); ctx.paint()
    ctx.set_source_rgb(0.85, 0.85, 0.85); ctx.set_line_width(1.5)
    ctx.arc(proto.CX, proto.CY, proto.GLOBE_R, 0, math.tau); ctx.stroke()
    ts = sorted((reshape(final.tendril(rng), rng) for _ in range(n)), key=lambda t: t["near"])
    for t in ts:
        rs = t["rings"]
        box = (int(max(0, min(r["x"] - r["R"] * r["prof"].max() for r in rs) - 6)),
               int(max(0, min(r["y"] - r["R"] * r["prof"].max() for r in rs) - 6)),
               int(min(W, max(r["x"] + r["R"] * r["prof"].max() for r in rs) + 6)),
               int(min(H, max(r["y"] + r["R"] * r["prof"].max() for r in rs) + 6)))
        if box[2] - box[0] < 4 or box[3] - box[1] < 4:
            continue
        hh, ff = final.fields(rs, box)
        draw_bw(surf, hh, ff, box)
    if label:
        c = cairo.Context(surf); c.set_source_rgb(0, 0, 0); c.select_font_face("Sans", 0, 1)
        c.set_font_size(24); c.move_to(20, 38); c.show_text(label)
    return surf


if __name__ == "__main__":
    for seed in (3, 11):
        render(seed, label=f"smoothed morphs, b/w  seed {seed}").write_to_png(f"out/bw_{seed}.png")
