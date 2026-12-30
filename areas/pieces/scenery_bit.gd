@tool
class_name SceneryBit
extends Node2D
## One scenery bit: a fern, an icicle, a rib (SceneryBitDef). Its root is at the node's position. Shows its
## picture, or a placeholder till there is one. SceneryEdge grows many of these along terrain; put one
## down by hand by adding this node and picking a `def`. It bends in the wind, when you brush past, and in
## a blast (`sway` on the def).

## z against the terrain it's on (as TerrainPiece: Front is over the player).
const Z: Dictionary = { SceneryPlan.Row.BEHIND: -5, SceneryPlan.Row.ON: 1, SceneryPlan.Row.FRONT: 120 }
## How far round you things bend (px), and how hard.
const REACH: float = 46.0
const PUSH: float = 0.055
## The most it bends (radians of skew).
const BEND: float = 0.75
const SPRING: float = 46.0
const DAMPING: float = 5.5

@export var def: SceneryBitDef:
	set(v):
		def = v
		queue_redraw()
## Which version: of your pictures, or of the placeholder.
@export var version: int = 0:
	set(v):
		version = v
		queue_redraw()
@export var mirrored: bool = false:
	set(v):
		mirrored = v
		queue_redraw()
@export var row: SceneryPlan.Row = SceneryPlan.Row.ON:
	set(v):
		row = v
		z_index = Z[v]
## Its layer isn't the one you fly in: only the wind moves it.
var far: bool = false

var _bend: float = 0.0
var _speed: float = 0.0
var _phase: float = 0.0


func _ready() -> void:
	z_index = Z[row]
	_phase = fposmod(position.x * 0.013 + position.y * 0.007, TAU)
	if Engine.is_editor_hint() or get_parent() is SceneryEdge or def == null or def.sway <= 0.0:
		set_process(false)  # (an edge moves its own)


func _draw() -> void:
	if def == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0 if mirrored else 1.0, 1.0))
	var pics: Array[Texture2D] = def.pictures()
	if pics.is_empty():
		draw_mesh(def.placeholder(version), null)
		return
	var pic: Texture2D = pics[posmod(version, pics.size())]
	draw_texture_rect(pic, picture_rect(pic.get_size(), def.size.y, def.hangs()), false)


## Where a picture goes: `height` high, its bottom edge (or top edge, hanging) at the root.
static func picture_rect(pic: Vector2, height: float, hangs: bool) -> Rect2:
	var s: Vector2 = pic * height / maxf(1.0, pic.y)
	return Rect2(Vector2(-s.x * 0.5, 0.0 if hangs else -s.y), s)


## The box it takes up (its own space).
func box() -> Rect2:
	return picture_rect(def.size, def.size.y, def.hangs())


func _process(delta: float) -> void:
	var a: Area = Area.current(self)
	if a == null or Combat.current == null or Combat.frozen():
		return
	var p: Player = Combat.current.player
	step(delta, Area.wind_from(a.wind(), global_position, Area.wind_clock()).x if not a.wind().is_empty() else 0.0,
		Area.wind_clock(), p.global_position, p.velocity)


## One step of bending: `wind` (px/s sideways), and you at `who` moving at `moving`.
func step(delta: float, wind: float, t: float, who: Vector2, moving: Vector2) -> void:
	var flex: float = def.sway
	if not far:
		var tall: float = def.size.y * scale.y
		var root: Vector2 = global_position
		var tip: Vector2 = root + (Vector2.DOWN if def.hangs() else Vector2.UP).rotated(global_rotation) * tall
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(who, root, tip)
		var d: float = near.distance_to(who)
		if d < REACH:
			_speed += along(moving) * PUSH * (1.0 - d / REACH) * flex * delta * 10.0
	var rest: float = clampf(wind * 0.0012, -0.35, 0.35) * flex + sin(t * 1.3 + _phase) * 0.035 * flex
	_speed += ((rest - _bend) * SPRING - _speed * DAMPING) * delta
	_bend = clampf(_bend + _speed * delta, -BEND, BEND)
	skew = _bend if def.hangs() == (scale.y > 0.0) else -_bend


## A push going `v`, across the way it stands (what bends it to its right).
func along(v: Vector2) -> float:
	return v.rotated(-global_rotation).x


## A blast at `p`: it whips away and swings back.
func whip(p: Vector2, radius: float) -> void:
	var to: Vector2 = global_position - p
	var reach: float = radius * 2.0 + 60.0
	if far or def.sway <= 0.0 or to.length() > reach:
		return
	_speed += signf(along(to) + 0.01) * 9.0 * (1.0 - to.length() / reach) * def.sway
