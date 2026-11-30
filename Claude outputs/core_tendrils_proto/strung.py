"""Behind the plane, a root is strung from the core to its crossing: grown in its own frame (heading
+x, kinks and uneven turns), then rotated and scaled so it starts on the globe and ends exactly at
the crossing. No pull, so it never swings into loops. Past the plane it carries on in world space
along its last heading (a short knob, or out past the camera)."""
import math, random, cairo, numpy as np
import proto

def grow_local(rng, steps=70, wander=0.03, wander_grow=1.2, persist=0.75, kink_p=0.10,
               kink=(0.12, 0.35), straighten=0.06):
    """A kinked path heading roughly +x, in local units. `straighten` pulls the heading back to +x
    (stops it wandering off; stronger = straighter)."""
    xy = np.zeros(2); h = rng.gauss(0, 0.3); turn = 0.0; pts = [xy.copy()]
    for i in range(steps):
        t = i / steps
        turn = turn * persist + rng.gauss(0, wander * (1 + wander_grow * t))
        if rng.random() < kink_p * (0.5 + t):
            turn += rng.choice([-1, 1]) * rng.uniform(*kink)
        h += turn
        h -= ((h + math.pi) % math.tau - math.pi) * straighten
        xy = xy + np.array([math.cos(h), math.sin(h)]); pts.append(xy.copy())
    for _ in range(2):
        q = [pts[0]]
        for p, r in zip(pts[:-1], pts[1:]):
            q += [p * 0.75 + r * 0.25, p * 0.25 + r * 0.75]
        q.append(pts[-1]); pts = q
    return np.array(pts)

def strung(rng, A, C, front_len, front_depth, **kw):
    """Screen points and depths: behind (A on the globe → C, depth ROOT → 0) and front (from C on)."""
    loc = grow_local(rng, **kw)
    E = loc[-1]
    # similarity mapping 0 → A, E → C
    a_e = math.atan2(E[1], E[0]); a_c = math.atan2(C[1] - A[1], C[0] - A[0])
    sc = math.hypot(C[0] - A[0], C[1] - A[1]) / max(np.linalg.norm(E), 1e-6)
    rot = a_c - a_e; cr, sr = math.cos(rot), math.sin(rot)
    beh = np.array([[A[0] + sc * (cr * p[0] - sr * p[1]), A[1] + sc * (sr * p[0] + cr * p[1])] for p in loc])
    n = len(beh)
    d_beh = [proto.ROOT_DEPTH * (1 - i / (n - 1)) ** 1.6 for i in range(n)]   # deep fast, eases into the plane
    # front: world space from the crossing, last heading, a little more wander
    hd = beh[-1] - beh[-3]; h = math.atan2(hd[1], hd[0])
    fr, d_fr = [], []
    m = max(2, int(front_len / 12)); p = np.array(C, float); turn = 0.0
    for i in range(1, m + 1):
        turn = turn * 0.8 + rng.gauss(0, 0.05); h += turn
        p = p + np.array([math.cos(h), math.sin(h)]) * 12
        fr.append(p.copy()); d_fr.append(front_depth * i / m)
    return beh, d_beh, fr, d_fr

def render(seed, n=10, label=None, kw=None, front=(150, 900)):
    rng = random.Random(seed)
    W, H = proto.W, proto.H
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H); ctx = cairo.Context(surf)
    ctx.set_source_rgb(1, 1, 1); ctx.paint()
    ctx.set_source_rgba(0, 0, 0, 0.15); ctx.set_line_width(2)
    ctx.arc(proto.CX, proto.CY, proto.GLOBE_R, 0, math.tau); ctx.stroke()
    for _ in range(n):
        A = proto.anchor_for(rng)
        C = (proto.CX + rng.uniform(-0.6, 0.6) * W, proto.CY + rng.uniform(-0.6, 0.6) * H)
        knob = rng.random() < 0.5
        flen = rng.uniform(*front) if not knob else rng.uniform(60, 220)
        beh, d_beh, fr, d_fr = strung(rng, A, C, flen, 1600 if not knob else rng.uniform(80, 700), **(kw or {}))
        # dots every ~20 screen px behind, the front scaled by its projection
        acc = 0.0; last = beh[0]
        for p, d in zip(beh, d_beh):
            acc += np.linalg.norm(p - last); last = p
            if acc >= 20 or p is beh[0]:
                acc = 0.0
                ctx.set_source_rgb(0.85, 0.1, 0.1); ctx.arc(p[0], p[1], 2.6 * proto.scale_at(d), 0, math.tau); ctx.fill()
        for i, (p, d) in enumerate(zip(fr, d_fr)):
            if i % 2: continue
            s = proto.scale_at(d)
            x, y = proto.CX + (p[0] - proto.CX) * s, proto.CY + (p[1] - proto.CY) * s
            ctx.set_source_rgb(0, 0, 0); ctx.arc(x, y, 2.6 * s, 0, math.tau); ctx.fill()
        ctx.set_source_rgb(0.85, 0.1, 0.1); ctx.set_line_width(1.5); ctx.arc(A[0], A[1], 6, 0, math.tau); ctx.stroke()
        ctx.set_source_rgb(0, 0, 0); ctx.arc(C[0], C[1], 5, 0, math.tau); ctx.stroke()
    if label:
        ctx.set_source_rgb(0, 0, 0); ctx.select_font_face("Sans", 0, 1); ctx.set_font_size(26)
        ctx.move_to(20, 40); ctx.show_text(label)
    return surf

if __name__ == "__main__":
    surfs = [render(s, label=f"strung core -> crossing, seed {s}") for s in (3, 11)]
    surfs += [render(s, label=f"kinkier (straighten .03, kink .15), seed {s}",
                     kw=dict(straighten=0.03, kink_p=0.15, kink=(0.2, 0.45))) for s in (3, 11)]
    proto.sheet(surfs, 2, "out/dots_strung.png")
