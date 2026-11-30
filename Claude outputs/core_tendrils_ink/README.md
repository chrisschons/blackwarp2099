# Planet core tendrils: the ink-string prototype (Python, 2026-11-28)

The look settled for `plans/planet-core.md` PC6–PC9. One self-contained script, `step18.py`
(`pip install pycairo`, then `python3 step18.py`; writes the sheets next to it). Not part of the game.

Previews: `step18_sheet_whitelines.png` (four seeds, black shapes with white outlines),
`step18_sheet.png` (the same as silhouettes), `step18_whitelines.png` (seed 7, full size).
Purple = where the warp tear goes. The 1440 × 810 frame stands in for the game's view.

- `sprawl()`: the path (calm drift, sporadic bursts, soft walls, smoothing).
- `place()`: positions along it (tight spacing in the first third).
- `render()`: size, size wobble, deformation from 75%, the halfway veil (the plane), the last shape.

**Step 19** (`step19.py`, 2026-11-29; same setup plus numpy): the opposite size curve (thick at the
start, scaling down to the end), end deformation cut to 35%, a more sporadic path (more frequent,
shorter bursts plus quick jolts, less smoothing), and a pink metablob at the player layer (the
halfway plane: over the faded shapes, under the full-strength ones). Previews: `step19_*.png`.
