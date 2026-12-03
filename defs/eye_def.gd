@tool
class_name EyeDef
extends Resource
## An eyeball's look and manner (plans/eyeballs.md EY1; game/eye.gd, fx/eye_white.gdshader,
## fx/eye_iris.gdshader): the white, a coloured iris (Chris's greyscale art through a ramp), a
## pupil that contracts, a highlight that stays put, and how it looks at you.
## Sizes in the white's space are shares of `radius` (1: the white's edge).

@export_group("Body")
## The white's radius (px).
@export_range(4, 600, 1, "suffix:px") var radius: float = 48.0
@export var white_color: Color = Color("#f2ede2")
## Soft shading toward the edge (0 flat, 1 strong), so it reads as a ball.
@export_range(0, 1, 0.01) var rim: float = 0.45
## The shading's colour (mixed in at the edge by `rim`).
@export var rim_color: Color = Color("#7d7590")
## The ink outline's width (px; 0 off).
@export_range(0, 20, 0.5, "suffix:px") var outline: float = 3.0
@export var outline_color: Color = Fx.INK
## Black ink around the outside of the eye, in pixels. Zero turns it off.
@export_range(0, 90, 0.5, "suffix:px") var ink_border: float = 0.0:
	set(v):
		ink_border = v
		notify_property_list_changed()
## Seconds between drops peeling away from the border.
@export_range(0.25, 4, 0.05, "suffix:s") var ink_shed_interval: float = 0.75

@export_group("Iris")
## Chris's retina: greyscale PNG, square, centred, transparent outside the iris, no pupil drawn.
## null: a procedural placeholder (streaks from noise).
@export var iris_texture: Texture2D
## The iris's radius as a share of the white's.
@export_range(0.1, 0.95, 0.01) var iris_size: float = 0.5
## The art's black becomes iris_dark, its white iris_light.
@export var iris_dark: Color = Color("#1c3550")
@export var iris_light: Color = Color("#7fb7d6")
## Overrides the two colours (0 → black of the art, 1 → white) for 3+ tones.
@export var iris_ramp: GradientTexture1D

@export_group("Pupil")
## Sizes as shares of the iris's radius. base: at rest; focus: with the player right on it (it
## shrinks toward this as you come within `sight`); hit: snapped to on a hit, then relaxes;
## tell: while winding up an attack.
@export_range(0, 1, 0.01) var pupil_base: float = 0.42
@export_range(0, 1, 0.01) var pupil_focus: float = 0.2
@export_range(0, 1, 0.01) var pupil_hit: float = 0.08
@export_range(0, 1, 0.01) var pupil_tell: float = 0.7
## How fast the pupil follows (spring rate, 1/s).
@export_range(0.5, 40, 0.1) var pupil_speed: float = 6.0
## How long a hit's pull lasts (s, to fade by about two thirds).
@export_range(0.05, 3, 0.05, "suffix:s") var pupil_hit_time: float = 0.5
@export var pupil_color: Color = Fx.INK
## Inside stroke on the pupil silhouette, in eye pixels. Zero turns it off.
@export_range(0, 60, 0.5, "suffix:px", "or_greater") var pupil_outline: float = 0.0:
	set(v):
		pupil_outline = v
		notify_property_list_changed()
@export var pupil_outline_color: Color = Color("#f2ede2")
## Round, or a cat's slit: a vertical lens slit_length tall (share of the iris's radius), opening
## wider as the pupil grows and closing to a thin line as it tightens.
enum PupilShape { ROUND, SLIT }
@export var pupil_shape: PupilShape = PupilShape.ROUND:
	set(v):
		pupil_shape = v
		notify_property_list_changed()
@export_range(0.2, 1, 0.01) var slit_length: float = 0.85

@export_group("Highlight")
## The wet dot, fixed in the white's space (it doesn't move with the iris).
@export var highlight_at: Vector2 = Vector2(-0.34, -0.38)
@export_range(0, 0.5, 0.005) var highlight_size: float = 0.13
@export var highlight_color: Color = Color(1, 1, 1, 0.95)
## A second smaller dot (0 off), where.
@export_range(0, 0.5, 0.005) var highlight2_size: float = 0.05
@export var highlight2_at: Vector2 = Vector2(-0.14, -0.2)

@export_group("Look")
## How far it sees you (px from its centre).
@export_range(0, 4000, 10, "suffix:px") var sight: float = 700.0
## How far the iris may roll: a share of (white radius − iris radius).
@export_range(0, 1, 0.01) var look_reach: float = 0.9
## How fast the iris follows (spring rate, 1/s; damped).
@export_range(0.5, 40, 0.1) var look_speed: float = 7.0
## How much the iris flattens along the look direction at the edge (foreshortening; 0 none).
@export_range(0, 0.9, 0.01) var squash: float = 0.0
## Twitches: about every this many seconds (0 off), up to this far (share of the roll).
@export_range(0, 20, 0.1, "suffix:s") var saccade_every: float = 2.5
@export_range(0, 1, 0.01) var saccade_size: float = 0.25
## Out of sight: wander slowly instead of drifting back to the middle.
@export var idle_wander: bool = false
## Shy (decor, plans/eyeballs.md EY3): if you stay within shy_near for shy_after seconds, the pupil
## shrinks to a pinprick and it looks away until you back off.
@export var shy: bool = false
@export_range(0, 2000, 5, "suffix:px") var shy_near: float = 140.0
@export_range(0, 20, 0.1, "suffix:s") var shy_after: float = 1.5

@export_group("Pattern")
## Something on the white (EY2): none, an image, red veins from the rim, the house halftone print
## shaded by the rim, a slow marbled swirl, a field of stars (a window onto somewhere else), or
## topographic contour lines.
enum PatternMode { NONE, TEXTURE, VEINS, HALFTONE, NOISE, STARS, TOPO }
## Where the pattern lives: on the ball (bends round it and turns with the look), fixed to the
## world (the eye is a window onto it), or fixed to the screen.
enum PatternSpace { EYE, WORLD, SCREEN }
@export var pattern_mode: PatternMode = PatternMode.NONE:
	set(v):
		pattern_mode = v
		notify_property_list_changed()
@export var pattern_space: PatternSpace = PatternSpace.EYE:
	set(v):
		pattern_space = v
		notify_property_list_changed()
## TEXTURE: any image (tiles), multiplied by pattern_color (its alpha: how strong).
@export var pattern_texture: Texture2D
## The pattern's colour (veins: the vein red; halftone: the dots; noise: the swirl's dark; stars:
## the sky behind them). Its alpha is how strongly it shows.
@export var pattern_color: Color = Color(0.72, 0.08, 0.1, 0.9)
## One tile, dot spacing or swirl, in px.
@export_range(1, 1000, 0.5, "suffix:px") var pattern_scale: float = 24.0
## Drift (px/s) and spin (radians/s).
@export var pattern_scroll: Vector2 = Vector2.ZERO
@export_range(-5, 5, 0.01) var pattern_spin: float = 0.0
## VEINS: how far in from the rim they reach (0–1) and how many.
@export_range(0, 1, 0.01) var veins_amount: float = 0.45
@export_range(2, 40, 1) var veins_count: int = 11
## EYE space: how much the pattern shifts with the iris (1: painted on the ball).
@export_range(0, 1, 0.01) var pattern_follows_look: float = 1.0
## NOISE (the marble): soft bands, halftone dots (marble_dot px apart, bigger where it's darker),
## two-tone (a hard cut at marble_threshold: just the white and pattern_color), or lines (contour
## lines of the swirl, marble_lines per swirl step, marble_line_width of the eye's px wide).
enum MarbleStyle { SOFT, HALFTONE, TWO_TONE, LINES }
## TOPO: contour lines of a smooth height field, like a map. topo_lines: how many across its
## height; widths in the eye's own px (they zoom with it). Weight: Even (all topo_width), Thin to thick (low lines topo_width, the
## peaks topo_width_max), Random (each line its own width between them, swelling and thinning
## along it). topo_index: every Nth line at topo_width_max, like a map's index contours (0 off).
## topo_drift: how fast the land slides (tiles/s).
enum TopoWeight { EVEN, THIN_TO_THICK, RANDOM }
@export_range(2, 60, 0.5) var topo_lines: float = 14.0
@export_range(0.5, 10, 0.1, "suffix:px") var topo_width: float = 1.2
@export_range(0.5, 12, 0.1, "suffix:px") var topo_width_max: float = 3.5
@export var topo_weight: TopoWeight = TopoWeight.EVEN:
	set(v):
		topo_weight = v
		notify_property_list_changed()
@export_range(0, 12, 1) var topo_index: int = 0:
	set(v):
		topo_index = v
		notify_property_list_changed()
@export_range(0, 1, 0.005) var topo_drift: float = 0.02
@export var marble_style: MarbleStyle = MarbleStyle.SOFT:
	set(v):
		marble_style = v
		notify_property_list_changed()
@export_range(0, 1, 0.01) var marble_threshold: float = 0.5
@export_range(2, 40, 0.5, "suffix:px") var marble_dot: float = 6.0
@export_range(1, 30, 0.5) var marble_lines: float = 6.0
@export_range(0.5, 10, 0.25, "suffix:px") var marble_line_width: float = 1.5

@export_group("Death")
## EY4: the X that pops in over the white (x.svg; null: two ink strokes), its colour.
@export var x_texture: Texture2D
@export var x_color: Color = Fx.INK
## The X: pops in over x_time (1.4 → 1 scale); then a growing shake (px) for death_shake_time;
## then it burns away over dissolve_time (a bright rim of dissolve_color; dissolve_scale: the
## burn's grain, shares of the radius).
@export_range(0.05, 2, 0.01, "suffix:s") var x_time: float = 0.2
@export_range(0, 60, 0.5, "suffix:px") var death_shake: float = 6.0
@export_range(0, 5, 0.05, "suffix:s") var death_shake_time: float = 0.5
@export_range(0.05, 5, 0.05, "suffix:s") var dissolve_time: float = 0.5
@export var dissolve_color: Color = Color(1.0, 0.83, 0.28)
@export_range(0.05, 3, 0.01) var dissolve_scale: float = 0.35
@export_range(0, 0.5, 0.01) var dissolve_edge: float = 0.08
## The camera shake as it starts to go, and the ink burst at the end (drops).
@export_range(0, 40, 0.5) var death_camera_shake: float = 4.0
@export_range(0, 80, 1) var death_ink: int = 18

@export_group("Boss")
## EY5: several irises (blob retinas), each with its own pupil, all in one white. Empty: one iris
## from the Iris group. They're lost in this order.
@export var irises: Array[EyeIris] = []:
	set(v):
		irises = v
		notify_property_list_changed()
## The hp fractions where each retina is lost, in order (missing: evenly spaced; the last always
## goes at 0, the death). 4 retinas, empty: 0.75, 0.5, 0.25, 0.
@export var thresholds: PackedFloat32Array = PackedFloat32Array()
## The ones left spring to new, evenly spread spots when one is lost.
@export var respread: bool = true
## The least time between two retinas popping (a big hit across two thresholds pops one, then
## the other).
@export_range(0, 2, 0.01, "suffix:s") var pop_gap: float = 0.35
## The retinas turn round the middle at this (radians/s; negative: the other way).
@export_range(-5, 5, 0.01) var orbit_speed: float = 0.5
## They drift in and out from the middle by this share of where they sit (each a little out of
## step with the next, at breathe_speed radians/s), so they meld together and part again.
@export_range(0, 1, 0.01) var breathe: float = 0.2
@export_range(0, 10, 0.01) var breathe_speed: float = 0.9
## Roaming: each retina wanders its own random path round the whole white instead of keeping to
## its spot, so they cross over each other (0 off: they keep to their spots; 1 fully free). The
## orbit and breathe still move the spots underneath. roam_speed: how fast they wander.
@export_range(0, 1, 0.01) var roam: float = 0.0
@export_range(0, 3, 0.01) var roam_speed: float = 0.35
## The ring the retinas spread on (share of the radius) when respread.
@export_range(0, 0.9, 0.01) var spread_ring: float = 0.42
## Per-retina streaks or marble, or one marble pattern in eye space across the combined shape.
enum RetinaFill { STREAKS, MARBLE, SHARED_MARBLE }
@export var retina_fill: RetinaFill = RetinaFill.STREAKS:
	set(v):
		retina_fill = v
		notify_property_list_changed()
@export var retina_marble: MarbleStyle = MarbleStyle.SOFT:
	set(v):
		retina_marble = v
		notify_property_list_changed()
@export_range(1, 1000, 0.5, "suffix:px") var retina_scale: float = 40.0
## The shared pattern's ink and base colors.
@export var retina_shared_dark: Color = Color("#3a0d10")
@export var retina_shared_light: Color = Color("#e0823a")
## Inside stroke on the combined boss iris silhouette, in eye pixels. Zero turns it off.
@export_range(0, 60, 0.5, "suffix:px", "or_greater") var retina_outline: float = 0.0:
	set(v):
		retina_outline = v
		notify_property_list_changed()
@export var retina_outline_color: Color = Fx.INK


## The white at distance r (shares of the radius) with no pattern: white_color shaded toward
## rim_color by rim × r³ (fx/eye_white.gdshader, part 0, before the outline and light).
func white_at(r: float) -> Color:
	return white_color.lerp(rim_color, rim * pow(clampf(r, 0.0, 1.0), 3.0))


## Where on the pattern a point of the white samples (fx/eye_white.gdshader's pattern_uv, before
## scroll and spin), in pattern tiles. local: px from the eye's middle (its own space); xform: its
## global transform (WORLD); screen: the point on screen in px (SCREEN); look: the iris's offset in
## shares of the radius (EYE).
func pattern_coord(local: Vector2, xform: Transform2D, screen: Vector2, look: Vector2) -> Vector2:
	match pattern_space:
		PatternSpace.WORLD:
			return (xform * local) / pattern_scale
		PatternSpace.SCREEN:
			return screen / pattern_scale
	var p: Vector2 = local / radius
	return (sphere(p) - look * pattern_follows_look * 1.2) * radius / pattern_scale


## A point on the white (shares of the radius) to where it sits on the ball's surface, unrolled:
## the same near the middle, stretched toward the rim, so a pattern bends round it.
static func sphere(p: Vector2) -> Vector2:
	var r: float = minf(p.length(), 0.999)
	if r < 0.0001:
		return p
	return p / p.length() * asin(r) / (PI * 0.5) * 1.5


func _validate_property(property: Dictionary) -> void:
	var show: bool = true
	match property.name:
		&"ink_shed_interval":
			show = ink_border > 0.0
		&"slit_length":
			show = pupil_shape == PupilShape.SLIT
		&"pattern_color":
			show = pattern_mode != PatternMode.NONE
		&"pattern_space", &"pattern_scale", &"pattern_scroll", &"pattern_spin":
			show = pattern_mode != PatternMode.NONE and pattern_mode != PatternMode.VEINS
		&"pattern_follows_look":
			show = pattern_mode == PatternMode.VEINS \
				or (pattern_mode != PatternMode.NONE and pattern_space == PatternSpace.EYE)
		&"pattern_texture":
			show = pattern_mode == PatternMode.TEXTURE
		&"veins_amount", &"veins_count":
			show = pattern_mode == PatternMode.VEINS
		&"topo_lines", &"topo_width", &"topo_weight", &"topo_index", &"topo_drift":
			show = pattern_mode == PatternMode.TOPO
		&"topo_width_max":
			show = pattern_mode == PatternMode.TOPO and (topo_weight != TopoWeight.EVEN or topo_index > 0)
		&"marble_style":
			show = pattern_mode == PatternMode.NOISE
		&"marble_threshold":
			show = _uses_marble_style(MarbleStyle.TWO_TONE)
		&"marble_dot":
			show = _uses_marble_style(MarbleStyle.HALFTONE)
		&"marble_lines", &"marble_line_width":
			show = _uses_marble_style(MarbleStyle.LINES)
		&"thresholds", &"respread", &"pop_gap", &"orbit_speed", &"breathe", &"breathe_speed", \
				&"roam", &"roam_speed", &"spread_ring", &"retina_fill":
			show = not irises.is_empty()
		&"retina_outline":
			show = not irises.is_empty()
		&"retina_outline_color":
			show = not irises.is_empty() and retina_outline > 0.0
		&"pupil_outline_color":
			show = pupil_outline > 0.0
		&"retina_marble", &"retina_scale":
			show = not irises.is_empty() and retina_fill != RetinaFill.STREAKS
		&"retina_shared_dark", &"retina_shared_light":
			show = not irises.is_empty() and retina_fill == RetinaFill.SHARED_MARBLE
	if not show:
		property.usage &= ~PROPERTY_USAGE_EDITOR


func _uses_marble_style(style: MarbleStyle) -> bool:
	return (pattern_mode == PatternMode.NOISE and marble_style == style) \
		or (not irises.is_empty() and retina_fill != RetinaFill.STREAKS and retina_marble == style)



func _set(property: StringName, value: Variant) -> bool:
	# Migrate saved boss-only pupil outlines to the common Pupil controls.
	match property:
		&"retina_pupil_outline":
			if value is float or value is int:
				pupil_outline = float(value)
		&"retina_pupil_outline_color":
			if value is Color:
				pupil_outline_color = value
		_:
			return false
	return true
