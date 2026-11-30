# Planet core tendril prototype (Python, 2026-11-28)

Still previews used to settle the tendril look before the Godot work (`plans/planet-core.md`, PC6).
Not part of the game. Uses the game's projection (view 810, D = 300, z = -depth/50, scale = D/(D+z)).

Run from this folder with the two SVGs copied next to it (`img/svg/shapes-calm.svg`, `shapes-varied.svg`):
`pip install numpy pycairo shapely contourpy svgpathtools`, then `python3 final2.py` (writes `out/bw_*.png`).

- `strung.py`: paths strung from the core to the crossing (behind the plane), world space after it.
- `shapes_svg.py`: SVG closed paths → radius-by-angle profiles (64 samples, mean radius 1).
- `final.py`: tendrils (radius profile, knob summit, shape keys), the height field (`fields`).
- `final2.py`: smoothed morphs (shapes aligned to their long axis, small twist, smoothed heading, rings every 4 px) and the black-and-white debug look.
- `plane.py`: the plane switch (`PLANE_W`) and the colour look.
- `proto.py`, `shapes.py`, `topo.py`, `knots.py`, `dots.py`: earlier passes (worm vs grown paths, noise blobs, dot views).
