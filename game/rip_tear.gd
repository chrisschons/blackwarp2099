class_name RipTear
extends Node2D
## A tear the Ripper leaves in the air (behaviours/specials/ripper.gd): a long slit onto the other
## side, open for `life` seconds, that hurts every enemy touching it. It lies along its own x axis,
## centred on the node. Drawn with fx/rip.gdshader. A child of Zones, so it goes with the area.
## (The big tears in areas are another thing: areas/pieces/tear.gd.)

const SHADER: Shader = preload("res://fx/rip.gdshader")
const GROUP: StringName = &"rip_tear"
## Rips open this fast, and closes over this long at the end of its life.
const OPEN_TIME: float = 0.09
const CLOSE_TIME: float = 0.4
## Hurts this often.
const TICK: float = 0.25
## Room round the slit for its ink edge and dots.
const MARGIN: float = 16.0
## With more open than this, the oldest closes.
const OPEN_MAX: int = 24

var length: float = 120.0
var width: float = 24.0
var life: float = 2.5
var dps: float = 2.0
var color: Color = Color.WHITE
var source: HitSource
var t: float = 0.0
var _tick: float = TICK
var _mat: ShaderMaterial


func _ready() -> void:
	add_to_group(AtmosphereDef.GLOW)  # (no night on it, like the areas' tears)
	add_to_group(GROUP)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter(&"rect_size", _box().size)
	_mat.set_shader_parameter(&"slit", Vector2(length, width))
	_mat.set_shader_parameter(&"rim_color", color)
	_mat.set_shader_parameter(&"seed", randf() * 100.0)
	material = _mat
	_look()
	var open: Array[RipTear] = []
	for n: Node in get_tree().get_nodes_in_group(GROUP):
		var r: RipTear = n as RipTear
		if r.t < r.life - CLOSE_TIME:
			open.append(r)
	if open.size() > OPEN_MAX:
		open.sort_custom(func(a: RipTear, b: RipTear) -> bool: return a.t > b.t)
		open[0].close()


## Start closing now.
func close() -> void:
	life = minf(life, t + CLOSE_TIME)


func _physics_process(delta: float) -> void:
	var combat: Combat = Combat.current
	if combat == null or Combat.frozen():
		return
	t += delta
	if t >= life:
		queue_free()
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick += TICK
		for e: Enemy in _touching(combat):
			combat.damage_enemy(e, dps * TICK * Combat.damage_scale(), Vector2.ZERO, 0.0, 0.0, 0.0, true, source)
			combat.fx.sparks(e.position, color, 2, 0.4)
	_look()


## The cut that makes it: hits everything along it once.
func cut(combat: Combat, damage: float, knock: float, by: HitSource) -> void:
	var along: Vector2 = Vector2.from_angle(rotation)
	for e: Enemy in _touching(combat):
		combat.damage_enemy(e, damage * Combat.damage_scale(), along, knock, 1.0, 0.0, false, by)
	combat.fx.sparks(position + along * length * 0.4, color, 4, 0.7)


func _touching(combat: Combat) -> Array[Enemy]:
	var half: Vector2 = Vector2.from_angle(rotation) * length * 0.5
	return combat.enemies.filter(func(e: Enemy) -> bool:
		return e.alive() and touches(position - half, position + half, width * 0.5, e))


## Is any part of `e` within `reach` of the line from a to b?
static func touches(a: Vector2, b: Vector2, reach: float, e: Enemy) -> bool:
	if e.touches(Geometry2D.get_closest_point_to_segment(e.position, a, b), reach):
		return true
	for i: int in e.parts.size():
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(e.parts[i], a, b)
		if q.distance_to(e.parts[i]) <= reach + e.part_radius[i]:
			return true
	return false


## How wide open it is (0 to 1), `at` seconds in.
static func open_at(at: float, life_: float) -> float:
	return minf(clampf(at / OPEN_TIME, 0.0, 1.0), smoothstep(0.0, 1.0, (life_ - at) / CLOSE_TIME))


func _look() -> void:
	_mat.set_shader_parameter(&"open", open_at(t, life))
	_mat.set_shader_parameter(&"flash", maxf(0.0, 1.0 - t / 0.16))


func _box() -> Rect2:
	var s: Vector2 = Vector2(length, width) + Vector2.ONE * MARGIN * 2.0
	return Rect2(-s * 0.5, s)


func _draw() -> void:
	draw_texture_rect(Tear._white(), _box(), false)
