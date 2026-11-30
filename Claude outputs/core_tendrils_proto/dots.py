"""Paths only: white background, a dot every 20 world px along each root; red behind the plane
(play layer, depth 0), black past it. Dot size follows the projection scale."""
import math, random, cairo, numpy as np
import proto
from shapes import root3

def render(seed, n=9, label=None, path_kw=None):
    rng = random.Random(seed)
    W, H = proto.W, proto.H
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H); ctx = cairo.Context(surf)
    ctx.set_source_rgb(1, 1, 1); ctx.paint()
    ctx.set_source_rgba(0, 0, 0, 0.15); ctx.set_line_width(2)
    ctx.arc(proto.CX, proto.CY, proto.GLOBE_R, 0, math.tau); ctx.stroke()       # the globe, for reference
    ctx.arc(proto.CX, proto.CY, proto.GLOBE_R * proto.ROOT_AREA, 0, math.tau); ctx.set_dash([6, 6]); ctx.stroke(); ctx.set_dash([])
    for _ in range(n):
        t = root3(rng, **(path_kw or {}))
        pts, _, _ = proto.resample(t["pts"], 20)
        for p in pts:
            (x, y), s = proto.project(p, t["anchor"])
            ctx.set_source_rgb(0.85, 0.1, 0.1) if p[2] < 0 else ctx.set_source_rgb(0, 0, 0)
            ctx.arc(x, y, 2.6 * s, 0, math.tau); ctx.fill()
        # the root's start
        (x, y), s = proto.project(pts[0], t["anchor"])
        ctx.set_source_rgb(0.85, 0.1, 0.1); ctx.set_line_width(1.5); ctx.arc(x, y, 6, 0, math.tau); ctx.stroke()
    if label:
        ctx.set_source_rgb(0, 0, 0); ctx.select_font_face("Sans", 0, 1); ctx.set_font_size(26)
        ctx.move_to(20, 40); ctx.show_text(label)
    return surf

if __name__ == "__main__":
    proto.sheet([render(s, label=f"seed {s}") for s in (3, 11, 5, 21)], 2, "out/dots.png")


def placed(rng, path_kw=None):
    """A root moved so its plane crossing lands at a random spot in (or just past) the view, the way
    crossings are scattered round the loop in the game. The deep end is still drawn to the globe."""
    for _ in range(20):
        t = root3(rng, **(path_kw or {}))
        pts = t["pts"]
        cross = next((i for i, p in enumerate(pts) if p[2] >= 0), None)
        if cross is not None:
            break
    if cross is None:
        cross = len(pts) - 1
    target = np.array([rng.uniform(-0.6, 0.6) * proto.W, rng.uniform(-0.6, 0.6) * proto.H, 0])
    off = target - np.array([pts[cross][0], pts[cross][1], 0])
    t["pts"] = [p + off for p in pts]
    return t


def render_placed(seed, n=9, label=None, path_kw=None):
    import shapes
    rng = random.Random(seed)
    orig = shapes.root3
    globals()["root3"] = lambda r, **kw: orig(r, **kw)
    W, H = proto.W, proto.H
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H); ctx = cairo.Context(surf)
    ctx.set_source_rgb(1, 1, 1); ctx.paint()
    ctx.set_source_rgba(0, 0, 0, 0.15); ctx.set_line_width(2)
    ctx.arc(proto.CX, proto.CY, proto.GLOBE_R, 0, math.tau); ctx.stroke()
    for _ in range(n):
        t = placed(rng, path_kw)
        pts, _, _ = proto.resample(t["pts"], 20)
        for p in pts:
            (x, y), s = proto.project(p, t["anchor"])
            ctx.set_source_rgb(0.85, 0.1, 0.1) if p[2] < 0 else ctx.set_source_rgb(0, 0, 0)
            ctx.arc(x, y, 2.6 * s, 0, math.tau); ctx.fill()
        (x, y), s = proto.project(pts[0], t["anchor"])
        ctx.set_source_rgb(0.85, 0.1, 0.1); ctx.set_line_width(1.5); ctx.arc(x, y, 6, 0, math.tau); ctx.stroke()
    if label:
        ctx.set_source_rgb(0, 0, 0); ctx.select_font_face("Sans", 0, 1); ctx.set_font_size(26)
        ctx.move_to(20, 40); ctx.show_text(label)
    return surf
