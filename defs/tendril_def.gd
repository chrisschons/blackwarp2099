@tool
class_name TendrilDef
extends Resource
## The planet core's tendrils (plans/planet-core.md PC2): fat see-through tubes with black outlines
## and contour rings, reaching from the far back (around the core) toward the camera. Some run out
## past the camera, some end in a knob with a few small lumps (the fingertip look). Read by CoreField.

@export_group("Shape")
@export_range(0, 120) var count: int = 24
## Radius at the play layer (world px), a random pick between these; it tapers toward the root.
@export var radius: Vector2 = Vector2(55, 130)
## The radius at the root as a share of the radius at the front end.
@export_range(0.05, 1, 0.01) var taper: float = 0.35
## The root's depth (around the core) and how much it varies (± share).
@export_range(-20000, -500, 10) var root_depth: float = -6000.0
@export_range(0, 0.5, 0.01) var root_spread: float = 0.12
## Tendrils that run out past the camera end at this depth (they're cut where they'd get bigger
## than max_scale on screen).
@export_range(0, 5000, 10) var front_depth: float = 1600.0
## How far a tendril reaches across the area from its root to its end (world px), a pick between.
@export var reach: Vector2 = Vector2(400, 1600)
## How much it bends (world px sideways at its middle control points).
@export_range(0, 4000, 10) var curl: float = 900.0
## Share ending in a knob (the rest run out past the camera)...
@export_range(0, 1, 0.01) var knob_share: float = 0.5
## ...and the share of the knobbed ones that stay behind the play layer.
@export_range(0, 1, 0.01) var behind_share: float = 0.3
## Small lumps on a knob (fingertips): how many (a pick between), their radius (share of the
## knob's) and length (in knob radii).
@export var lumps: Vector2i = Vector2i(1, 3)
@export_range(0.1, 1, 0.01) var lump_radius: float = 0.45
@export_range(0.5, 6, 0.1) var lump_length: float = 2.2
## The knob is this much fatter than the tube just before it.
@export_range(1, 2, 0.01) var knob_swell: float = 1.25

@export_group("Toward the core")
## The deep part of every tendril is drawn toward the globe on screen, so they all reach out of
## the core whichever way you fly: none at the play layer, all of it at the root (`pull`), rising
## with depth (`pull_power`: higher keeps more of the tube where it is in the world).
@export_range(0, 1, 0.01) var pull: float = 1.0
@export_range(0.2, 6, 0.05) var pull_power: float = 1.5
## The root end fades out into the globe from this share of the root depth on (1: no fade).
@export_range(0, 1, 0.01) var root_fade: float = 0.6
## Where on the globe the roots gather: within this share of its radius from its middle.
@export_range(0, 1.5, 0.01) var root_area: float = 0.55
## A tendril fades in and out by how far its play-layer end is from the camera round the loop
## (share of the area's size, the farther axis): full up to .x, gone at .y. So new ones fade in as
## you fly, and the copy it shows at can change while it's invisible.
@export var loop_fade: Vector2 = Vector2(0.28, 0.46)

@export_group("Crossings")
## Where a tendril passes through the play layer it's solid (PC3): the ellipse it cuts there. The
## generator keeps crossings this far apart edge to edge (round the loop), so there's always a way
## through; a tendril that won't fit after a few tries is pushed behind the play layer.
@export_range(0, 2000, 10) var crossing_gap: float = 280.0
## A tube lying nearly flat cuts a long thin ellipse: the generator retries tendrils whose cut is
## longer than this × its width, and any cut is capped to max_crossing_length long (half each way).
@export_range(1, 10, 0.1) var max_crossing_stretch: float = 3.0
@export_range(50, 3000, 10) var max_crossing_length: float = 700.0
## Points round each crossing's shape.
@export_range(6, 32) var crossing_points: int = 14

@export_group("Rings")
## Rings as plain circles (on for now; off: ellipses foreshortened by how much the tube points at
## the camera, and crossings cut to match).
@export var circles: bool = true
## Space between rings along the tube (world px, depth counted in world px the way the
## projection sees it).
@export_range(10, 600, 1) var ring_spacing: float = 85.0
## Rings bigger than this on screen (scale) aren't drawn: past the camera.
@export_range(1, 20, 0.1) var max_scale: float = 5.0

@export_group("Look")
## The body's outline and the rings' lines (screen px).
@export_range(0, 20, 0.1) var outline: float = 4.0
@export_range(0, 10, 0.1) var ring_width: float = 1.6
## The body's opacity.
@export_range(0, 1, 0.01) var body_alpha: float = 0.4
## The back half of each ring (behind the glass): its opacity (0: not drawn).
@export_range(0, 1, 0.01) var back_rings: float = 0.22
## The warm colours, each tendril starting at its own place along them.
@export var palette: PackedColorArray = PackedColorArray([Color("#e0287e"), Color("#e8323a"),
	Color("#ff7a2a"), Color("#ffc23a"), Color("#c4268f")])
## How fast the colours drift along the palette (whole palettes a minute; 0: still).
@export_range(0, 10, 0.01) var drift: float = 0.6
## The depth fade reaches the area's full haze at this depth (the root's by default: 0 uses
## root_depth). In front, the area's foreground fade as for layers.
@export_range(-20000, 0, 10) var fade_depth: float = 0.0
## Depth bands for the draw order (segments sort back to front by band).
@export_range(20, 2000, 10) var band: float = 250.0


## The palette colour at `t` (wraps; blends between neighbours).
func color_at(t: float) -> Color:
	if palette.is_empty():
		return Color.WHITE
	var n: int = palette.size()
	var f: float = fposmod(t, 1.0) * n
	var i: int = int(f) % n
	return palette[i].lerp(palette[(i + 1) % n], f - floorf(f))
