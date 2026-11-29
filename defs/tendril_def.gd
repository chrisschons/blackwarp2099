@tool
class_name TendrilDef
extends Resource
## The planet core's tendrils (plans/planet-core.md, look pass 2: PC6–PC9): roots strung from the
## globe to where they cross the play layer, then on toward you for a few steps, ending in a small
## warp tear. Behind the play layer (the plane) they're see-through and calm; past it bold, filled
## and varied. Cross-sections come from Chris's shapes (TendrilShapesDef), drawn as topographic
## contour lines of a height field (fx/core_tendril.gdshader). Read by CoreTendrils and CoreField.

@export_group("Shape")
@export_range(0, 120) var count: int = 24
## Radius at the play layer (world px), a random pick between these.
@export var radius: Vector2 = Vector2(33, 78)
## The radius at the root as a share of the radius at the play layer (it grows with power 0.9).
@export_range(0.05, 1, 0.01) var taper: float = 0.22
## The root's depth (around the core) and how much it varies (± share).
@export_range(-20000, -500, 10) var root_depth: float = -6000.0
@export_range(0, 0.5, 0.01) var root_spread: float = 0.12
## How the depth rises from the root to the end: root_depth × (1 − u)^this (deep fast, easing in).
@export_range(0.5, 4, 0.05) var depth_power: float = 1.6
## Share of tendrils that never cross the play layer: strung from the core to a point behind it
## (depth a pick in behind_depth), ending in a calm summit.
@export_range(0, 1, 0.01) var behind_share: float = 0.3
@export var behind_depth: Vector2 = Vector2(-1500, -300)
## A slow swell and pinch along the tube (± share of its radius, every swell_period px or so).
@export_range(0, 1, 0.01) var swell: float = 0.18
@export_range(10, 2000, 1) var swell_period: float = 140.0

@export_group("Root path")
## The local root shape (PC6): grown in unit steps heading +x, the turn rate decaying (persist) with
## random kicks (wander, growing × (1 + wander_grow × t) along it), a kink now and then (chance
## kink_chance × (0.5 + t) a step, kink radians), the heading eased back to +x (straighten: lower
## wanders into worms). Each frame it's rotated and scaled so it runs from the globe to the crossing.
@export_range(4, 400) var steps: int = 70
@export_range(0, 0.5, 0.005) var wander: float = 0.03
@export_range(0, 5, 0.05) var wander_grow: float = 1.2
@export_range(0, 0.99, 0.01) var persist: float = 0.75
@export_range(0, 1, 0.01) var kink_chance: float = 0.10
@export var kink: Vector2 = Vector2(0.12, 0.35)
@export_range(0, 1, 0.01) var straighten: float = 0.06
## How long a root is taken to be on screen (px) when its rings and shape keys are laid out: the
## real length changes as you fly, the rings and shapes stretch with it.
@export_range(100, 4000, 10) var nominal_reach: float = 800.0

@export_group("Toward the core")
## Where on the globe the roots start: within this share of its radius from its middle.
@export_range(0, 1.5, 0.01) var root_area: float = 0.55
## The root end fades out into the globe from this share of the root depth on (1: no fade).
@export_range(0, 1, 0.01) var root_fade: float = 0.6
## A tendril fades in and out by how far its crossing is from the camera round the loop (share of
## the area's size, the farther axis): full up to .x, gone at .y. So new ones fade in as you fly.
@export var loop_fade: Vector2 = Vector2(0.28, 0.46)

@export_group("Front")
## Past the play layer a tendril carries on this many shape steps (key_len each, a pick between),
## its depth rising to a pick in front_depth (in front of the player, never past the camera). The
## last step is a warp tear (PC8).
@export var front_keys: Vector2i = Vector2i(3, 5)
@export var front_depth: Vector2 = Vector2(80, 700)
## Its heading wanders a little (turn × front_persist + noise front_wander radians every front_step
## world px) and it keeps growing (up to front_grow more at the end).
@export_range(0, 0.99, 0.01) var front_persist: float = 0.8
## ...and is eased back toward where it started (stops it curling into loops).
@export_range(0, 1, 0.01) var front_straighten: float = 0.08
@export_range(0, 0.5, 0.005) var front_wander: float = 0.05
@export_range(2, 100, 1) var front_step: float = 12.0
@export_range(0, 2, 0.01) var front_grow: float = 0.35

@export_group("Cross-sections")
## Chris's shapes (content/core/shapes.tres): calm ones behind the plane, varied ones past it.
## Empty: circles.
@export var shapes: TendrilShapesDef
## A new shape every key_len px along the tube (behind the plane counted at nominal_reach, past it
## in world px), each turned by up to ± twist radians; between keys they blend.
@export_range(20, 2000, 1) var key_len: float = 260.0
@export_range(0, 3.2, 0.01) var twist: float = 0.35
## The heading the shapes turn with is smoothed over ± this many screen px of the tube.
@export_range(0, 400, 1) var heading_span: float = 60.0

@export_group("The plane")
## Behind the plane (the play layer) calm and see-through, past it bold and varied: the switch runs
## over these depths (smoothstep).
@export_range(-5000, 0, 10) var plane_from: float = -500.0
@export_range(0, 2000, 10) var plane_to: float = 150.0

@export_group("Contours")
## The height field: every ring adds a dome; height = depth (root 0, the plane depth_span) + the
## dome (radius in screen px × dome). Lines every contour_step.
@export_range(1, 200, 0.5) var contour_step: float = 12.0
@export_range(0, 5000, 10) var depth_span: float = 500.0
@export_range(0.05, 2, 0.01) var dome: float = 1.0
## Rings along the tube: one every ring_spacing × the radius (at least min_spacing screen px). The
## dome between two rings is swept along the segment joining them, so they can be far apart.
@export_range(0.05, 4, 0.01) var ring_spacing: float = 1.0
@export_range(1, 60, 0.5) var min_spacing: float = 12.0

@export_group("Look")
## Behind the plane: body opacity, line and outline widths (screen px).
@export_range(0, 1, 0.01) var body_behind: float = 0.10
@export_range(0, 10, 0.1) var line_behind: float = 1.1
@export_range(0, 20, 0.1) var outline_behind: float = 1.6
## Past it.
@export_range(0, 1, 0.01) var body_front: float = 0.62
@export_range(0, 10, 0.1) var line_front: float = 2.4
@export_range(0, 20, 0.1) var outline_front: float = 6.0
## How much darker the body is past the plane.
@export_range(0, 1, 0.01) var front_darken: float = 0.3
## The warm colours, each tendril starting at its own place along them.
@export var palette: PackedColorArray = PackedColorArray([Color("#e0287e"), Color("#e8323a"),
	Color("#ff7a2a"), Color("#ffc23a"), Color("#c4268f")])
## How fast the colours drift along the palette (whole palettes a minute; 0: still).
@export_range(0, 10, 0.01) var drift: float = 0.6
## The depth fade reaches the area's full haze at this depth (0: the root depth).
@export_range(-20000, 0, 10) var fade_depth: float = 0.0
## Depth bands for the draw order.
@export_range(20, 2000, 10) var band: float = 250.0

@export_group("Tear")
## The last step is a warp tear (PC8): 0 summit (its edge breaks into dots all round), 1 cut (the
## tube sliced open across, its sides keep their outline).
@export_range(0, 1) var tear_style: int = 0
## How big the tear is at the tip (share of the tube's radius): a teardrop on the summit, growing
## from nothing over the last tear_length of the last step; the contour lines fade out as they
## meet it.
@export_range(0.05, 1, 0.01) var tear_size: float = 0.75
@export_range(0.05, 1, 0.01) var tear_length: float = 0.35
## The band of halftone dots along its edge (screen px) and the dots' size.
@export_range(1, 200, 1) var tear_band: float = 14.0
@export_range(2, 40, 0.5) var tear_dot: float = 6.0
## The other side seen through it.
@export var tear_fog_a: Color = Color(0.07, 0.04, 0.16)
@export var tear_fog_b: Color = Color(0.36, 0.17, 0.46)

@export_group("Crossings")
## Where a tendril passes the play layer it's solid (PC3, PC9): its cross-section there. Crossings
## are kept this far apart edge to edge (round the loop) so there's always a way through; a tendril
## that won't fit after a few tries stays behind the plane.
@export_range(0, 2000, 10) var crossing_gap: float = 280.0
## Points round each crossing's shape.
@export_range(6, 64) var crossing_points: int = 32


## The palette colour at `t` (wraps; blends between neighbours).
func color_at(t: float) -> Color:
	if palette.is_empty():
		return Color.WHITE
	var n: int = palette.size()
	var f: float = fposmod(t, 1.0) * n
	var i: int = int(f) % n
	return palette[i].lerp(palette[(i + 1) % n], f - floorf(f))
