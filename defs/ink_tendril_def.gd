@tool
class_name InkTendrilDef
extends Resource
## The planet core's ink tendrils (plans/planet-core.md PC6–PC9): a long string of filled shapes
## stacked along a sprawling path, thin and dense at the start, growing toward the end, round until
## the last quarter and then deforming; faded before the plane (halfway), a warp tear at the end.
## Numbers from the prototype (Claude outputs/core_tendrils_ink/step18.py). Read by InkTendril.

@export_group("Path")
## Grown in steps of this many px, up to max_length px.
@export_range(1, 20, 0.5) var step: float = 4.0
@export_range(200, 10000, 10) var max_length: float = 3200.0
## Calm runs: the turn rate drifts (× drift_keep each step + noise drift_noise radians) and the
## heading eases toward the target (steer). It starts within ± start_spread radians of it.
@export_range(0, 1, 0.005) var drift_keep: float = 0.95
@export_range(0, 0.1, 0.001) var drift_noise: float = 0.012
@export_range(0, 0.2, 0.001) var steer: float = 0.02
@export_range(0, 1.6, 0.01) var start_spread: float = 0.3
## Passes of a [1, 2, 1] / 4 average over the points (fluid, no corners).
@export_range(0, 12) var smooth_passes: int = 4
## Then the whole path rounded off over about this many px (0: not), so bends stay wide enough for
## the thickness and never kink. The shapes, solids and lines all follow the rounded path.
@export_range(0, 200, 1, "suffix:px") var path_smooth: float = 0.0
## Soft walls (the bench's frame only): keep this far off the top and bottom.
@export_range(0, 400, 1) var wall_margin: float = 90.0

@export_group("Bursts")
## Chance of a burst each step: .x + .y × u (u: share of max_length so far), so more often later.
@export var burst_chance: Vector2 = Vector2(0.004, 0.012)
## Its length in steps (min, max) and turn rate (radians a step, min, max). Kinds: curl (weighted
## × curl_weight), zigzag (flipping side every zigzag_flip steps), hook.
@export var burst_steps: Vector2i = Vector2i(25, 70)
@export var burst_rate: Vector2 = Vector2(0.06, 0.13)
@export_range(0, 10, 0.1) var curl_weight: float = 2.0
@export var zigzag_flip: Vector2i = Vector2i(6, 14)

@export_group("Spacing")
## Px between shapes: spacing_first at the start, easing to spacing_rest over spacing_ease (share
## of the length).
@export_range(1, 60, 0.5) var spacing_first: float = 5.0
@export_range(1, 60, 0.5) var spacing_rest: float = 18.0
@export var spacing_ease: Vector2 = Vector2(0.28, 0.40)

@export_group("Size")
## Radius: radius_start at the start, radius_plane at the plane (the player layer), radius_end at
## the end, straight between them, + grow × deform (so 120 at the end with these).
@export_range(0, 200, 0.5) var radius_start: float = 11.0
@export_range(0, 400, 0.25) var radius_plane: float = 53.0
@export_range(0, 400, 0.5) var radius_end: float = 95.0
@export_range(0, 200, 0.5) var grow: float = 25.0
## × (1 + wobble × noise): a swell or pinch every wobble_period (noise steps over wobble_scale per
## length), easing out from wobble_settle on so the end lands on the full size.
@export_range(0, 1, 0.01) var wobble: float = 0.32
@export_range(0.5, 50, 0.5) var wobble_period: float = 7.0
@export_range(1, 1000, 1) var wobble_scale: float = 140.0
@export_range(0, 1, 0.01) var wobble_settle: float = 0.88

@export_group("Deform")
## From deform_from on, each shape's outline is the last one's nudged: harmonics 2–6, each a random
## walk (× damp + noise harmonic_steps[k − 2]). Shown × ((u − deform_from) / (1 − deform_from))^deform_power,
## never under min_scale of the radius.
@export_range(0, 1, 0.01) var deform_from: float = 0.75
@export_range(0.2, 5, 0.05) var deform_power: float = 1.8
@export var harmonic_steps: PackedFloat32Array = PackedFloat32Array([0.060, 0.046, 0.028, 0.012, 0.005])
@export_range(0.8, 1, 0.001) var damp: float = 0.985
@export_range(0, 1, 0.01) var min_scale: float = 0.35
## × the harmonics (1: step 18's lumpy end; less is calmer).
@export_range(0, 2, 0.01) var deform_amount: float = 1.0

@export_group("End")
## The last stretch (from scatter_from of the length on), more and more toward the end: shapes go
## missing (up to scatter_skip of them at the end), slide along the path (± scatter_gap of the
## spacing, so the gaps vary), squash (up to scatter_squash) and turn any way. The last shape stays.
## scatter_from 1: none.
@export_range(0, 1, 0.01) var scatter_from: float = 0.8
@export_range(0, 1, 0.01) var scatter_skip: float = 0.35
@export_range(0, 2, 0.01) var scatter_gap: float = 0.5
@export_range(0, 0.8, 0.01) var scatter_squash: float = 0.35
## In the core: an ink effect on the last shape (fewer, bigger, slower, longer-lived drops than the
## seep; empty: none).
@export var end_ink: EffectDef = preload("res://content/core/ink_end.tres")
@export_range(1, 500) var end_ink_cap: int = 30

@export_group("Look")
@export var fill: Color = Color.BLACK
## Outline colour and width (px); white_lines swaps to line_white (the target look).
@export var line: Color = Color.BLACK
@export var line_white: Color = Color.WHITE
@export_range(0, 10, 0.1) var line_width: float = 1.2
@export var background: Color = Color.WHITE
## The plane: shapes before this share of the length are faded plane_fade of the way to the
## background.
@export_range(0, 1, 0.01) var plane: float = 0.5
@export_range(0, 1, 0.01) var plane_fade: float = 0.5
## The pink metablob at the player layer (PC6b): drawn at the plane, after the faded shapes and
## before the full-strength ones. A ball of 1.5 r on the plane shape (r its radius) and 5 of
## 0.6–1.0 r round it, 1.6–2.4 r out, merged (Σ rᵢ² / dᵢ², edge at 1), × blob_size. Filled
## blob_color, outlined in the line colour blob_line px wide (screen px).
@export var blob: bool = true
@export var blob_color: Color = Color("#ff5cb8")
@export_range(0.1, 4, 0.05) var blob_size: float = 1.0
@export_range(0, 12, 0.5) var blob_line: float = 4.0
## It's animated: the balls round the middle drift (blob_motion of their angle and distance, a
## little of their size) at blob_speed (rad/s), each on its own phase.
@export_range(0, 10, 0.05) var blob_speed: float = 1.2
@export_range(0, 1, 0.01) var blob_motion: float = 0.25
## The last shape's outline width (it's the warp tear, PC8).
@export_range(0, 20, 0.5) var cap_line: float = 5.0
## Points round each outline: radius × points_per_px (× circle_points for round ones), min, max.
@export_range(0.05, 4, 0.05) var points_per_px: float = 0.8
@export_range(0.1, 1, 0.05) var circle_points: float = 0.5
@export var points: Vector2i = Vector2i(12, 96)

@export_group("In the core")
## How many tendrils (PC7). Each sprawls a random way out of its own spawn point on the map, its
## plane point pinned to an anchor in the world; anchors are kept crossing_gap apart edge to edge
## round the loop (a tendril that won't fit after a few tries is left out) and door_clear from the
## doors.
@export_range(0, 200) var count: int = 60
## The spawn point is far back: it moves this much with the world (0: stays put on screen, like the
## globe; 1: with the world, like the play layer).
@export_range(0, 1, 0.01) var origin_parallax: float = 0.25
@export_range(0, 2000, 10) var crossing_gap: float = 280.0
@export_range(0, 4000, 10) var door_clear: float = 900.0
## The start fades in over this share of the length (out of the far back).
@export_range(0, 0.5, 0.005) var root_fade: float = 0.06
## How much a point moves with the world: 0 at the origin, 1 at the plane, this at the end (in
## front of the play layer, leading the world a little).
@export_range(1, 2, 0.01) var front_parallax: float = 1.15
## A tendril fades out as it stretches: by how far the camera is from its reference view (|delta|,
## world px), full up to .x, gone at .y. So it's never shown pulled far out of its shape, and it's
## gone long before its anchor's copy flips at the loop's seam.
@export var max_stretch: Vector2 = Vector2(600, 1300)
## Off: no stretch fade; a tendril shows in full until just before its spawn point's copy flips at
## the loop's seam (the start still fades in).
@export var stretch_fade: bool = false
## It fades as one through a halftone (px between dots), not see-through. fade_world on: the dots sit
## fixed in the world (world px) and move with it; off: fixed to the screen (screen px).
@export_range(2, 20, 0.5) var fade_dot: float = 4.0
@export var fade_world: bool = true
## The shapes in this band of the length make the tendril's solid at the play layer.
@export var solid_band: Vector2 = Vector2(0.48, 0.52)
## Ink seeping out where the tendril starts showing (the shape at root_fade, the cutoff: an
## AmbientEffect on each, far back with it; empty: none).
@export var seep: EffectDef = preload("res://content/core/ink_seep.tres")
@export_range(1, 500) var seep_cap: int = 60
## A black metablob there too (animated like the pink one, its own seeded balls): cut_blob_size ×
## the cutoff shape's radius, filled cut_blob_color, no outline.
@export var cut_blob: bool = true
@export var cut_blob_color: Color = Color.BLACK
@export_range(0.1, 6, 0.05) var cut_blob_size: float = 1.0

@export_group("Tear")
## The end is a warp tear (PC8): the last shape at full strength, the tear_before shapes before it
## weaker and weaker, so the tube dissolves into it. show_tear off: plain shapes to the end.
@export var show_tear: bool = true
@export_range(0, 6) var tear_before: int = 2
## The window onto elsewhere reaches this share of the shape's radius (× the strength), ringed by a
## black rim and, outside it, tear_band (share of the radius) of halftone dots (holes onto the other
## side, tear_dot screen px apart). The edges crawl by tear_crawl.
@export_range(0, 1, 0.01) var tear_window: float = 0.66
@export_range(0, 1, 0.01) var tear_band: float = 0.3
@export_range(2, 40, 0.5) var tear_dot: float = 6.0
@export_range(0, 0.5, 0.01) var tear_crawl: float = 0.1
## The other side seen through it (posterized drifting fog and stars).
@export var tear_fog_a: Color = Color(0.07, 0.04, 0.16)
@export var tear_fog_b: Color = Color(0.36, 0.17, 0.46)
## In the core: a warp Tear piece (areas/pieces/tear.gd, as in Down) on each tendril's end, following
## it as it sways. Its rect is tear_size × the end shape's radius; it opens to tear_open over
## tear_open_time. tear_def empty: content/tears/warp.tres.
@export var tear_piece: bool = false
@export var tear_def: TearDef
## Keep its halo (off: it reads the screen as at the first tear drawn, so it cuts away tendrils).
@export var tear_halo: bool = false
@export_range(0.5, 24, 0.1) var tear_size: float = 8.4
@export_range(0, 1, 0.01) var tear_open: float = 0.75
@export_range(0, 10, 0.05, "suffix:s") var tear_open_time: float = 1.35

@export_group("Break")
## In the core a tendril can be killed: hp, hit on its solid at the player layer (TendrilTarget).
## Killed, it breaks: every shape (and its blobs) flies straight out from the screen's middle at
## break_speed px/s (× 0.6–1.4 each) and fades out over break_time s; its solid goes.
@export_range(1, 2000, 1) var hp: float = 60.0
## A hit flashes its pink metablob this colour.
@export var hit_color: Color = Color.WHITE
@export_range(0, 4000, 10) var break_speed: float = 700.0
@export_range(0.1, 6, 0.05, "suffix:s") var break_time: float = 1.4
## Its waves of darters and swarmers, by the midboss's rules, growing as it's hurt (TendrilBrain;
## empty: none).
@export var waves: TendrilBrain = preload("res://content/core/tendril_waves.tres")

@export_group("Motion")
## The pulse and sway (content/core/pulse.tres, PC9) leave the shapes round the plane alone: no sway
## within sway_hold of it (u), and the swell capped at PulseDef.max_crossing_swell there, loosening
## over swell_ease, so the solid stays true. The colour pulse heats the shapes past the plane
## heat_front of the way to PulseDef.hot, behind it heat_behind.
@export_range(0, 0.3, 0.005) var sway_hold: float = 0.03
@export_range(0.005, 0.5, 0.005) var swell_ease: float = 0.06
@export_range(0, 1, 0.01) var heat_front: float = 0.4
@export_range(0, 1, 0.01) var heat_behind: float = 0.3

@export_group("Lines")
## CoreField's line drawing (CoreField.drawing LINES, planet_core_2): each tendril is three Line2Ds
## (the faded start far back, the back half, the front half) in plain ink, no outline, with the
## shapes' radii as its width. Over that, the width billows like the smoke column: waves of swelling
## and pinching (line_variation of the width either way) line_wave px apart, rolling out from the
## core at line_speed px/s, with lobes (line_lobes) riding on them. Only the drawing changes: motion,
## solids, targets, blobs, ink and the end tear are the shapes' own.
## The lines are built once; the billowing is in the shader (fx/ink_line.gdshader).
@export_range(0, 1.5, 0.01) var line_variation: float = 0.55
@export_range(20, 3000, 10, "suffix:px") var line_wave: float = 420.0
@export_range(0, 2000, 5, "suffix:px/s") var line_speed: float = 140.0
@export_range(0, 1, 0.01) var line_lobes: float = 0.35
## × the billowing before the plane (where the tendril connects to the play layer), easing to all of
## it over the 0.1 of the length after: calmer and more even from the start to there.
@export_range(0, 1, 0.01) var line_back_variation: float = 0.3
## The end breaks up as the stacked shapes do (the End group): from scatter_from on the shapes
## themselves are drawn, and the line thins away under them over this share of the length.
@export_range(0.01, 0.3, 0.01) var line_end_taper: float = 0.05
## × the shapes' radii (1: the same size as the stacked shapes).
@export_range(0.2, 3, 0.01) var line_size: float = 1.0
## Px between the line's points along the path (longer shows as straight facets on the bends).
@export_range(2, 80, 1, "suffix:px") var line_step: float = 5.0
## Near the plane the billowing eases off (as the sway does), so the drawing matches the solid.
@export_range(0, 1, 0.01) var line_plane_hold: float = 0.7
