"""Tendrils as a topographic map: each tendril is a height field (height = how near the camera),
drawn as contour lines. Paths from shapes.root3, projection from proto."""
import math, random, sys
import numpy as np
import cairo
import contourpy
import proto
from shapes import root3

W, H = proto.W, proto.H
PHASE_LEN = 500.0
BLOB = 1.0


def ring_list(t, rng, spacing, var_rng):
    """Ring centres (screen), screen radius, height of the centre, blob harmonics per ring."""
    centres, s_list, total = proto.resample(t["pts"], spacing)
    t["ring_pts"] = centres
    rs = proto.radius_profile(t, s_list, total, rng, t["knob"], t["r0"], t["r1"], t["wobble"])
    harm = [(h, proto.Noise1(rng), proto.Noise1(rng), a) for h, a in
            [(1, 0.10), (2, 0.22), (3, 0.16), (4, 0.10), (5, 0.06), (7, 0.03)]]
    out = []
    for i, (c, r) in enumerate(zip(t["ring_pts"], rs)):
        (sx, sy), s = proto.project(c, t["anchor"])
        d = c[2]
        near = 1.0 - min(max(d / proto.ROOT_DEPTH, 0.0), 1.0)
        var = var_rng[0] + (var_rng[1] - var_rng[0]) * near ** 1.5
        si = s_list[min(i, len(s_list) - 1)] + max(0, i - len(s_list) + 1) * 20
        out.append(dict(x=sx, y=sy, R=r * s, d=d, var=var, s=si, near=near))
    harm = [(h, a, p, amp * BLOB) for (h, a, p, amp) in harm]
    return out, harm


def height_field(rings, harm, depth_span, bulge, box):
    """max over rings of: centre height + bulge × the dome over the blob cross-section."""
    x0, y0, x1, y1 = box
    hh = np.full((y1 - y0, x1 - x0), -np.inf, dtype=np.float32)
    for rg in rings:
        Rmax = rg["R"] * (1 + rg["var"] * sum(a for (_, _, _, a) in harm)) + 2
        ax0, ax1 = int(max(x0, rg["x"] - Rmax)), int(min(x1, rg["x"] + Rmax + 1))
        ay0, ay1 = int(max(y0, rg["y"] - Rmax)), int(min(y1, rg["y"] + Rmax + 1))
        if ax1 <= ax0 or ay1 <= ay0:
            continue
        X, Y = np.meshgrid(np.arange(ax0, ax1) + 0.5 - rg["x"], np.arange(ay0, ay1) + 0.5 - rg["y"])
        th = np.arctan2(Y, X); dist = np.hypot(X, Y)
        m = np.ones_like(th)
        for (h, amp_n, ph_n, a) in harm:
            m += rg["var"] * a * (0.6 + 0.4 * amp_n(rg["s"] / (PHASE_LEN * 0.6))) * np.cos(h * th + ph_n(rg["s"] / PHASE_LEN) * 3.0)
        Rb = rg["R"] * np.maximum(m, 0.25)
        q = dist / Rb
        inside = q < 1
        hc = (rg["d"] - proto.ROOT_DEPTH) / -proto.ROOT_DEPTH * depth_span
        val = np.where(inside, hc + bulge * rg["R"] * np.sqrt(np.clip(1 - q * q, 0, 1)), -np.inf)
        sub = hh[ay0 - y0:ay1 - y0, ax0 - x0:ax1 - x0]
        np.maximum(sub, val, out=sub)
    return hh


def draw(surf, rings, hh, box, hue, step, body_alpha, outline, line_w, depth_span):
    x0, y0, x1, y1 = box
    mask = np.isfinite(hh)
    if not mask.any():
        return
    hmin = 0.0
    hn = np.where(mask, hh, hmin - 50)
    fade_of = lambda h: float(np.clip(1 - h / (depth_span * 0.85), 0, 1))  # 1 deep, 0 near
    # body: one alpha, colour fading to the glow where it's deep
    surf.flush()
    arr = np.ndarray(shape=(H, W, 4), dtype=np.uint8, buffer=surf.get_data())
    sub = arr[y0:y1, x0:x1, :3].astype(np.float32) / 255.0
    f = np.clip(1 - hh / (depth_span * 0.85), 0, 1)[..., None]
    base = np.array(proto.pal(hue))[::-1]                     # BGR
    haze = np.array(proto.HAZE)[::-1]
    col = base + (haze - base) * f * 0.85
    a = body_alpha * mask[..., None]
    sub = sub * (1 - a) + col * a
    arr[y0:y1, x0:x1, :3] = (np.clip(sub, 0, 1) * 255).astype(np.uint8)
    surf.mark_dirty()
    ctx = cairo.Context(surf)
    ctx.translate(x0, y0)
    gen = contourpy.contour_generator(z=np.where(mask, hh, -1e4).astype(np.float64), name="serial")
    # contour lines
    finite = hh[mask]
    lv = np.arange(math.ceil(finite.min() / step) * step, finite.max(), step)
    for L in lv:
        fd = fade_of(L)
        ctx.set_source_rgba(0, 0, 0, (1 - fd) ** 1.3 * 0.95)
        ctx.set_line_width(line_w * (1 - 0.6 * fd))
        for seg in gen.lines(L):
            if len(seg) < 3:
                continue
            ctx.move_to(*seg[0])
            for p in seg[1:]:
                ctx.line_to(*p)
            ctx.stroke()
    # outline: the edge of the mask, its strength from the height just inside
    mg = contourpy.contour_generator(z=mask.astype(np.float64), name="serial")
    for seg in mg.lines(0.5):
        if len(seg) < 3:
            continue
        for p, q in zip(seg[:-1], seg[1:]):
            ix = int(min(max((p[0] + q[0]) / 2, 0), hh.shape[1] - 1)); iy = int(min(max((p[1] + q[1]) / 2, 0), hh.shape[0] - 1))
            # nearest finite height
            win = hh[max(iy - 3, 0):iy + 4, max(ix - 3, 0):ix + 4]
            hv = win[np.isfinite(win)].max() if np.isfinite(win).any() else 0
            fd = fade_of(hv)
            ctx.set_source_rgba(0, 0, 0, (1 - fd) ** 1.2)
            ctx.set_line_width(outline * (1 - 0.5 * fd))
            ctx.move_to(*p); ctx.line_to(*q); ctx.stroke()


def render(seed, n=9, var=(0.1, 0.9), depth_span=500.0, bulge=1.0, step=12.0, body_alpha=0.42,
           outline=4.0, line_w=1.5, label=None, path_kw=None):
    rng = random.Random(seed)
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H)
    ctx = cairo.Context(surf)
    ctx.set_source_rgb(*proto.BG); ctx.paint()
    proto.draw_globe(ctx)
    ts = []
    for _ in range(n):
        t = root3(rng, **(path_kw or {}))
        rings, harm = ring_list(t, rng, 10, var)
        ts.append((max(r["d"] for r in rings), t, rings, harm))
    ts.sort(key=lambda e: e[0])
    for _, t, rings, harm in ts:
        k = 1 + max(r["var"] for r in rings) * sum(a for (_, _, _, a) in harm)
        box = (int(max(0, min(r["x"] - r["R"] * k for r in rings) - 4)), int(max(0, min(r["y"] - r["R"] * k for r in rings) - 4)),
               int(min(W, max(r["x"] + r["R"] * k for r in rings) + 4)), int(min(H, max(r["y"] + r["R"] * k for r in rings) + 4)))
        if box[2] - box[0] < 4 or box[3] - box[1] < 4:
            continue
        hh = height_field(rings, harm, depth_span, bulge, box)
        draw(surf, rings, hh, box, t["hue"], step, body_alpha, outline, line_w, depth_span)
    if label:
        ctx = cairo.Context(surf)
        ctx.set_source_rgba(1, 1, 1, 0.9); ctx.select_font_face("Sans", 0, 1); ctx.set_font_size(26)
        ctx.move_to(20, 40); ctx.show_text(label)
    return surf


if __name__ == "__main__":
    surfs = []
    for seed in (3, 11):
        surfs.append(render(seed, var=(0.05, 0.4), label=f"topo, mild blobs  seed {seed}"))
        surfs.append(render(seed, var=(0.1, 0.9), label=f"topo, strong blobs  seed {seed}"))
    proto.sheet(surfs, 2, "out/topo.png")
