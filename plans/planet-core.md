# Plan: the planet core

Order: next after the current plans (row 17 in `PLAN.md`). Nine milestones (PC1–PC9; PC6–PC9 rework the tendrils' look). Drafted 2026-11-28 from Chris's answers; the reference image is structure only (see "The reference").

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

## Tendril look, pass 2 (PC6–PC9)

Added 2026-11-28 after a round of still previews made in Python (in Claude chat, not in Godot). **Replaces** PC2's paths and rings and look pass 1's `pull` and `circles`; keeps PC3's crossings and PC4's sway and pulse, re-attached in PC9.

**References:** the prototype and its README are in `Claude outputs/core_tendrils_proto/` (`strung.py`, `shapes_svg.py`, `final.py`, `final2.py`; numbers below come from there). Previews: `Claude outputs/bw_3.png` and `bw_11.png` (**the target**, black-and-white debug look), `final_3_thin.png` (the colour look at the target width), `final_3.png` / `final_11.png` (too wide), `core_tendrils_proto/dots_strung.png` (paths), `dots_placed.png` (why the pull fails). The shapes are Chris's: `img/svg/shapes-calm.svg` (6) and `img/svg/shapes-varied.svg` (20), Illustrator exports, one closed path each.

### What the previews settled

- **Roots, not worms.** No forks. A root heads out from the core in short steps with uneven turns and the odd kink, not smooth S-bends.
- **The globe pull was what made worms.** Drawing a world-space path's deep end toward the globe bends it into loops and hairpins as soon as its crossing isn't next to the core (`dots_placed.png`), and the bends swing as the camera moves. So: **behind the plane, a root is strung from the core to its crossing**, not pulled (below).
- **The plane** is the play layer. Behind it, tendrils are **see-through and calm** (you see every layer's lines through the ones in front); past it they are **bold, filled and varied**.
- **Topographic contour lines** instead of rings: each tendril is a height field (height = nearness to the camera) and the lines are its contours: arcs across a tube where it climbs, closed loops round a summit. Circles overlapping like a slinky read as chain mail; the contours read as a line-art topo map.
- **Cross-sections come from Chris's SVG shapes,** calm set behind the plane, varied set past it, morphing along the tube.
- **Width:** about 0.6 of PC2's (front radius 33–78 px at the plane instead of 55–130).
- **Ending (Chris, 2026-11-28):** after a tendril crosses the play layer it carries on for **3–5 more steps, and the last step is the warp tear effect**. No more tendrils running out past the camera. Taken here as: a **step** is one shape key (`key_len`, below), so the front part is 3–5 keys long, and the last key is drawn with the tear look. Confirm at the PC8 review.

---

## PC6: strung paths

**The work:**
- **The crossing stays the anchor.** The generator still places each tendril's **crossing** (where it passes depth 0) in the world, kept `crossing_gap` apart round the loop (PC3's rules). Each frame the crossing goes through `nearest_copy` and the projection to its screen point **C**. The root's screen point **A** is fixed on the globe (spread over `root_area`, as now).
- **Behind the plane, a local root shape** per tendril, made once from the seed: grown along +x in unit steps (`steps` 70): the turn rate decays (`persist` 0.75) and gets random kicks (`wander` 0.03, growing ×(1 + `wander_grow` 1.2 × t) along the root), a kink now and then (chance `kink_p` 0.10 × (0.5 + t) per step, size 0.12–0.35 rad), and the heading eased back toward +x (`straighten` 0.06; lower wanders into worms again, see the bottom row of `dots_strung.png`). Rounded with two passes of corner cutting (Chaikin). `strung.grow_local` in the prototype.
- **Each frame, map it A → C** with a similarity (rotate and scale so its start is A and its end is C). Depth along it: `root_depth × (1 − u)^1.6` (deep fast, easing into the plane). The kinks keep their shape and stretch a little as |C − A| changes; the root never loops or swings. Drop `pull`, `pull_power` and the old 5-point Catmull-Rom.
- **Past the plane:** world space from the crossing along the last heading (with a little wander: turn × 0.8 + noise 0.05 rad per 12 px), depth rising from 0 to the end depth, projected like a decor layer. Its length comes from PC8; until then use 3–5 × `key_len`.
- **Tendrils that never cross** (PC3's stay-behind knobs) keep a place: strung from the core to a point behind the plane, ending in a calm summit. Keep `behind_share` if it still reads; say at the review.
- **Radius:** grows from `taper` 0.22 × front radius at the root to the front radius at the plane (power 0.9), keeps growing past it (up to +35% at the end), × a slow swell and pinch (±18%, noise period ~140 px). Screen radius × the depth scale.
- **Debug view (key in debug builds):** the paths as dots on white, red behind the plane, black past it, the root and crossing marked (the prototype's `dots_strung.png`).

**Tests (static):** the mapped path starts at A and ends at C for any A, C; its depth is `root_depth` at the start and 0 at C; the same seed gives the same local shape; straighten 1 gives a straight line.

**Done when:** in the core, every root fans out of the globe to its crossing with uneven kinks, no loops, and stays that way as you fly round the loop. **Stop for review.**

---

## PC7: shapes, the plane and contour lines (bench first)

**Shapes:**
- **`TendrilShapesDef`** (`defs/tendril_shapes_def.gd`) + `content/core/shapes.tres`: `calm` and `varied` as `Array[PackedFloat32Array]`, each a radius-by-angle profile (64 samples, mean radius 1).
- **Baked from the SVGs by a tool** (`tools/core_shapes.gd`, a Rebake button on the def): parse the Illustrator path data (M, C, S, L, H, V, Z, absolute and relative), sample each closed path, take its centroid, cast 64 rays and keep the farthest hit, normalise to mean radius 1, **turn it so its long axis points along 0** (second moment of the outline), soften with a small circular blur (calm 2 samples, varied 1). `shapes_svg.py` + `final2.align` / `blur` in the prototype. Varied #8 (counting from 0) folds back on itself and loses its inner dent this way; fine for now.
- **Along a tendril:** a run of keys, one every `key_len` (260 screen px at the plane; pick world or screen units and say which). Each key is a random shape from the set, mirrored across its long axis half the time, flipped end for end half the time, with a small twist (±0.35 rad). Between keys the profiles blend (smoothstep) **in the aligned frame**, the twist blends as an angle, then the result turns to the **smoothed heading** (heading over ±12 rings, then a Gaussian of σ 10 rings). Blending shapes at different angles was what made the jagged morphs; don't.
- **Calm into varied** across the plane: the calm run and the varied run blend by the plane factor (below), ring by ring.
- Rings every **4 px** on screen (7 px left a sawtooth on the edges).

**The plane:** a factor per ring, smoothstep over depth `plane_from` −500 to `plane_to` +150. Behind: body alpha 0.10, lines 1.1 px fading with depth, outline thin. Past it: body alpha 0.62 and darker colour, lines 2.4 px, outline 6 px. **Black-and-white debug look** (key in debug builds): white page, gray lines and no fill behind the plane, black lines on a white fill past it (`bw_3.png`).

**Contour lines:** per tendril, a height field: every ring adds a dome over its cross-section, height = `(depth − root_depth) / −root_depth × depth_span` (500) + R × √(1 − q²) (q: distance from the ring's centre over the shape's radius at that angle); the field is the max over rings. Lines every `contour_step` (12) height units; the outline is the field's edge. The black lines bunch at the edges of the front shapes (the dome is steep at its rim); a flatter dome is a knob to try.

**The hard part: drawing this in Godot (Compatibility renderer).** The prototype builds the field on the CPU per tendril and traces lines (seconds a frame). Build a **bench first** (`tools/tendril_bench/`: a few tendrils, a camera you can move round them, the b/w look, the settings live) and try:
- **A: height textures.** Draw each ring's dome into an offscreen height texture (SubViewport) as a mesh with height in its colour; a full-screen shader draws contours where `floor(h / step)` changes between neighbouring pixels (and the outline where the field starts). There's no MAX blend in Compatibility, so draw rings near-last (by height) and check how far that is from the true max at overlaps. **Behind the plane the lines of farther tendrils have to show through nearer ones**, so one texture for everything isn't enough: try one per depth band (e.g. far, near-behind, front), composited back to front.
- **B: CPU on a coarse grid.** The field per tendril on a grid of ~6–8 px cells, marching squares for the lines, drawn as polylines; only for tendrils on screen, and the deep part can update less often. Simpler to get right; check the cost.
Compare both against `bw_3.png` / `bw_11.png` for look and cost (budget: the core's tendrils under ~4 ms a frame in a debug build, as PC4 measured), say which won in `NOTES.md`, then put it in `CoreField`.

**Tests (static):** a baked profile has 64 samples with mean 1 and its long axis at 0; mirroring and flipping keep that; the blend of two keys at f 0 and 1 gives the keys; the plane factor is 0 behind `plane_from` and 1 past `plane_to`; the field of one round ring has circular contours.

**Done when:** in the bench, then in the core, tendrils look like the previews: see-through gray-line roots behind the plane, bold varied shapes past it, morphing smoothly, drawn as contour lines; within the frame budget. **Stop for review.**

---

## PC8: the front end and the tear

**The work:**
- **3–5 steps past the plane** (random per tendril): the front part is that many keys long, ending at depth 80–700 (in front of the player, not past the camera).
- **The last step is a warp tear.** The last key's cross-section (or the field's top, the summit) is drawn with the tear look (`fx/tear.gdshader`, `TearDef`, `content/tears/warp.tres`): its edge breaking into the tear's halftone dots, and through it the window onto elsewhere (fog, stars). The tear's inside stays in screen space, as the `Tear` piece does. Fade the contour lines out over the step before it, so lines meet the tear rather than ending on it.
- Try it as a **summit** (contours closing into the tear, the tear filling the top loop) and as a **cut** (the tube's end sliced open, the tear filling the slice); keep whichever reads.
- The tear end isn't solid (the crossing at the plane is).
- **Cost:** one tear per tendril on screen, so share one material where you can (the tear's per-instance values as instance uniforms or vertex colour).

**Tests (static):** the front part has 3–5 keys; the tear step is the last; the end depth is in front of the play layer.

**Done when:** every crossing tendril carries on a few steps toward you and ends in a small warp tear. **Stop for review.**

---

## PC9: reconnect crossings, sway and pulse

**The work:**
- **Crossings (PC3):** the solid at the plane is the **cross-section at the crossing ring**: its blended profile at that ring's size (instead of PC3's ellipse), as a convex polygon for the physics body, or decomposed if a varied shape is concave. `max_crossing_swell` still caps how much a pulse can grow it.
- **Sway (PC4):** behind the plane, sway the local root shape's points (not A or C); past it, the world-space part as now. Keep it slow.
- **Pulse (PC4):** the swell multiplies R per ring as before; the colour pulse moves to the line colour and fill past the plane, and to line brightness behind it (decide at the review). The big pulse's kick stretches the local shape sideways and eases back.
- **Loop fade (look pass 1):** keep fading tendrils in and out by how far their crossing is round the loop.
- Clean out what's left of PC2's rings, `circles`, `pull` and `pull_power`; update `content/core/tendrils.tres`.

**Done when:** the new tendrils are obstacles at the plane again, sway, pulse and kick, and nothing from the old look is left. **Stop for review.**

---

## Open (decide at a review)

- ~~Roots stay put or aim at the globe~~: settled by PC6 (strung from the core to the crossing).
- The globe's changing effect.
- Gravity changing in strength and direction (zones, over time, with the big pulse?).
- Heat (haze, embers; the underground plan's tools).
- Enemies, and whether landmarks become solid.
- Objects from other areas sucked in (wreckage, rail bits, town signs) as more landmarks.
- Sound: a hum from the core, the pulse.

## Not in this (on purpose)

The tile grid, grain or print texture, lighting on the tendrils, heat effects, gravity on the player.
