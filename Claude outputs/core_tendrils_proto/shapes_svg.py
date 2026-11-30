"""Loads the closed paths from the SVGs and turns each into a radius-by-angle profile (64 samples)
about its centroid, normalised to mean radius 1, so any two can be blended."""
import math, numpy as np
from svgpathtools import svg2paths
from shapely.geometry import Polygon, LineString, Point

N = 64

def polys(fn):
    paths, _ = svg2paths(fn)
    out = []
    for p in paths:
        pts = [p.point(t) for t in np.linspace(0, 1, 400)]
        out.append(np.array([[z.real, z.imag] for z in pts]))
    return out

def profile(poly):
    P = Polygon(poly).buffer(0)
    c = P.centroid
    rs = []; star = True
    for k in range(N):
        th = k / N * math.tau
        ray = LineString([(c.x, c.y), (c.x + math.cos(th) * 1e4, c.y + math.sin(th) * 1e4)])
        hit = ray.intersection(P.exterior)
        ds = sorted(Point(c.x, c.y).distance(g) for g in getattr(hit, "geoms", [hit]))
        if len(ds) > 1: star = False
        rs.append(ds[-1] if ds else 0)
    rs = np.array(rs)
    return rs / rs.mean(), star

def load(fn):
    res = [profile(p) for p in polys(fn)]
    return [r for r, _ in res], [s for _, s in res]

if __name__ == "__main__":
    for fn in ("shapes-calm.svg", "shapes-varied.svg"):
        prof, star = load(fn)
        print(fn, len(prof), "star-shaped:", star)
