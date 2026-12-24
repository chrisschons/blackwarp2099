@tool
class_name EffectLayer
extends Resource
## One layer of an effect (port of the JS effect layers; see game/vfx/vfx.js). All start together,
## or `at` seconds in. Only the chosen kind's settings show. Numbers with a "plus" have a random part
## (base + up to plus); "scales" says which part an effect's `power` multiplies.

enum Kind { EMITTER, SHAPE, RIBBON, FEEL, SHADER }
enum Aim { DIR, FIXED, OUT, NORMAL, ALONG }
enum From { POINT, CIRCLE, LINE, BOX, POLYGON, OUTLINE }
enum Scales { NONE, PLUS, ALL }
enum Particle { CIRCLE, DRIP, SPLAT, SPRITE, STREAK, SHARD, GLINT, WISP }
enum Turn { ALONG, SPIN }
enum Shape { RING, DISC }

@export var kind: Kind = Kind.EMITTER:
	set(v):
		kind = v
		notify_property_list_changed()
## Starts this long after the effect does.
@export_range(0, 10, 0.01, "suffix:s") var at: float = 0.0
## A steady rate or a shader runs this long (a looping effect: until it's stopped).
@export_range(0, 30, 0.05, "suffix:s") var duration: float = 0.0
## Its own colour (otherwise the effect's / the caller's).
@export var has_color: bool = false
@export var color: Color = Color.WHITE
@export_range(0, 1, 0.01) var alpha: float = 1.0
## Over its life (0 to 1).
@export var alpha_over: Curve

@export_group("Emitter")
## Particles at once (the caller's `count` replaces it).
@export_range(0, 500, 1) var burst: int = 0
## How much of the caller's `count` this layer takes (embers: a few per spark burst). Fractions
## round at random, so 0.25 of 2 is one particle half the time.
@export_range(0, 4, 0.05) var count_share: float = 1.0
## Particles a second; with `rate_by_speed`, from `rate` at host speed `rate_range.x` to `rate_max`
## at `rate_range.y`.
@export_range(0, 1000, 1) var rate: float = 0.0
@export var rate_by_speed: bool = false:
	set(v):
		rate_by_speed = v
		notify_property_list_changed()
@export_range(0, 2000, 1) var rate_max: float = 0.0
@export var rate_range: Vector2 = Vector2(0, 600)
@export var from: From = From.POINT:
	set(v):
		from = v
		notify_property_list_changed()
@export_range(0, 1000, 1) var from_radius: float = 0.0
## Circle or polygon: only on its edge. Polygon: the shape is an AmbientEffect's Polygon2D (or the
## area's solids); its emitters only. Outline: the host's silhouette (HostOutline: an "Outline"
## Polygon2D child, else its sprites traced, else its own outline(), else a circle of `from_radius`).
@export var from_edge: bool = false
## Polygon edges: only those whose outward normal is within `edge_tolerance` of this (degrees: 0
## right, 90 down, -90 up; 180 tolerance: every edge).
@export_range(-180, 180, 1, "suffix:°") var edge_facing: float = 90.0
@export_range(0, 180, 1, "suffix:°") var edge_tolerance: float = 180.0
@export var from_size: Vector2 = Vector2.ZERO
## Aim: Dir (the caller's), Fixed (`angle`), Out (from a circle's middle), Normal (out of a polygon
## edge), Along (a polygon edge).
@export var aim: Aim = Aim.DIR
@export_range(-6.2832, 6.2832, 0.01) var angle: float = 0.0
## Spread round the aim (6.28: all round).
@export_range(0, 6.2832, 0.01) var arc: float = 6.2832
@export_range(0, 3000, 1) var speed: float = 0.0
@export_range(0, 3000, 1) var speed_plus: float = 0.0
@export var speed_scales: Scales = Scales.NONE
@export_range(0, 20, 0.01, "suffix:s") var life: float = 0.5
@export_range(0, 20, 0.01, "suffix:s") var life_plus: float = 0.0
## Curves run over this long instead of each particle's own life (0: its life).
@export_range(0, 20, 0.01, "suffix:s") var curves_over: float = 0.0
@export_range(0, 200, 0.1) var size: float = 2.0
@export_range(0, 200, 0.1) var size_plus: float = 0.0
@export var size_scales: Scales = Scales.NONE
@export var size_over: Curve
@export_range(0, 200, 0.5) var grow: float = 0.0
## Hangs still this long before it moves (a drip gathering), up to `hang_plus` more.
@export_range(0, 10, 0.05, "suffix:s") var hang: float = 0.0
@export_range(0, 10, 0.05, "suffix:s") var hang_plus: float = 0.0
@export_range(0, 30, 0.1) var drag: float = 0.0
@export_range(-3000, 3000, 10) var gravity: float = 0.0
@export var drift: Vector2 = Vector2.ZERO
## How much the area's wind moves it (0: sparks and shards; 0.3 drips; 1 dust and smoke), added
## like `drift`.
@export_range(0, 2, 0.05) var wind: float = 0.0
@export_range(0, 50, 0.5) var jitter: float = 0.0
## Drifts along a slowly changing field (smoke in moving air).
@export_range(0, 500, 1) var flow_strength: float = 0.0:
	set(v):
		flow_strength = v
		notify_property_list_changed()
@export_range(0, 0.1, 0.001) var flow_scale: float = 0.01
@export_range(0, 5, 0.05) var flow_speed: float = 0.0
## The flow's strength over its life (a smoke column curling where it breaks up at the top).
@export var flow_over: Curve
## Sways sideways (across its first way) as it goes: `wave_amplitude` px, more by `wave_grow` px a
## second of its age, `wave_frequency` times a second.
@export_range(0, 200, 0.5, "suffix:px") var wave_amplitude: float = 0.0:
	set(v):
		wave_amplitude = v
		notify_property_list_changed()
@export_range(0, 200, 0.5, "suffix:px/s") var wave_grow: float = 0.0:
	set(v):
		wave_grow = v
		notify_property_list_changed()
@export_range(0, 10, 0.05, "suffix:Hz") var wave_frequency: float = 0.5
## Colour over its life (otherwise `color` / the effect's). A ribbon: head (0) to tail (1).
@export var colors: Gradient
## How much the caller's colour tints `colors` (0: none; 1: white in the gradient becomes the
## caller's colour, ink stays ink).
@export_range(0, 1, 0.05) var tint: float = 0.0
@export var particle: Particle = Particle.CIRCLE:
	set(v):
		particle = v
		notify_property_list_changed()
## Drip: stretched along its way, fully at `drip_full_at` speed.
@export_range(0, 10, 0.1) var drip_stretch: float = 2.0
@export_range(1, 2000, 10) var drip_full_at: float = 300.0
## Splat: a jagged blob of `splat_points`, each dipping up to `splat_rough`.
@export_range(3, 24, 1) var splat_points: int = 7
@export_range(0, 1, 0.05) var splat_rough: float = 0.5
## Streak: a tapered stroke along its way, this many seconds of travel long (at least its size).
## Wisp: a soft, slightly curved teardrop drawn the same way (at least twice its size long).
## With `outline`, a longer, wider ink streak goes under it.
@export_range(0, 0.2, 0.001, "suffix:s") var streak: float = 0.03
## Keep a streak upright while its velocity controls its travel and length.
@export var streak_upright: bool = false
## Sprite: the picture. Shard: one of a few jagged ink-edged pieces baked at startup (Fx.SHARDS).
@export var texture: Texture2D
@export var turn: Turn = Turn.ALONG:
	set(v):
		turn = v
		notify_property_list_changed()
@export_range(0, 30, 0.5) var spin: float = 6.0
## Fading copies behind it.
@export_range(0, 10, 1) var ghosts: int = 0:
	set(v):
		ghosts = v
		notify_property_list_changed()
@export_range(0, 0.2, 0.001, "suffix:s") var ghost_gap: float = 0.03
@export_range(0, 10, 0.5) var outline: float = 0.0
## Lives only under water (bubbles): ends with a tiny ring where it reaches the surface.
@export var in_water: bool = false
## Hits the area's solids: keeps `bounce` of its speed off the surface and `1 - friction` along
## it; after `bounces` hits it stops where it is (and lives out its life).
@export var collide: bool = false:
	set(v):
		collide = v
		notify_property_list_changed()
@export_range(0, 1, 0.05) var bounce: float = 0.4
@export_range(0, 1, 0.05) var friction: float = 0.3
@export_range(0, 10, 1) var bounces: int = 1
## Settles: a colliding particle slower than this after a hit stops there (0: only when out of
## bounces), lies for `rest_time`, turns to ink, then goes.
@export_range(0, 500, 1) var rest_speed: float = 0.0
@export_range(0, 20, 0.05, "suffix:s") var rest_time: float = 0.0
## Played where a particle first hits a surface (along the surface's normal), at most
## `on_land_max` times per play of this effect.
@export var on_land: EffectDef:
	set(v):
		on_land = v
		notify_property_list_changed()
@export_range(0, 50, 1) var on_land_max: int = 4

@export_group("Shape")
@export var shape: Shape = Shape.RING
@export_range(0, 1000, 1) var radius: float = 40.0
@export var radius_over: Curve
@export_range(0, 100, 0.5) var width: float = 4.0
@export var width_over: Curve
## Squashes it top to bottom (0: round; 0.8: a flat ellipse, like a ring on a water surface).
@export_range(0, 0.95, 0.05) var flatten: float = 0.0
## Follows its host.
@export var follow: bool = false

@export_group("Ribbon")
## 0: one ribbon behind the host. More: this many tongues, each a point circling the host (or its
## outline) that drags its own ribbon; the points' trails stay in the world, so moving streams them.
@export_range(0, 16, 1) var tongues: int = 0
## How far out the tongues circle (or, with `orbit_outline`, how far past the outline).
@export_range(0, 400, 0.5, "suffix:px") var orbit_radius: float = 20.0
## Round the host's outline (HostOutline) instead of a circle.
@export var orbit_outline: bool = false
## Turns a second (negative: the other way); each tongue's speed differs a little.
@export_range(-5, 5, 0.05) var orbit_speed: float = 0.5
## How much each tongue's speed and distance wander (0: steady; 1: its distance swings by half the
## radius, its place by a quarter turn).
@export_range(0, 1, 0.05) var orbit_noise: float = 0.4
## A lighter core over the ribbon, this share of its width (0: none), in `core_color`.
@export_range(0, 1, 0.05) var core: float = 0.0
@export var core_color: Color = Color.WHITE

@export_group("Feel")
@export_range(0, 30, 0.5) var shake: float = 0.0
@export_range(0, 0.5, 0.005, "suffix:s") var hitstop: float = 0.0
## A quick camera zoom kick.
@export_range(0, 0.5, 0.005) var punch: float = 0.0
## Shake and punch × the effect's power.
@export var feel_scales: bool = false
## A screen flash (0: none).
@export_range(0, 2, 0.01, "suffix:s") var flash_time: float = 0.0
@export var flash_color: Color = Color.WHITE
@export_range(0, 1, 0.05) var flash_alpha: float = 0.6

@export_group("Shader")
## Over the whole screen for `duration` (otherwise over the effect's own drawing: T4.4).
@export var on_screen: bool = false
@export var shader: StringName = &""
@export var params: Dictionary = {}


func _validate_property(property: Dictionary) -> void:
	var groups: Dictionary = { "Emitter": Kind.EMITTER, "Shape": Kind.SHAPE, "Ribbon": Kind.RIBBON, "Feel": Kind.FEEL, "Shader": Kind.SHADER }
	var owner_group: String = ""
	if groups.has(property.name):
		owner_group = property.name
	else:
		for g: String in _members:
			if (_members[g] as Array).has(property.name):
				owner_group = g
	if owner_group == "":
		return
	var show: bool = kind == groups[owner_group] or (kind == Kind.RIBBON
		and property.name in ["width", "width_over", "Shape", "life", "colors", "drift"])
	if show and kind == Kind.EMITTER:
		show = _show_emitter_field(property.name)
	if not show:
		var is_group: bool = property.usage & (PROPERTY_USAGE_GROUP | PROPERTY_USAGE_SUBGROUP) != 0
		property.usage = PROPERTY_USAGE_NONE if is_group else property.usage & ~PROPERTY_USAGE_EDITOR


func _show_emitter_field(field: StringName) -> bool:
	match field:
		&"texture":
			return particle == Particle.SPRITE
		&"turn":
			return particle == Particle.SPRITE or particle == Particle.SHARD
		&"spin":
			return turn == Turn.SPIN and (particle == Particle.SPRITE or particle == Particle.SHARD)
		&"streak_upright":
			return particle == Particle.STREAK
		&"streak":
			return particle == Particle.STREAK or particle == Particle.WISP
		&"drip_stretch", &"drip_full_at":
			return particle == Particle.DRIP
		&"splat_points", &"splat_rough":
			return particle == Particle.SPLAT
		&"outline":
			return particle in [Particle.CIRCLE, Particle.DRIP, Particle.SPLAT, Particle.STREAK]
		&"from_size":
			return from == From.LINE or from == From.BOX
		&"from_radius", &"from_edge":
			return from in [From.CIRCLE, From.POLYGON, From.OUTLINE]
		&"edge_facing", &"edge_tolerance":
			return from == From.POLYGON or from == From.OUTLINE
		&"rate_max", &"rate_range":
			return rate_by_speed
		&"flow_scale", &"flow_speed", &"flow_over":
			return flow_strength > 0.0
		&"wave_frequency":
			return wave_amplitude > 0.0 or wave_grow > 0.0
		&"ghost_gap":
			return ghosts > 0
		&"bounce", &"friction", &"bounces", &"rest_speed", &"rest_time", &"on_land":
			return collide
		&"on_land_max":
			return collide and on_land != null
	return true


const _members: Dictionary = {
	"Emitter": ["burst", "count_share", "rate", "rate_by_speed", "rate_max", "rate_range", "from", "from_radius", "from_edge",
		"from_size", "edge_facing", "edge_tolerance", "aim", "angle", "arc", "speed", "speed_plus", "speed_scales", "life", "life_plus", "curves_over",
		"size", "size_plus", "size_scales", "size_over", "grow", "hang", "hang_plus", "drag", "gravity", "drift", "wind", "jitter", "flow_strength",
		"flow_scale", "flow_speed", "flow_over", "wave_amplitude", "wave_grow", "wave_frequency", "colors", "tint", "particle", "drip_stretch", "drip_full_at", "splat_points",
		"splat_rough", "streak", "streak_upright", "texture", "turn", "spin", "ghosts", "ghost_gap", "outline", "in_water", "collide", "bounce",
		"friction", "bounces", "rest_speed", "rest_time", "on_land", "on_land_max"],
	"Shape": ["shape", "radius", "radius_over", "width", "width_over", "follow"],
	"Ribbon": ["tongues", "orbit_radius", "orbit_outline", "orbit_speed", "orbit_noise", "core", "core_color"],
	"Feel": ["shake", "hitstop", "punch", "feel_scales", "flash_time", "flash_color", "flash_alpha"],
	"Shader": ["on_screen", "shader", "params"],
}
