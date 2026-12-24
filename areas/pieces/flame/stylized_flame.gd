@tool
extends Node2D
## The origin is the bottom center of the flame.

const FIRE_MATERIAL: ShaderMaterial = preload("res://tools/particles/stylized_flame_orange.tres")
const GUST_EMBERS: EffectDef = preload("res://content/effects/flame-gust.tres")
const GUST_SPARKS: EffectDef = preload("res://content/effects/flame-gust-sparks.tres")
const WIND_AT_FULL_BEND: float = 200.0
const GUST_REACH: float = 30.0
const GUST_PAST_CENTER: float = 14.0
const GUST_RECOVERY: float = 4.2
const GUST_RESPONSE: float = 10.0
const GUST_PADDING: Vector2 = Vector2(0.72, 0.42)

@export var flame_size: Vector2 = Vector2(180.0, 210.0):
	set(value):
		flame_size = value.abs().max(Vector2.ONE)
		_apply_look()
## Gradient stops run from the flame's outer edge (left) to its core (right).
@export var color_ramp: Gradient:
	set(value):
		color_ramp = value
		_apply_ramp()
## White shows the ramp colors directly. Black makes a solid ink silhouette.
@export var tint: Color = Color.WHITE:
	set(value):
		tint = value
		_apply_look()
@export_range(0.0, 3.0, 0.01, "or_greater") var speed: float = 1.0
## Shifts the start through the flame animation, in animation seconds.
@export_range(0.0, 10.0, 0.01, "or_greater", "suffix:s") var phase_offset: float = 0.0:
	set(value):
		phase_offset = value
		_apply_phase()
## Zero disables the area's wind for this flame.
@export_range(0.0, 3.0, 0.05, "or_greater") var wind_influence: float = 1.0


var _play_layer: bool = false
var _gust: Vector2 = Vector2.ZERO
var _gust_drive: Vector2 = Vector2.ZERO
var _previous_player: Vector2 = Vector2.INF
var _area: Area
var _material: ShaderMaterial
var _ramp_texture: GradientTexture1D
var _elapsed: float = 0.0
var _wind: float = 0.0
@onready var _flame: ColorRect = $Flame


func _ready() -> void:
	_area = Area.current(self)
	_play_layer = get_parent() is DepthLayer and (get_parent() as DepthLayer).depth == 0.0
	_material = FIRE_MATERIAL.duplicate() as ShaderMaterial
	var default_ramp: GradientTexture1D = FIRE_MATERIAL.get_shader_parameter("ramp")
	_ramp_texture = default_ramp.duplicate() as GradientTexture1D
	if color_ramp == null:
		color_ramp = default_ramp.gradient.duplicate() as Gradient
		color_ramp.resource_local_to_scene = true
	else:
		_apply_ramp()
	_flame.material = _material
	_apply_look()
	_apply_phase()
	set_process(not Engine.is_editor_hint())


func _process(delta: float) -> void:
	_elapsed += delta * speed
	_apply_phase()
	var target: float = 0.0
	if is_instance_valid(_area) and wind_influence > 0.0:
		var world_wind: Vector2 = Area.wind_from(_area.wind(), global_position, Area.wind_clock())
		var local_right: Vector2 = global_transform.x.normalized()
		target = clampf(world_wind.dot(local_right) * wind_influence / WIND_AT_FULL_BEND, -1.0, 1.0)
	_wind = lerpf(_wind, target, 1.0 - exp(-delta * 3.0)) if wind_influence > 0.0 else 0.0
	_update_gust(delta)
	_material.set_shader_parameter("wind", _wind)
	_material.set_shader_parameter("player_gust", Vector2(_gust.x, -_gust.y))


func _update_gust(delta: float) -> void:
	_gust = _gust.lerp(_gust_drive, 1.0 - exp(-delta * GUST_RESPONSE))
	_gust_drive *= exp(-delta * GUST_RECOVERY)
	var combat: Combat = Combat.current
	if not _play_layer or combat == null or not is_instance_valid(combat.player) or combat.player.dead:
		_previous_player = Vector2.INF
		return
	var player: Player = combat.player
	var point: Vector2 = player.global_position
	var previous: Vector2 = _previous_player
	_previous_player = point
	var power: float = smoothstep(Tune.speed * 0.90, Tune.speed * 1.45, player.velocity.length())
	if not previous.is_finite() or power <= 0.0:
		return
	var step: Vector2 = point - previous
	var distance: float = step.length()
	if distance <= 0.0 or distance > player.velocity.length() * delta + player.radius() * 2.0:
		return
	var direction: Vector2 = step / distance
	var center: Vector2 = to_global(Vector2(0.0, -flame_size.y * 0.45))
	var passed: float = (center - previous).dot(direction) + GUST_PAST_CENTER
	if passed <= 0.0 or passed > distance:
		return
	var crossing: Vector2 = previous + direction * passed
	var side_distance: float = absf((crossing - center).cross(direction))
	var reach: float = GUST_REACH + player.radius()
	var proximity: float = 1.0 - smoothstep(reach * 0.45, reach, side_distance)
	if proximity > 0.0:
		var local_direction: Vector2 = global_transform.affine_inverse().basis_xform(direction).normalized()
		var strength: float = power * proximity
		_gust_drive = local_direction * strength
		if is_instance_valid(combat.fx) and strength >= 0.18:
			var count: int = roundi(lerpf(2.0, 6.0, strength))
			combat.fx.play(GUST_EMBERS, {
				"at": to_global(Vector2(0.0, -flame_size.y * 0.58)),
				"dir": direction,
				"count": count,
			})
			combat.fx.play(GUST_SPARKS, {
				"at": to_global(Vector2(0.0, -flame_size.y * 0.10)),
				"dir": direction,
				"count": count,
			})


func _apply_look() -> void:
	if _material == null:
		return
	var padding: Vector2 = GUST_PADDING if _play_layer else Vector2.ZERO
	_flame.position = -flame_size * (Vector2(0.5, 1.0) + padding)
	_flame.size = flame_size * (Vector2.ONE + padding * Vector2(2.0, 1.0))
	_material.set_shader_parameter("gust_padding", padding)
	_material.set_shader_parameter("tint", tint)


func _apply_ramp() -> void:
	if _ramp_texture == null:
		return
	var default_ramp: GradientTexture1D = FIRE_MATERIAL.get_shader_parameter("ramp")
	_ramp_texture.gradient = color_ramp if color_ramp != null else default_ramp.gradient
	_material.set_shader_parameter("ramp", _ramp_texture)


func _apply_phase() -> void:
	if _material != null:
		_material.set_shader_parameter("elapsed", _elapsed + phase_offset)
