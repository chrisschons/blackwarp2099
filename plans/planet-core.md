# Plan: the planet core

Order: next after the current plans (row 17 in `PLAN.md`). Nine milestones (PC1–PC9; PC6–PC9 rebuild the tendrils as ink strings). Drafted 2026-11-28 from Chris's answers; the reference image is structure only (see "The reference").

**Before you start:** read `AGENTS.md` (coding rules) and this file. You don't need `PLAN.md` or the other plans. **Stop for review after each milestone:** one `NOTES.md` entry and one git commit per milestone. Close `areas/skyway.tscn` and `areas/planet_core.tscn` in the editor before editing them on disk.

**Why:** the planet's core is the most intense warp space in the game. A big **looping** space you circle around (horizontally and vertically), full of huge **transparent tendrils with black outlines** reaching out of the far back, where a giant glowing globe (the core) sits. The tendrils **pulse** outward from the core. Where they cross the play layer they are **obstacles**. Chunks of terrain sucked in from across time and space drift through as **landmarks**, so you can tell where you are. Gravity is low and (later) wonky.

## The reference

A Reddit image Chris attached on 2026-11-28 (not in the repo). **Take the structure from it, not the colours or texture:**
- **Take:** tendrils as fat tubes reaching from far back to front, some carrying on past the camera into the foreground, others ending in **knobby bits** (fingertip knobs, lumpy splits like hands). **Contour rings** wrap around each tube, so where a tube points at the camera its rings become concentric circles. **Transparent bodies with black outlines.** Far tendrils fade out with depth.
- **Leave out:** the tile grid overlay, the grain and print texture, the cool blue-grey colours, lighting and highlights on the tubes.

## What's already there (build on it)

- **Areas:** `Area` (`areas/area.gd`): `size`, `view`, `atmosphere` (the depth fade), `debris`. New areas start from `areas/_template.tscn` (or **New area** in the World tab). Travel: `Exit` / `Entrance` pieces, the `Areas` autoload.
- **Depth:** `DepthLayer` (`areas/depth_layer.gd`): `z_of(depth)`, `depth_scale(z, D)` with `D = view / VIEW_PER_Z` (300 at view 810), `place()` scales a layer about the camera. **The tendrils use the same projection per point** (`depth_scale(z_of(d), D)` about the camera centre) so they parallax exactly like the layers they pass through. Note how mild it is: at view 810, depth -3000 scales to 0.83 and -15000 to about 0.5, so "far back" means big negative depths.
- **Camera:** `game/camera.gd` clamps to `room.size` (`_clamp_axis`). **Player:** `game/player.gd` free flight, no gravity, `_clamp_to_room()`.
- **Solids:** play-layer `AreaShape`s become collision at load (`Area._build_collision`, `game/solids.gd`).
- **Tears:** `Tear` piece (`areas/pieces/tear.gd`), `TearDef`, `content/tears/warp.tres`, the halo from `plans/oil-and-tears.md` TR2.
- **Terrain:** `TerrainPiece` (`areas/pieces/terrain_piece.gd`) and `areas/terrain/float_rock_00*.tscn`: the landmark pool.
- **Reroll buttons:** `@export_tool_button("Reroll", ...)` as in `areas/pieces/cloud_field.gd`.
- **Gravity users today:** `fx.gd` (effect layers' `gravity`), `bullets.gd` (`def.gravity`), `rig.gd` (`GRAVITY` for hanging chains). All pull straight down at a fixed strength.

## Decisions (2026-11-28)

- **Playable area**, id `planet_core`. Start at **6 × 4 screens at view 810** (`size` 8640 × 3240).
- **Loops both ways:** fly off the right and you come back on the left, the same for top and bottom. No visible seam, no jump.
- **Seeded:** `seed` on the area plus a **Reroll** button; the layout is generated at load from the seed (same seed, same core). Shows in the editor so a seed can be picked by eye.
- **Look:** **transparent blobs with black outlines** is what matters. **Warm or shifting colours** (magenta, red, orange, gold; the colours can drift over time). **No grain, no tile grid, no lighting on the tendrils, only the depth fade.** No heat effects yet.
- **Tendrils pulse:** waves of colour and/or swelling travel out from the core along each tendril. Both are settings; try each at the review.
- **Tendrils move slowly,** with a **bigger shift on a big pulse**.
- **Obstacles where they cross the play layer.** Elsewhere they're scenery.
- **Landmarks:** random chunks from the terrain set, scattered by the seed.
- **Gravity: low, steady, to start.** **The player's movement doesn't change and gravity doesn't affect the player.** It applies to things that already fall (see PC5). Changes in strength and direction come later.
- **Way in:** a door in **skyway**, marked by a **big warp tear**.

---

## PC1: the looping area, the door and the landmarks

**The work:**
- **`areas/planet_core.tscn`** from the template: `id` `planet_core`, `view` 810, `size` 8640 × 3240, `debris` off, an atmosphere whose background colour is a deep warm dark (so far things fade into it). Peaceful category for now (no enemies until the space reads right).
- **Looping (`Area.loop`, a bool, off by default):**
  - **Player:** with `loop` on, `_clamp_to_room()` wraps the position instead (`fposmod`).
  - **Camera:** no clamp; when the player wraps, the camera shifts by the same `size` step in the same frame, so nothing jumps.
  - **Everything placed in the world shows at its copy nearest the camera:** one static helper, `Area.nearest_copy(p, cam, size) -> Vector2` (`p - size * round((p - cam) / size)` per axis), used by pieces that opt in (a `loops` group read by the area each frame), shots, effects and pickups. Shots and effects that leave a wrapped edge reappear on the other side, the same as the player.
  - **Depth layers:** shapes on non-zero layers also go through `nearest_copy` before the layer's scale, so far decor loops too. Far layers move less on screen per loop, so a far band can show a thing twice across the view if the band is sparse at the wrong spacing; the generator keeps far landmarks sparse enough that this doesn't read (log what you see).
  - The area's bounds drawing in the editor shows it's a loop (dashed edge, say).
- **The door:** in `areas/skyway.tscn`, a **big** `Tear` (warp look, about 3× the usual size, halo on) with an `Exit` to `planet_core` in its middle (the usual prompt-then-Use), and `Entrance_from_planet_core` next to it. In `planet_core`, a matching tear with `Exit_skyway` and `Entrance_from_skyway`. Connect both in the World tab. Say in `NOTES.md` where in skyway it went.
- **Generator (`areas/pieces/core_field.gd`, `@tool`, class `CoreField`):** one node in the area that owns the seed and builds everything generated: landmarks now, tendrils in PC2. `seed: int`, Reroll button, `build()` called at load and on any setting change in the editor. Generated nodes are made at runtime and **not saved into the `.tscn`** (keep the scene diff small).
- **Landmarks:** `landmarks: Array[PackedScene]` (start with the three `float_rock`s), `landmark_count`, depth range (mostly behind the play layer, a few in front), scale range, slow spin and drift. A few large ones near the play layer as the "you are here" anchors, decor only for now (no collision, so they can't trap you at the seam). They loop via `nearest_copy`.

**Tests (static):** `nearest_copy` returns the copy within half a `size` of the camera on each axis; wrapping the player and shifting the camera keeps the player's screen position the same; the generator gives the same landmark list for the same seed and a different one for another seed.

**Done when:** you enter through the big tear in skyway, fly in any direction forever without a seam or a jump, recognise the big landmarks when they come round again, and leave through the tear. **Stop for review.**

---

## PC2: the tendrils (the look)

**The shape:** each tendril is a 3D curve: x, y and **depth**. It starts at the far back (around the core's depth, `core_depth`, about -15000 to start) and reaches toward the camera, curving as it comes. It either **runs past the camera** (out through the front, past depth +600) or **ends in a knob** somewhere along the way. Most cross the play layer once; some stay behind it.

**The work:**
- **`TendrilDef`** (`defs/tendril_def.gd`) + `content/core/tendrils.tres`: count, radius range (world px at depth 0, tapering toward the far end), curl (how much it bends), how many end in knobs vs run out the front, ring spacing, outline width, body alpha, the warm palette (a few colours, or a cosine palette like the oil film's, with `drift` for slow colour change over time).
- **Generation (in `CoreField`):** per tendril, a few control points from the seed (far root → front), a smooth curve through them (Catmull-Rom), sampled into **rings** at even spacing along the curve. Each ring keeps its centre (x, y, depth), its tangent and its radius.
- **Projection, per frame:** each ring's centre through `nearest_copy` (by the tendril's root, so a tendril never splits across the seam) and then the depth projection about the camera; its radius times the same scale. **The ring as seen:** an ellipse whose long axis is the radius and whose short axis is the radius × how much the tangent points along depth (`|t.depth| / |t|`), turned across the projected tangent. Pointing straight at the camera, it's a circle; lying sideways, a thin line. That's the reference's contour look with no extra rules.
- **Drawing:**
  - **Body:** the outline of the tube is the hull of its rings (the two sides of the projected centreline, offset by each ring's projected radius), filled with the tendril's colour at `body_alpha` (about 0.3–0.5), **outlined in black**.
  - **Rings:** each ring's ellipse in black, thinner than the outline. Only the front half of a ring shows over the body (the back half is behind the glass: draw it fainter, or not at all; try both).
  - **Knobs:** the last ring becomes a rounded cap; a knob end adds 1–3 small lumps (short sub-tendrils with their own rings), the fingertip look.
  - **Depth fade:** colour and outline fade toward the atmosphere's background colour with depth, the same as the layers (use the area's fade, not a new one). Far tendrils end up pale and almost outline-free.
  - **Order:** tendrils cross depth, so one draw order per tendril is wrong. Split each tendril into **segments by depth band** and draw all segments of all tendrils back to front. Segments behind the play layer draw under it, segments in front draw over the player: two canvas items (`behind` and `front`) placed at the right z, or one per depth band if that's simpler with the existing layer ordering (check how `DepthLayer`s are ordered and say which in `NOTES.md`).
  - Build meshes (`ArrayMesh` or `draw_*` batched per frame) and keep an eye on the cost: start with 20–30 tendrils and ring spacing that gives a few hundred rings on screen.
- **Editor:** shows the tendrils at the camera's start position, rebuilt on Reroll.

**Tests (static):** the ring ellipse is a circle when the tangent points along depth and has zero short axis when it lies flat; the projection of a ring at depth 0 is its world position; segments come out sorted back to front; the same seed gives the same tendrils.

**Done when:** the core is full of see-through warm tendrils with black outlines and contour rings, reaching out of the far back; they swing and foreshorten like real tubes as you fly past, some knobbed, some running past the camera, the far ones fading out. **Stop for review.**

---

## PC3: tendrils as obstacles

**The work:**
- **Crossings:** where a tendril's curve crosses depth 0, find the point (between two rings) and its ring there: the ellipse it cuts through the play layer. That ellipse (as a polygon, 12–16 points) becomes a **solid**: the player bumps into it, shots hit it (with the usual hit sparks, no damage to it), the same as any play-layer shape. Use the existing solids path (`game/solids.gd`) rather than a new collision type; say how in `NOTES.md`.
- A tendril that lies almost flat along the play layer cuts a long thin ellipse: cap its length (`max_crossing_length`) so it doesn't become a wall across the area, or keep the generator from making them (try the generator first).
- **Spacing:** the generator keeps crossings apart (`crossing_gap`) so there's always a way through, including across the seam.
- **Debug view:** a key in debug builds draws the crossings' collision outlines.

**Tests (static):** a curve crossing depth 0 gives one crossing at the right point; a curve that stays behind gives none; crossings come out at least `crossing_gap` apart for a range of seeds.

**Done when:** you weave between the tendrils where they pass through the play layer, bumping off them and shooting them, and there's always a way through. **Stop for review.**

---

## PC4: slow motion and the pulse

**The work:**
- **`PulseDef`** (`defs/pulse_def.gd`) + `content/core/pulse.tres`.
- **Slow motion:** each tendril's control points (not the root) drift on slow noise (`sway`, `sway_speed`, in world px and seconds), so the tendrils move slowly. Rings are resampled or offset from the moved curve each frame.
- **The pulse:** waves travel **out from the core** along each tendril: phase = distance along the tendril − time × `pulse_speed`, a soft bump every `pulse_spacing`. Two effects, each with a strength (0 off), to try alone and together:
  - **Colour:** the bump brightens and shifts the body colour toward a hot colour (and the outline can thicken a little).
  - **Size:** the bump swells the radius (`swell`, a share of the radius). The rings and the outline swell with it.
- **The big pulse:** every `big_every` seconds (with some randomness), a strong wave rolls out from the core: bigger colour and swell, and the tendrils' sway gets a kick (`big_shift`) that eases back over a few seconds. A `big_pulse` signal on `CoreField` so the globe (PC5) and later sound can follow it.
- **Crossings follow:** the solids from PC3 move and swell with their tendrils. Check what happens when a crossing moves into the player (pushed out, the way moving solids do now, or add that if nothing moves today; say which). Swelling on the play layer is capped (`max_crossing_swell`) so a pulse can't trap the player.

**Tests (static):** the pulse phase moves outward (away from the root) over time; a swell of 0 leaves radii unchanged; sway is 0 at the root; the big pulse timer fires within its random range.

**Done when:** the tendrils sway slowly, waves of colour and/or swelling ripple out from the core along them, and every so often a big pulse rolls out and shifts everything. Both pulse looks are there to compare. **Stop for review.**

---

## PC5: the globe and low gravity

**The globe:**
- **`CoreGlobe` piece** (`areas/pieces/core_globe.gd`): a giant glowing sphere at the far back, behind the tendrils' roots. Since the space loops around the core, the globe **stays on the screen** (it's what you're circling): fixed to the view with a very small parallax, like the backdrop. A flat glowing disc with a soft halo, warm, in the `glow` group.
- **Follows the big pulse:** a flare and a swell on `big_pulse`.
- **The changing effect is still open:** leave a slot for it (a `look` shader parameter set, or a child effect) and don't build one yet.

**Low gravity:**
- **`Area.gravity: Vector2`** (default `(0, 900)`-ish, matching today's down pull; read the actual numbers in `fx.gd`, `bullets.gd` and `rig.gd` first) replaces the fixed down pull for **effects, debris, pickups, lobbed shots and hanging chains**. **Not the player.** `planet_core` sets it low (about 15–25% of normal; tune at the review).
- One place to read it (`Area.gravity_at(p)`, constant for now) so the later changes in strength and direction only touch that function.

**Tuning:** tendril count, radius, colour drift, pulse speeds and the sizes in one pass with Chris.

**Tests (static):** with `Area.gravity` at its default, effects and shots fall exactly as before; scaling it scales their fall; the player's movement is the same with any gravity.

**Done when:** the glowing globe sits at the heart of the view and flares with the big pulse, sparks, debris and lobbed shots drift down slowly, and the player flies as always. **Stop for review.**

---

## Tendril look, pass 2: the ink string (PC6–PC9)

Rewritten 2026-11-28 (second session of previews, in Claude chat). **Replaces** PC2's paths and rings and look pass 1's `pull` and `circles`, and an earlier draft of this section (strung paths, SVG cross-sections, contour lines from a height field) that turned out too complicated. Keeps PC3's crossings and PC4's sway and pulse, re-attached in PC9.

**The reference:** `Claude outputs/core_tendrils_ink/` holds the prototype (`step18.py`, one Python file, numbers below come from it) and the target previews: **`step18_sheet_whitelines.png`** (four seeds) and `step18_whitelines.png` (one, full size); `step18_sheet.png` is the same as silhouettes. Purple is where the warp tear goes. The prototype draws one tendril in a 1440 × 810 frame, starting lower left and heading for the right edge; in the core every tendril starts at the globe and heads outward (PC7).

**Parked:** Chris's SVG shapes (`img/svg/`) and the earlier prototypes in `Claude outputs/core_tendrils_proto/`. Not used now; the SVGs could come back later as targets for the deformation.

### The look (what the previews settled)

- **A long string of ink, built from stacked shapes.** A tendril is a run of filled shapes placed along a path, each drawn over the last: black fill, thin outline (white in the target look). Overlapping, the outlines read as rings stacking along a tube. Not a line or ribbon (it can't make the lobed outlines or the rings), not a per-pixel shader.
- **The path sprawls in spurts:** long smooth runs with a gentle drift, broken now and then by a burst (a curl, a quick zigzag, a hook), more often further along. Fluid, no corners.
- **Thin and dense at the start:** shapes packed tight in the first third, so the thin start reads as one continuous ink stroke.
- **Grows toward the end,** shrinking and swelling a little on the way, always heading for the full size.
- **Round until the last quarter,** then the shape deforms, more and more toward the end.
- **The plane at the halfway point:** everything before it is faded halfway to the background (gray in the target look); everything after is full strength.
- **The end is a warp tear:** the last shape is an animated warp tear, and the 1–2 before it a weaker version, so the tube dissolves into it.

---

## PC6: the ink tendril in a bench

Port the prototype to Godot in a bench first, so the look can be matched before the core's motion and looping come in.

**The work:**
- **`InkTendrilDef`** (`defs/ink_tendril_def.gd`) + `content/core/ink_tendril.tres`: every number below, grouped (Path, Bursts, Spacing, Size, Deform, Look).
- **`InkTendril`** (`areas/pieces/ink_tendril.gd`): the static maths (testable) and the drawing. `seed`, a Reroll button, shows in the editor.
- **The path (`sprawl`):** grown in 4 px steps up to `max_length` 3200.
  - **Calm:** `drift = drift × 0.95 + gauss(0, 0.012)`; heading += drift + (angle to the target − heading) × 0.02.
  - **Bursts:** chance per step `0.004 + 0.012 × u` (u: share of `max_length` so far). Kinds: curl (weighted ×2), zigzag, hook. Length 25–70 steps, rate 0.06–0.13 rad, side random.
    - Curl: heading += side × rate × sin(π i / n) × 1.6.
    - Zigzag: heading += side × rate × 0.9, flipping side every 6–14 steps.
    - Hook: heading += side × rate × 2.2 × max(0, 1 − i / (0.4 n)).
  - **Soft walls** (bench only; PC7 replaces them): keep 90 px off the top and bottom until near the right edge.
  - **Smoothing:** four passes of a [1, 2, 1] / 4 average over the points.
- **Placing shapes (`place`):** every 5 px for the first third, easing to every 18 px between 28% and 40% of the length.
- **Size:** radius `11 + (95 − 11) × u + 25 × deform`, where u is the shape's share of the length and `deform` is the deformation amount (below). × `(1 + 0.32 × wobble)`: smooth value noise along the length (about one swell or pinch every 7 shapes' worth), its strength easing to 0 over the last 12% so the end lands on the full size.
- **Deformation:** from `deform_from` 0.75. Each shape's outline is the last one's nudged: harmonics 2–6, each a random walk (`coef = coef × 0.985 + gauss(0, step)`, steps 0.060, 0.046, 0.028, 0.012, 0.005 for harmonics 2–6), started at 0 (a circle) at `deform_from`. The amount shown is `deform = ((u − 0.75) / 0.25)^1.8` (0 at 75%, 1 at the end); the outline is `r × (1 + deform × Σ (a cos kθ + b sin kθ))`, never under 0.35 r.
- **The plane:** shapes before u 0.5 are drawn faded halfway to the background colour (the prototype lays 50% white over everything drawn so far; in the game, tint those shapes instead, so the veil doesn't cover anything else).
- **The last shape:** a placeholder for now (solid purple, outline 5 px); the tear comes in PC8.
- **Drawing:** one `ArrayMesh` per tendril, rebuilt when it changes: each shape a triangle fan plus its outline as a line strip, in path order (each over the last). **Points per outline by size** (about r × 0.8, 12 to 96) and plain circles before `deform_from` need few. Keep an eye on the cost: a tendril is about 300 shapes; the core has 20–30.
- **Bench:** `tools/ink_tendril_bench/`, a 1440 × 810 frame like the prototype's, white background, four tendrils side by side like the sheet, Reroll, settings live, a key to switch black outlines / white outlines.

**Tests (static):** the same seed gives the same path and shapes; spacing is 5 px at the start and 18 px past 40%; the size is 11 at the start and 120 at the end (with the wobble settled); deformation is 0 before 75%; a burst only turns while it's running.

**Done when:** the bench looks like `step18_sheet_whitelines.png` / `step18_sheet.png` for a few seeds. **Stop for review.**

### PC6b: step 19 drawing tweaks (2026-11-29)

From `Claude outputs/core_tendrils_ink/step19.py` (previews `step19_sheet_whitelines.png`, `step19_sheet.png`). **Drawing only:** change how `InkTendril` sizes, deforms and draws its shapes. Don't touch the path (`sprawl`), the placing (`place`), the soft walls, PC7's origins/parallax/loop or anything outside the tendril's drawing. (step19 also made the path more sporadic; that part is **not** in this pass.)

- **Scales down instead of up:** `radius_start` 80, `radius_end` 12, `grow` 0 (values in `content/core/ink_tendril.tres`; the formula stays).
- **Calmer end:** new field `deform_amount` (Deform group, default 1.0 keeps the old look; set 0.35 in the `.tres`) multiplies the harmonics: outline `r × (1 + deform × deform_amount × Σ …)`.
- **Pink metablob at the player layer:** drawn at the plane (u = `plane`), after the faded shapes and before the full-strength ones, so the tendril passes in front of it. A metaball: one ball of radius 1.5 r at the shape on the plane (r = that shape's radius), plus 5 balls of 0.6–1.0 r spread evenly around it (angle jitter ±0.4 rad) at 1.6–2.4 r out; field `Σ rᵢ² / dᵢ²`, edge at 1. Fill `blob_color` (#FF5CB8), outline in the line colour, about 4 px. Seeded from the tendril's seed. New fields (Look group): `blob` (on/off), `blob_color`, `blob_size` (1.0 = the numbers above). Draw it as a contour polygon (marching squares, once per rebuild) into the same mesh, so it sits in path order.

**Tests (static):** with `deform_amount` 0 the outlines are circles; the blob's contour encloses the plane shape's centre; the same seed gives the same blob. Existing path and spacing tests stay unchanged.

**Done when:** the bench looks like `step19_sheet_whitelines.png` (ignoring the path shapes). **Stop for review.**

---

## PC7: into the core (origins, parallax, the loop)

**How a tendril moves:** real parallax, not a pull. Each point along a tendril gets a **parallax factor** `p(u)`: **0 at the origin** (the core), **1 at the plane** (u 0.5), rising a little past it (about 1.15 at the end: in front of the play layer, so it leads the world slightly). Each frame:

`screen(u) = shape(u) + Δ × p(u)`

- `shape(u)`: the tendril as generated, in screen space, for one reference camera: starting on the globe, sprawling outward (PC6's path with the origin on the globe and the target outward from the centre, in a random direction; drop the soft walls).
- **Anchor:** the shape's point at the plane, `shape(0.5)`, is pinned to a point in the world. The generator places anchors round the area, kept `crossing_gap` apart round the loop (PC3's rule), and the reference camera is whatever puts the anchor where `shape(0.5)` is.
- `Δ`: how far the camera is from that reference: `nearest_copy(anchor, camera) − camera − (shape(0.5) − screen centre)`. The anchor loops like everything else; nothing else needs to.
- So as you fly, the origin stays on the globe, the middle moves part way, the black end moves with the world, and the tendrils swing round the core like spokes, keeping their shape. It reads as depth because it is the same motion depth makes.
- **Size isn't scaled by depth again.** The prototype's growth already stands in for perspective.

**The work:**
- **Origins:** spread over the globe's disc (`root_area`); the first few percent of each tendril starts **behind the globe's glow** and fades in (`root_fade`), so origins don't all meet in a knot at one point.
- **The loop seam:** when an anchor is about half a loop away its nearest copy flips sides, and the whole tendril would jump (its thin start still reaches the globe). **Loop fade** (look pass 1's `loop_fade`) fades a tendril out by how far its anchor is round the loop; set it so tendrils are gone before the flip.
- **Behind and in front:** the shapes before the plane draw behind the play layer (with the fade), the ones after it in front of the player. Two canvas items per tendril, placed like `CoreField`'s depth bands. Between tendrils, sort by anchor distance for now.
- **Obstacles:** the shapes around the plane (u about 0.48–0.52) make the tendril's solid at the play layer, a convex outline of them handed to the solids and the physics body the way PC3 does. Parallax 1 there, so it's pinned to the world.
- **Count and length:** 20–30 tendrils; the anchor 400–900 px out from the core in the reference view; tune `max_length` so the ends reach well past the screen edge from where they're seen.
- **Debug:** a key shows each tendril's anchor and its `p(u)` as dot colour (red behind the plane, black past it).

**Tests (static):** `p` is 0 at the origin and 1 at the plane; with Δ = 0 the tendril is its generated shape; the origin doesn't move for any Δ; the anchor moves exactly with the world; loop fade is 0 before the copy flips.

**Done when:** in the core, tendrils sprawl out of the globe and swing round it as you fly round the loop, the black ends staying put in the world, no jumps at the seam, solid where they pass the play layer. **Stop for review.**

---

## PC8: the tear at the end

**The work:**
- **The last shape is an animated warp tear:** its outline filled with the tear look (`fx/tear.gdshader`, `TearDef`, `content/tears/warp.tres`): the wobbling edge breaking into the tear's dots, and through it the window onto elsewhere (fog, stars), the inside in screen space as the `Tear` piece does.
- **The 1–2 shapes before it** (a setting) get a weaker version (less window, more of the tendril's fill), so the tube dissolves into the tear.
- One shared material where possible (per-tendril values as instance uniforms or vertex colour).
- The tear end isn't solid.

**Tests (static):** the tear shapes are the last 1–3; only the last is at full strength.

**Done when:** every tendril ends in a small animated warp tear that the tube melts into. **Stop for review.**

---

## PC9: sway, pulse and clean-up

**The work:**
- **Sway (PC4):** slow offsets added to `shape(u)`, more toward the end, none at the origin.
- **Pulse (PC4):** waves of swelling (a multiplier on each shape's radius) and/or colour running out from the core along u; the big pulse's kick adds a sideways shove that eases back. `max_crossing_swell` still caps the solid at the plane.
- **Clean-up:** remove PC2's rings, `circles`, `pull`, `pull_power` and the old tendril drawing from `CoreField` / `CoreTendrils`; update or replace `content/core/tendrils.tres`.

**Done when:** the ink tendrils sway and pulse, the big pulse kicks them, and nothing of the old tendril look is left. **Stop for review.**

---

## Open (decide at a review)

- ~~Roots stay put or aim at the globe~~: settled by PC7 (parallax from the core: origins on the globe, anchors in the world).
- The globe's changing effect.
- Gravity changing in strength and direction (zones, over time, with the big pulse?).
- Heat (haze, embers; the underground plan's tools).
- Enemies, and whether landmarks become solid.
- Objects from other areas sucked in (wreckage, rail bits, town signs) as more landmarks.
- Sound: a hum from the core, the pulse.

## Not in this (on purpose)

The tile grid, grain or print texture, lighting on the tendrils, heat effects, gravity on the player.
