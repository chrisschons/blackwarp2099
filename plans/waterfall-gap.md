# Fix: the waterfall gap under a body (one smooth cut, no stair steps)

**For:** `areas/pieces/waterfall.gd`, `fx/fall.gdshaderinc`, `defs/fall_def.gd`, `tests/test_waterfall.gd`. Read `AGENTS.md` first. One `NOTES.md` entry and one commit when done. **Stop for review.**

## What's wanted

- A body in the fall cuts a **straight cutout underneath it**: water that reaches the body is blocked, so below a still body the gap's walls are **straight up and down**, starting at the body.
- When the body moves, the gap **bends into one smooth curve** that follows the path it took, carried down with the flow. **No stair steps**, at any speed or direction.
- The gap's walls use the **same edge flow as the fall's sides**: the same noise-wobbled outline and the same white foam rising toward the edge, streaming down with the water. No separate flat rim.
- Keep: the taper (the gap narrows and closes `gap_reach` below), `cut_from` (nothing cut near the top), splashes, `body_entered`/`body_exited`, `gap_at()` for gameplay.

## Why it steps now

The gap is built from **blocks**. A new block starts each time the body moves `BLOCK_MOVE` (half a radius), and each block has its own top edge (`b.z − y`) and its own taper starting at its own y. Their union has a corner wherever two blocks meet. The x is lerped *inside* a block, but y isn't, so any up or down movement leaves a step, and the hand-over between blocks needs patches (`cont_start`/`cont_end`, the `over` push). Smoothing the rim (commit 14aac60) hid some of it but can't remove it: the steps are in the shape, not the edge.

## The fix: a path, not blocks

Treat the gap as **the body's path in the flow's own space**. A parcel of water doesn't move sideways; it only falls. Give each parcel a fixed **phase** `s = travel(y) − time` (it's the same `tr − time` the shader already uses for the flow, so it stays fixed for a parcel as it falls). The parcel crossed the body's height at the moment the body's own phase `travel(body_y) − t` equalled `s`. So:

> The water at pixel (x, y) is missing if, at the moment its parcel passed the body's height, the body was within its half width of x.

The body's path in (x, s) is a curve. The gap is that curve, thickened by the half width and measured **sideways** (straight walls). There are no blocks to join, so there's nothing to step.

### Recording the path (`waterfall.gd`)

- Per body in the sheet: a **trail** of samples `{ x, y, t }` in the sheet's UV space. Add one when the body has moved more than ~1 px or 1/30 s has passed. Cap ~24 samples per body and up to 2 bodies (48 total; the player plus one more). When full, drop every other old sample rather than the oldest, so long trails stay smooth.
- **The newest sample is always "now"**: update its position each frame while the body is in the fall, so the gap's top follows the body exactly.
- When the body leaves, mark the trail ended (`t_end`). The water after that falls again; the gap's top falls away with the flow.
- Drop a trail when its oldest water has fallen off the bottom (as `step_blocks` does now).
- **Phases must fall over time:** `s_i = travel(y_i) − t_i` should go down from sample to sample. A body diving faster than the water can break that; clamp each `s_i` to just below the previous one (that part of the gap just closes up).
- Send to the shader: `uniform vec4 trail[48]` = (x, y, s, r) and `uniform ivec2 trail_range[2]` (start, count per body), plus `trail_end[2]` (the end phase, or a big number while still in).
- Remove: blocks, `BLOCK_MOVE`, `block_ends`, `cont_start`/`cont_end`, the `over` push, `gap_rim`.

### The cut (`fall.gdshaderinc`)

Per body, for the pixel's phase `sp = tr − time`:

1. If `sp` is above the newest sample's phase (the water hasn't reached the body yet), or above `trail_end` (it passed after the body left): **not cut**. Turn this into a distance so the top of the gap is a clean anti-aliased line: `top = (sp − s_top) * v_here` (px).
2. Find the segment `i` with `s[i+1] <= sp <= s[i]`, `u = (s[i] − sp) / (s[i] − s[i+1])`.
3. **Catmull-Rom** through samples i−1 … i+2 (repeat the end samples at the ends) for the centre `cx` and the body's height `cy` at that phase. That's what makes it one smooth curve: a straight lerp is continuous but kinks at each sample, and at speed those kinks show.
4. **Sideways speed widens it:** a body sweeping sideways covers more water than its width while a parcel passes it. Add half the x it moved while the parcel was within its height: `wide = 0.5 * abs(cx(sp + h) − cx(sp − h))`, with `h = r / v_here`. Without this, a fast sideways pass leaves a thin slanted sliver; that thin sliver is the other place the steps showed.
5. Taper as now: `w = (r + wide) * sqrt(clamp(1 − (y − cy) / gap_reach, 0, 1))`.
6. Gap distance (px, negative inside): `g = max(abs(x − cx) − w, top)`. Take the min over bodies.

A loop over ≤48 samples per pixel on one fall is fine. Skip a body's loop early when `sp` is outside its trail's phase range.

### The edges: the same flow as the sides

Don't draw a rim. **Merge the gap into the fall's edge distance** before the silhouette and the foam field are worked out:

```glsl
float edge = min(x + half_w + wl, half_w + wr - x);
edge = min(edge, gap_dist);   // the gap's walls are edges too
// then as now:
float out_edge = edge + (n - 0.5) * edge_foam;          // the ragged outline
float field = clamp(n + rise(edge, pinch) + ...);       // the white rising toward the edge
```

The noise `n` rides the flow, so the white border streams down the gap's walls like the sides. Don't apply the lip `pinch` to the gap: use the full `edge_foam`, or add a `gap_foam` setting if it wants to be different. Remove the "smooth edges without rim noise" special case. The curve under the noise is smooth now, so the noise no longer makes steps worse.

### The twin (`fall_def.gd`)

`FallDef.gap_center(trail: Array, sp: float) -> Vector2` (cx, cy, by the same Catmull-Rom) and `FallDef.gap_distance(...)`, matching the shader. `Waterfall.gap_at(uv)` uses them. Replace `blocked` and `gap_width` (or keep `gap_width` for the taper).

## Tests

Replace the block tests:

- **A still body:** the gap is cut directly below it, with the same x at every depth (straight walls), and not above it or beside it. It closes `gap_reach` down.
- **Moving sideways at a steady speed:** the centre changes **smoothly** with depth. Over a run of 1 px steps down the gap, no step jumps by more than a small bound (e.g. 1.5 px), and the step size changes gradually (no kinks).
- **Moving up and down:** no step in the gap's top or walls (the same check).
- **A fast sideways pass:** the gap is at least `2r` wide all along (the widening).
- **After leaving:** water below the body's last position is still cut until it falls away; water above it isn't.
- **Phase clamping:** a body diving fast doesn't break the search (no gaps or NaNs).
- `cut_from` still holds; `gap_at` matches the shader's twin.

## Done when

Flying through rail's waterfall: still, there's a straight cut down from the player; moving, it's one smooth curve trailing behind and falling away, with no steps at any speed or angle; its walls have the same white wobbly flowing edge as the fall's sides; leaving, the top falls away with the water.
