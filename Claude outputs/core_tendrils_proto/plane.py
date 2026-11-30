"""The plane: behind the play layer, tendrils are see-through and calm (you see every layer's lines
through the ones in front); past it they turn bolder, more solid and much more varied."""
import math, numpy as np, cairo, contourpy
import knots, topo, proto

PLANE_W = (-500.0, 150.0)   # depth over which the switch happens

def sstep(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0); return t * t * (3 - 2 * t)

orig_rl = topo.ring_list
def ring_list(t, rng, spacing, var_rng):
    rings, harm = orig_rl(t, rng, spacing, var_rng)
    for r in rings:
        k = sstep(*PLANE_W, r["d"])
        r["var"] = var_rng[0] + (var_rng[1] - var_rng[0]) * k
        r["front"] = k
    return rings, harm
topo.ring_list = ring_list

def front_field(rings, harm, box):
    """How far past the plane each pixel's ring is (0 behind, 1 in front): from the ring that wins."""
    x0, y0, x1, y1 = box
    hh = np.full((y1 - y0, x1 - x0), -np.inf, np.float32); ff = np.zeros_like(hh)
    for rg in rings:
        Rmax = rg["R"] * (1 + rg["var"] * sum(a for (_, _, _, a) in harm)) + 2
        ax0, ax1 = int(max(x0, rg["x"] - Rmax)), int(min(x1, rg["x"] + Rmax + 1))
        ay0, ay1 = int(max(y0, rg["y"] - Rmax)), int(min(y1, rg["y"] + Rmax + 1))
        if ax1 <= ax0 or ay1 <= ay0: continue
        X, Y = np.meshgrid(np.arange(ax0, ax1) + 0.5 - rg["x"], np.arange(ay0, ay1) + 0.5 - rg["y"])
        th = np.arctan2(Y, X); dist = np.hypot(X, Y); m = np.ones_like(th)
        for (h, an, pn, a) in harm:
            m += rg["var"] * a * (0.6 + 0.4 * an(rg["s"] / (topo.PHASE_LEN * 0.6))) * np.cos(h * th + pn(rg["s"] / topo.PHASE_LEN) * 3.0)
        q = dist / (rg["R"] * np.maximum(m, 0.25))
        hc = (rg["d"] - proto.ROOT_DEPTH) / -proto.ROOT_DEPTH * DEPTH_SPAN
        val = np.where(q < 1, hc + rg["R"] * np.sqrt(np.clip(1 - q * q, 0, 1)), -np.inf)
        sh = hh[ay0 - y0:ay1 - y0, ax0 - x0:ax1 - x0]; sf = ff[ay0 - y0:ay1 - y0, ax0 - x0:ax1 - x0]
        win = val > sh
        sh[win] = val[win]; sf[win] = rg["front"]
    return hh, ff

DEPTH_SPAN = 500.0

def draw(surf, hh, ff, box, hue, step=12.0):
    x0, y0, x1, y1 = box
    mask = np.isfinite(hh)
    if not mask.any(): return
    W, H = proto.W, proto.H
    fade = np.clip(1 - hh / (DEPTH_SPAN * 0.85), 0, 1)
    surf.flush()
    arr = np.ndarray(shape=(H, W, 4), dtype=np.uint8, buffer=surf.get_data())
    sub = arr[y0:y1, x0:x1, :3].astype(np.float32) / 255.0
    base = np.array(proto.pal(hue))[::-1]; haze = np.array(proto.HAZE)[::-1]
    deep = base * 0.55                                                   # richer, darker in front
    f3 = fade[..., None]; k3 = ff[..., None]
    col = (base + (haze - base) * f3 * 0.85) * (1 - k3) + deep * k3
    alpha = (0.10 + (0.62 - 0.10) * ff) * mask                          # see-through behind, solid-ish in front
    a3 = alpha[..., None]
    arr[y0:y1, x0:x1, :3] = (np.clip(sub * (1 - a3) + col * a3, 0, 1) * 255).astype(np.uint8)
    surf.mark_dirty()
    ctx = cairo.Context(surf); ctx.translate(x0, y0)
    z = np.where(mask, hh, -1e4).astype(np.float64)
    gen = contourpy.contour_generator(z=z, name="serial")
    fin = hh[mask]
    for L in np.arange(math.ceil(fin.min() / step) * step, fin.max(), step):
        for seg in gen.lines(L):
            if len(seg) < 3: continue
            for p, q in zip(seg[:-1], seg[1:]):
                ix = int(min(max(p[0], 0), hh.shape[1] - 1)); iy = int(min(max(p[1], 0), hh.shape[0] - 1))
                fd = fade[iy, ix] if mask[iy, ix] else 1.0; kf = ff[iy, ix]
                ctx.set_source_rgba(0, 0, 0, max((1 - fd) ** 1.3 * 0.8, kf * 0.95))
                ctx.set_line_width(1.1 + 1.3 * kf)
                ctx.move_to(*p); ctx.line_to(*q); ctx.stroke()
    mg = contourpy.contour_generator(z=mask.astype(np.float64), name="serial")
    for seg in mg.lines(0.5):
        for p, q in zip(seg[:-1], seg[1:]):
            ix = int(min(max((p[0] + q[0]) / 2, 0), hh.shape[1] - 1)); iy = int(min(max((p[1] + q[1]) / 2, 0), hh.shape[0] - 1))
            w = ff[max(iy - 3, 0):iy + 4, max(ix - 3, 0):ix + 4]; kf = w.max()
            fw = fade[max(iy - 3, 0):iy + 4, max(ix - 3, 0):ix + 4]; fd = fw[np.isfinite(fw)].min() if fw.size else 1
            ctx.set_source_rgba(0, 0, 0, max((1 - fd) ** 1.2 * 0.8, kf))
            ctx.set_line_width(2.5 + 3.5 * kf)
            ctx.move_to(*p); ctx.line_to(*q); ctx.stroke()

def render(seed, n=9, var=(0.12, 1.0), label=None, path_kw=None):
    import random
    from shapes import root3
    rng = random.Random(seed)
    W, H = proto.W, proto.H
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H); ctx = cairo.Context(surf)
    ctx.set_source_rgb(*proto.BG); ctx.paint(); proto.draw_globe(ctx)
    ts = []
    for _ in range(n):
        t = root3(rng, **(path_kw or {}))
        rings, harm = topo.ring_list(t, rng, 10, var)
        ts.append((max(r["d"] for r in rings), rings, harm, t["hue"]))
    ts.sort(key=lambda e: e[0])
    for _, rings, harm, hue in ts:
        k = 1 + max(r["var"] for r in rings) * sum(a for (_, _, _, a) in harm)
        box = (int(max(0, min(r["x"] - r["R"] * k for r in rings) - 6)), int(max(0, min(r["y"] - r["R"] * k for r in rings) - 6)),
               int(min(W, max(r["x"] + r["R"] * k for r in rings) + 6)), int(min(H, max(r["y"] + r["R"] * k for r in rings) + 6)))
        if box[2] - box[0] < 4 or box[3] - box[1] < 4: continue
        hh, ff = front_field(rings, harm, box)
        draw(surf, hh, ff, box, hue)
    if label:
        c = cairo.Context(surf); c.set_source_rgba(1, 1, 1, 0.9); c.select_font_face("Sans", 0, 1); c.set_font_size(26)
        c.move_to(20, 40); c.show_text(label)
    return surf

if __name__ == "__main__":
    topo.BLOB = 2.0; topo.PHASE_LEN = 800.0
    render(3, label="plane: calm + see-through behind, bold + varied in front").write_to_png("out/plane_a.png")
    render(5, n=7, label="plane, shorter reach (more ends on screen)", path_kw=dict(reach=(600, 1000))).write_to_png("out/plane_b.png")
