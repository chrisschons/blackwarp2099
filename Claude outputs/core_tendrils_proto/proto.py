"""Planet-core tendril previews: path styles and blob shapes, with the game's projection.

Camera at world (0, 0), view 810 (D = 300 z), screen 1440 x 810. Depth as in the game: negative
behind the play layer; z = -depth / 50; scale = D / (D + z). The deep end is drawn toward the globe
on screen (the game's `pull`, `pull_power`, `root_area`).
"""
import math, random, sys
import numpy as np
import cairo
from shapely.geometry import Polygon, MultiPoint
from shapely.ops import unary_union

W, H = 1440, 810
CX, CY = W / 2, H / 2
D = 300.0
DEPTH_WORLD = 2.7 / 50.0          # world px per depth unit, for path lengths
ROOT_DEPTH = -6000.0
GLOBE_R = 0.3 * W
PULL, PULL_POWER, ROOT_AREA = 1.0, 1.5, 0.55
HAZE = (0.98, 0.72, 0.38)          # what the deep end fades into (the glow)
BG = (0.10, 0.03, 0.05)
PALETTE = [(0.88, 0.16, 0.49), (0.91, 0.20, 0.23), (0.95, 0.45, 0.12), (0.96, 0.70, 0.18)]


def scale_at(d):
    z = -d / 50.0
    return D / max(D + z, 1.0)


def pull_at(d):
    return PULL * min(max(d / ROOT_DEPTH, 0.0), 1.0) ** PULL_POWER


def project(p, anchor):
    x, y, d = p
    s = scale_at(d)
    sx, sy = CX + x * s, CY + y * s
    w = pull_at(d)
    return (sx + (anchor[0] - sx) * w, sy + (anchor[1] - sy) * w), s


class Noise1:
    """Smooth 1D value noise."""
    def __init__(self, rng, n=64):
        self.v = [rng.uniform(-1, 1) for _ in range(n)]

    def __call__(self, x):
        i = math.floor(x); f = x - i
        a = self.v[i % len(self.v)]; b = self.v[(i + 1) % len(self.v)]
        f = f * f * (3 - 2 * f)
        return a + (b - a) * f


def depth_sched(t, end_depth):
    return ROOT_DEPTH + (end_depth - ROOT_DEPTH) * (1 - (1 - t) ** 1.6)


def end_depth_for(rng):
    k = rng.random()
    if k < 0.5:
        return 1600.0, False                       # runs out past the camera
    if k < 0.65:
        return rng.uniform(-600, -150), True       # knob, stays behind
    return rng.uniform(80, 700), True              # knob, in front


def anchor_for(rng):
    a = rng.uniform(0, math.tau); r = math.sqrt(rng.random()) * GLOBE_R * ROOT_AREA
    return (CX + math.cos(a) * r, CY + math.sin(a) * r)


# --- paths -----------------------------------------------------------------------------------

def catmull(pts, n_per=24):
    pts = [pts[0] * 2 - pts[1]] + list(pts) + [pts[-1] * 2 - pts[-2]]
    out = []
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = pts[i - 1], pts[i], pts[i + 1], pts[i + 2]
        for k in range(n_per):
            t = k / n_per
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                              + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(pts[-2])
    return out


def worm_path(rng):
    """The current generator (core_tendrils.gd _one), for comparison."""
    end_depth, knob = end_depth_for(rng)
    root = np.array([rng.uniform(-900, 900), rng.uniform(-500, 500)])
    a = rng.uniform(0, math.tau); dirv = np.array([math.cos(a), math.sin(a)]); side = np.array([-dirv[1], dirv[0]])
    reach = rng.uniform(400, 1600)
    ba, bb = rng.uniform(-1, 1) * 900, rng.uniform(-1, 1) * 900
    ctrl = []
    for k in range(5):
        t = k / 4
        xy = root + dirv * reach * t + side * (math.sin(t * math.pi) * ba + math.sin(t * math.tau) * bb * 0.5)
        ctrl.append(np.array([xy[0], xy[1], depth_sched(t, end_depth)]))
    pts = catmull(ctrl)
    rf = rng.uniform(55, 130)
    return dict(pts=pts, r0=rf * 0.35, r1=rf, knob=knob, anchor=anchor_for(rng), hue=rng.random(), wobble=0.0)


def root_path(rng, steps=90, kink_p=0.07, wander=0.05, wander_grow=2.2, persist=0.86):
    """Grown from the core outward in short steps: the heading keeps going, the turn rate wanders
    (a random walk, so bends are uneven, never a sine), now and then a kink (an elbow). Turns get
    stronger farther out. Light smoothing rounds the elbows."""
    end_depth, knob = end_depth_for(rng)
    a0 = rng.uniform(0, math.tau)
    start = np.array([math.cos(a0), math.sin(a0)]) * rng.uniform(80, 380)
    heading = a0 + rng.gauss(0, 0.35)
    reach = rng.uniform(900, 1900)
    step = reach / steps
    xy = start.copy(); turn = 0.0
    pts2 = [xy.copy()]
    for i in range(steps):
        t = i / steps
        turn = turn * persist + rng.gauss(0, wander * (1 + wander_grow * t))
        if rng.random() < kink_p * (0.4 + t):
            turn += rng.choice([-1, 1]) * rng.uniform(0.25, 0.6)   # an elbow, spread over a few steps
        heading += turn
        # a gentle outward bias so it keeps reaching away from the core
        out = math.atan2(xy[1], xy[0])
        diff = (out - heading + math.pi) % math.tau - math.pi
        heading += diff * 0.03
        xy = xy + np.array([math.cos(heading), math.sin(heading)]) * step
        pts2.append(xy.copy())
    # Chaikin twice: rounds the elbows, keeps them visible
    for _ in range(2):
        q = [pts2[0]]
        for p, r in zip(pts2[:-1], pts2[1:]):
            q += [p * 0.75 + r * 0.25, p * 0.25 + r * 0.75]
        q.append(pts2[-1]); pts2 = q
    n = len(pts2)
    pts = [np.array([p[0], p[1], depth_sched(i / (n - 1), end_depth)]) for i, p in enumerate(pts2)]
    rf = rng.uniform(55, 130)
    return dict(pts=pts, r0=rf * 0.25, r1=rf, knob=knob, anchor=anchor_for(rng), hue=rng.random(), wobble=0.2)


# --- rings -----------------------------------------------------------------------------------

def resample(pts, spacing):
    """Ring centres every `spacing` world px along the path (depth counted as the game does)."""
    flat = [np.array([p[0], p[1], p[2] * DEPTH_WORLD]) for p in pts]
    seg = [np.linalg.norm(b - a) for a, b in zip(flat[:-1], flat[1:])]
    total = sum(seg)
    out, s_list = [], []
    target, acc, i = 0.0, 0.0, 0
    while target <= total and i < len(seg):
        while i < len(seg) and acc + seg[i] < target:
            acc += seg[i]; i += 1
        if i >= len(seg):
            break
        f = (target - acc) / max(seg[i], 1e-6)
        out.append(pts[i] + (pts[i + 1] - pts[i]) * f); s_list.append(target)
        target += spacing
    return out, s_list, total


def radius_profile(t, s_list, total, rng, knob, r0, r1, wobble):
    """Gets bigger toward the front, with a slow swell and pinch along the way; a knob end swells
    and then closes in nested rings (a hill top)."""
    nz = Noise1(rng)
    rs = []
    n = len(s_list)
    for i, s in enumerate(s_list):
        u = s / max(total, 1)
        r = r0 + (r1 - r0) * u ** 0.8
        r *= 1 + wobble * nz(s / 260.0)
        rs.append(r)
    if knob and n > 4:
        rs[-4] *= 1.15; rs[-3] *= 1.25; rs[-2] *= 1.0; rs[-1] *= 0.6
        # closing rings past the end: the summit
        last = t["ring_pts"][-1]; prev = t["ring_pts"][-2]
        dirv = (last - prev); dirv = dirv / max(np.linalg.norm(dirv[:2]), 1e-6) * 18
        for k, f in enumerate([0.42, 0.25, 0.12]):
            t["ring_pts"].append(last + dirv * (k + 1) * 0.6)
            rs.append(rs[-1] * 0.0 + r1 * f * 1.1)
    return rs


def blob_ring(cx, cy, R, s, var, harm):
    """A closed blob: radius varies with angle by a few harmonics whose amplitudes and phases drift
    slowly along the tendril (`s`), so neighbouring rings look alike, like contour lines."""
    pts = []
    for k in range(48):
        th = k / 48 * math.tau
        m = 1.0
        for (h, amp_n, ph_n, base_amp) in harm:
            m += var * base_amp * (0.6 + 0.4 * amp_n(s / 300.0)) * math.cos(h * th + ph_n(s / 500.0) * 3.0)
        pts.append((cx + math.cos(th) * R * max(m, 0.25), cy + math.sin(th) * R * max(m, 0.25)))
    return pts


def build(t, rng, spacing, shape_var):
    centres, s_list, total = resample(t["pts"], spacing)
    t["ring_pts"] = centres
    rs = radius_profile(t, s_list, total, rng, t["knob"], t["r0"], t["r1"], t["wobble"])
    harm = [(h, Noise1(rng), Noise1(rng), a) for h, a in [(1, 0.10), (2, 0.16), (3, 0.11), (4, 0.07), (5, 0.04)]]
    rings = []
    for i, (c, r) in enumerate(zip(t["ring_pts"], rs)):
        (sx, sy), s = project(c, t["anchor"])
        d = c[2]
        near = 1.0 - min(max(d / ROOT_DEPTH, 0.0), 1.0)         # 0 at the root, 1 at the play layer
        var = shape_var[0] + (shape_var[1] - shape_var[0]) * near ** 1.5
        si = s_list[min(i, len(s_list) - 1)] + max(0, i - len(s_list) + 1) * 20
        poly = blob_ring(sx, sy, r * s, si, var, harm) if (shape_var[1] > 0) else \
            [(sx + math.cos(k / 48 * math.tau) * r * s, sy + math.sin(k / 48 * math.tau) * r * s) for k in range(48)]
        rings.append(dict(poly=poly, depth=d, fade=min(max(d / ROOT_DEPTH, 0.0), 1.0)))
    t["rings"] = rings
    t["mean_depth"] = max(r["depth"] for r in rings)   # sort by the nearest part
    return t


# --- drawing ---------------------------------------------------------------------------------

def mix(a, b, f):
    return tuple(x + (y - x) * f for x, y in zip(a, b))


def pal(h):
    h = h % 1.0 * len(PALETTE); i = int(h); f = h - i
    return mix(PALETTE[i % len(PALETTE)], PALETTE[(i + 1) % len(PALETTE)], f)


def draw_globe(ctx):
    g = cairo.RadialGradient(CX, CY, 0, CX, CY, GLOBE_R * 1.8)
    g.add_color_stop_rgba(0, 1.0, 0.92, 0.65, 1)
    g.add_color_stop_rgba(0.5, 1.0, 0.62, 0.25, 1)
    g.add_color_stop_rgba(0.56, 0.85, 0.25, 0.12, 0.65)
    g.add_color_stop_rgba(1, *BG, 0)
    ctx.set_source(g); ctx.arc(CX, CY, GLOBE_R * 1.8, 0, math.tau); ctx.fill()


def path_of(ctx, coords):
    coords = list(coords)
    ctx.move_to(*coords[0])
    for p in coords[1:]:
        ctx.line_to(*p)
    ctx.close_path()


def draw_tendril(ctx, t, body_alpha=0.42, outline=4.0, ring_w=1.6, show_centre=False):
    rings = t["rings"]
    hulls = []
    for a, b in zip(rings[:-1], rings[1:]):
        hulls.append((MultiPoint(a["poly"] + b["poly"]).convex_hull, max(a["fade"], b["fade"])))
    body = unary_union([h for h, _ in hulls] + [Polygon(r["poly"]) for r in rings]).buffer(0)
    base = pal(t["hue"])
    # body: one alpha over the whole tube, colour fading to the glow at the deep end
    ctx.push_group()
    for h, f in hulls:
        if h.geom_type != "Polygon":
            continue
        ctx.set_source_rgb(*mix(base, HAZE, f * 0.85)); path_of(ctx, h.exterior.coords); ctx.fill()
    ctx.pop_group_to_source(); ctx.paint_with_alpha(body_alpha)
    # rings: contour lines, fading with depth
    for r in rings:
        f = r["fade"]
        ctx.set_source_rgba(0, 0, 0, (1 - f) ** 1.3 * 0.95)
        ctx.set_line_width(ring_w * (1 - 0.6 * f))
        path_of(ctx, r["poly"]); ctx.stroke()
    # outline: per segment, so it fades toward the deep end
    geoms = [body] if body.geom_type == "Polygon" else list(body.geoms)
    for h, f in hulls:
        ctx.save()
        hb = h.buffer(outline)
        if hb.geom_type != "Polygon":
            ctx.restore(); continue
        path_of(ctx, hb.exterior.coords); ctx.clip()
        ctx.set_source_rgba(0, 0, 0, (1 - f) ** 1.2)
        ctx.set_line_width(outline * (1 - 0.5 * f))
        for g in geoms:
            path_of(ctx, g.exterior.coords); ctx.stroke()
        ctx.restore()
    if show_centre:
        ctx.set_source_rgba(0.2, 1, 0.9, 0.9); ctx.set_line_width(1.5)
        cs = [project(p, t["anchor"])[0] for p in t["pts"]]
        ctx.move_to(*cs[0])
        for c in cs[1:]:
            ctx.line_to(*c)
        ctx.stroke()


def render(path_fn, seed, n=9, spacing=45, shape_var=(0, 0), show_centre=False, label=None, **draw_kw):
    rng = random.Random(seed)
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H)
    ctx = cairo.Context(surf)
    ctx.set_source_rgb(*BG); ctx.paint()
    draw_globe(ctx)
    ts = [build(path_fn(rng), rng, spacing, shape_var) for _ in range(n)]
    ts.sort(key=lambda t: t["mean_depth"])
    for t in ts:
        draw_tendril(ctx, t, show_centre=show_centre, **draw_kw)
    if label:
        ctx.set_source_rgba(1, 1, 1, 0.9); ctx.select_font_face("Sans", 0, 1); ctx.set_font_size(26)
        ctx.move_to(20, 40); ctx.show_text(label)
    return surf


def sheet(surfs, cols, out, scale=0.5):
    rows = math.ceil(len(surfs) / cols)
    sw, sh = int(W * scale), int(H * scale)
    big = cairo.ImageSurface(cairo.FORMAT_RGB24, sw * cols + 6 * (cols - 1), sh * rows + 6 * (rows - 1))
    c = cairo.Context(big); c.set_source_rgb(1, 1, 1); c.paint()
    for i, s in enumerate(surfs):
        c.save(); c.translate((i % cols) * (sw + 6), (i // cols) * (sh + 6)); c.scale(scale, scale)
        c.set_source_surface(s, 0, 0); c.paint(); c.restore()
    big.write_to_png(out)


if __name__ == "__main__":
    which = sys.argv[1] if len(sys.argv) > 1 else "paths"
    if which == "paths":
        surfs = []
        for seed in (3, 11):
            surfs.append(render(worm_path, seed, show_centre=True, label=f"current (worm)  seed {seed}"))
            surfs.append(render(root_path, seed, show_centre=True, label=f"grown root  seed {seed}"))
        sheet(surfs, 2, "out/paths.png")
