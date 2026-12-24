@tool
extends Node2D
## The origin is the base of the rising plume.

enum Style { OUTLINED, CORKSCREW, BILLOWY }

const SMOKE_SHADER: Shader = preload("res://fx/outlined_smoke.gdshader")
const PHASE_RATE: float = 1.9
const MAX_WIND_BEND: float = 0.7
const SIDE_PADDING: float = 0.9
const WIND_RESPONSE_SECONDS: float = 0.45
const BREAK_SECONDS: float = 0.10
const RECONNECT_SECONDS: float = 1.7
const MAX_BREAKS: int = 6

class SmokeBreak:
	var age: float = 0.0
	var phase: float
	var rise: float
	var offset_x: float
	var extent: Vector2
	var direction: float
	var through: bool
	var full_width_mix: float = 0.0

const PRESETS: Array[Dictionary] = [
	{"radius_range": Vector2(0.026, 0.163), "width_response": 0.58, "lobe_strength": 0.0,
		"curl_frequency": 9.0, "sway_scale": 1.0},
	{"radius_range": Vector2(0.038, 0.052), "width_response": 0.58, "lobe_strength": 0.0,
		"curl_frequency": 17.0, "sway_scale": 1.35},
	{"radius_range": Vector2(0.026, 0.175), "width_response": 0.30, "lobe_strength": 0.105,
		"curl_frequency": 9.0, "sway_scale": 1.0},
]

@export var style: Style = Style.OUTLINED:
	set(value):
		style = value
		_apply_settings()

@export_group("Plume")
@export var plume_size: Vector2 = Vector2(240.0, 210.0):
	set(value):
		plume_size = value.abs().max(Vector2.ONE)
		_apply_settings()
@export var smoke_color: Color = Color(0.70, 0.75, 0.79):
	set(value):
		smoke_color = value
		_apply_settings()
## Opacity of the smoke fill.
@export_range(0.0, 1.0, 0.01) var smoke_opacity: float = 1.0:
	set(value):
		smoke_opacity = value
		_apply_settings()
## Stroke thickness in world pixels. Zero hides the outline.
@export_range(0.0, 24.0, 0.1, "or_greater", "suffix:px") var outline_width: float = 2.2:
	set(value):
		outline_width = maxf(value, 0.0)
		_apply_settings()
@export var outline_color: Color = Color.BLACK:
	set(value):
		outline_color = value
		_apply_settings()
@export_range(0.0, 1.0, 0.01) var outline_opacity: float = 1.0:
	set(value):
		outline_opacity = value
		_apply_settings()
@export_group("Fade")
## Height of peak opacity, measured from the base (0) to the tip (1).
@export_range(0.0, 1.0, 0.01) var fade_center: float = 0.66:
	set(value):
		fade_center = value
		_apply_settings()
## How far below the center the fade-in extends, as a fraction of plume height.
@export_range(0.0, 1.0, 0.01) var fade_in: float = 0.0:
	set(value):
		fade_in = value
		_apply_settings()
## How far above the center the fade-out extends, as a fraction of plume height.
@export_range(0.0, 1.0, 0.01) var fade_out: float = 0.34:
	set(value):
		fade_out = value
		_apply_settings()

@export_group("Motion")
@export_range(0.0, 3.0, 0.05, "or_greater") var rise_speed: float = 1.0
@export_range(0.0, 1.65, 0.05) var sway: float = 1.0:
	set(value):
		sway = value
		_apply_settings()
@export_range(0.0, 1.0, 0.01) var width_variation: float = 0.45:
	set(value):
		width_variation = value
		_apply_settings()
## How much the area's wind bends the plume. Zero disables wind response.
@export_range(0.0, 3.0, 0.05, "or_greater") var wind_influence: float = 1.0
@export var phase_offset: float = 0.0:
	set(value):
		phase_offset = value
		_apply_settings()

var _play_layer: bool = false
var _previous_player: Vector2 = Vector2.INF
var _touching_smoke: bool = false
var _breaks: Array[SmokeBreak] = []
var _contact_break: SmokeBreak
var _break_geometry: PackedVector4Array = PackedVector4Array()
var _break_motion: PackedVector2Array = PackedVector2Array()
var _phase: float = 0.0
var _area: Area
var _wind_bend: float = 0.0
var _smoke_material: ShaderMaterial
@onready var _plume: ColorRect = $Plume


func _set(property: StringName, value: Variant) -> bool:
	if property == &"fade_start":
		# Older placements faded all the way from their fade start to the tip.
		fade_center = float(value)
		fade_out = 1.0 - fade_center
		return true
	return false


func _ready() -> void:
	_area = Area.current(self)
	_play_layer = get_parent() is DepthLayer and (get_parent() as DepthLayer).depth == 0.0
	_smoke_material = ShaderMaterial.new()
	_smoke_material.shader = SMOKE_SHADER
	_plume.material = _smoke_material
	_apply_settings()
	_break_geometry.resize(MAX_BREAKS)
	_break_motion.resize(MAX_BREAKS)
	set_process(not Engine.is_editor_hint())


func _process(delta: float) -> void:
	_phase += delta * PHASE_RATE * rise_speed
	_smoke_material.set_shader_parameter("phase", _phase + phase_offset)
	_update_wind(delta)
	if _play_layer:
		_update_break(delta)


func _update_break(delta: float) -> void:
	_track_crossing()
	if _breaks.is_empty():
		return
	var curl_frequency: float = PRESETS[style].curl_frequency
	for i: int in _breaks.size():
		var cut: SmokeBreak = _breaks[i]
		cut.age += delta
		var rise: float = cut.rise + (_phase - cut.phase) / curl_frequency
		var section: Vector2 = _smoke_section(clampf(rise, 0.0, 1.0))
		var opening: float = smoothstep(0.0, BREAK_SECONDS, cut.age)
		var closing: float = smoothstep(BREAK_SECONDS, RECONNECT_SECONDS, cut.age)
		var scale: float = opening * (1.0 - closing)
		if cut.through:
			cut.full_width_mix = move_toward(cut.full_width_mix, 1.0, delta / BREAK_SECONDS)
		var offset: float = cut.offset_x * (1.0 - cut.full_width_mix)
		var center: Vector2 = (Vector2(section.x + offset, -rise * plume_size.y)
			- _plume.position) / _plume.size
		var width: float = lerpf(cut.extent.x, maxf(cut.extent.x, section.y * 1.75),
			cut.full_width_mix)
		var extent: Vector2 = Vector2(width, cut.extent.y) / _plume.size
		_break_geometry[i] = Vector4(center.x, center.y, extent.x, extent.y)
		_break_motion[i] = Vector2(scale, cut.direction)
	_smoke_material.set_shader_parameter("break_geometry", _break_geometry)
	_smoke_material.set_shader_parameter("break_motion", _break_motion)
	_smoke_material.set_shader_parameter("break_count", _breaks.size())
	while not _breaks.is_empty() and _breaks[0].age >= RECONNECT_SECONDS:
		var expired: SmokeBreak = _breaks.pop_front()
		if _contact_break == expired:
			_contact_break = null
	if _breaks.is_empty():
		_smoke_material.set_shader_parameter("break_count", 0)


func _track_crossing() -> void:
	var combat: Combat = Combat.current
	if combat == null or not is_instance_valid(combat.player) or combat.player.dead:
		_previous_player = Vector2.INF
		_touching_smoke = false
		_contact_break = null
		return
	var player: Player = combat.player
	var point: Vector2 = to_local(player.global_position)
	var radius: Vector2 = Vector2(player.radius() / global_transform.x.length(),
		player.radius() / global_transform.y.length())
	var inside: bool = _relative_distance(point, radius.x) <= 1.0
	if not _touching_smoke or (_contact_break != null and not _contact_break.through):
		var contact: Vector2 = point
		var nearest: float = _relative_distance(point, radius.x)
		if _previous_player.is_finite():
			# Find the deepest point of a fast crossing, skipping teleports.
			var distance: float = point.distance_to(_previous_player)
			if distance > 0.0 and distance < plume_size.length() * 2.0:
				var steps: int = clampi(ceili(distance / maxf(radius.x * 0.4, 2.0)), 1, 32)
				for i: int in steps:
					var sample: Vector2 = _previous_player.lerp(point, float(i) / steps)
					var relative: float = _relative_distance(sample, radius.x)
					if relative < nearest:
						nearest = relative
						contact = sample
		if not _touching_smoke and nearest <= 1.0:
			_contact_break = _start_break(contact, radius, nearest <= 0.62)
		elif _contact_break != null and nearest <= 0.62:
			_contact_break.through = true
	if not inside:
		_contact_break = null
	_previous_player = point
	_touching_smoke = inside


func _start_break(contact: Vector2, player_radius: Vector2, through: bool) -> SmokeBreak:
	var cut: SmokeBreak = SmokeBreak.new()
	cut.phase = _phase
	cut.rise = -contact.y / plume_size.y
	var section: Vector2 = _smoke_section(cut.rise)
	var offset: float = contact.x - section.x
	cut.offset_x = move_toward(offset, 0.0, player_radius.x)
	cut.direction = -1.0 if offset < 0.0 else 1.0
	cut.extent = player_radius * Vector2(1.7, 1.12) + Vector2(12.0, 6.0)
	cut.through = through
	cut.full_width_mix = 1.0 if through else 0.0
	if _breaks.size() >= MAX_BREAKS:
		_breaks.pop_front()
	_breaks.append(cut)
	return cut


func _relative_distance(point: Vector2, player_radius: float) -> float:
	var rise: float = -point.y / plume_size.y
	if rise < 0.08 or rise > 0.91:
		return INF
	var section: Vector2 = _smoke_section(rise)
	return absf(point.x - section.x) / (section.y + player_radius)


## Center and half-width in local pixels, matching the shader at this height.
func _smoke_section(rise: float) -> Vector2:
	var preset: Dictionary = PRESETS[style]
	var wave: float = rise * float(preset.curl_frequency) - (_phase + phase_offset)
	var bend: float = sway * float(preset.sway_scale)
	var center: float = rise * 0.15 * bend + _wind_bend * rise * rise
	center += bend * rise * (0.092 * sin(wave) + 0.038 * sin(wave * 1.7 + 0.7))
	var radii: Vector2 = preset.radius_range
	var radius: float = lerpf(radii.x, radii.y, smoothstep(0.0, 0.76, rise))
	var lobes: float = pow(0.5 + 0.5 * sin(wave * 2.0 + 0.6), 1.5)
	radius += float(preset.lobe_strength) * smoothstep(0.03, 0.28, rise) * (lobes - 0.28)
	var swell: float = sin(wave * 1.7) * 0.7 + sin(wave * 2.8 + 0.8) * 0.3
	radius *= 1.0 + width_variation * float(preset.width_response) * swell
	return Vector2(center, radius) * plume_size.x


func _update_wind(delta: float) -> void:
	var target: float = 0.0
	if is_instance_valid(_area) and wind_influence > 0.0:
		var world_wind: Vector2 = Area.wind_from(_area.wind(), global_position, Area.wind_clock())
		var local_wind: Vector2 = global_transform.affine_inverse().basis_xform(world_wind)
		target = clampf(
			local_wind.x * wind_influence * WIND_RESPONSE_SECONDS / plume_size.x,
			-MAX_WIND_BEND, MAX_WIND_BEND
		)
	_wind_bend = lerpf(_wind_bend, target, 1.0 - exp(-delta * 3.0)) if wind_influence > 0.0 else 0.0
	_smoke_material.set_shader_parameter("wind_bend", _wind_bend)


func _apply_settings() -> void:
	if _smoke_material == null:
		return
	# At the base the shader centers the plume at UV.x = 0.43.
	_plume.position = -plume_size * Vector2(0.43 + SIDE_PADDING, 1.0)
	_plume.size = plume_size * Vector2(1.0 + 2.0 * SIDE_PADDING, 1.0)
	_smoke_material.set_shader_parameter("side_padding", SIDE_PADDING)
	var preset: Dictionary = PRESETS[style]
	for parameter: String in preset:
		_smoke_material.set_shader_parameter(parameter, preset[parameter])
	var tint := Color(smoke_color, smoke_color.a * smoke_opacity)
	_smoke_material.set_shader_parameter("smoke_color", tint)
	var outline_tint := Color(outline_color, outline_color.a * outline_opacity)
	_smoke_material.set_shader_parameter("outline_color", outline_tint)
	_smoke_material.set_shader_parameter("outline_width", outline_width)
	_smoke_material.set_shader_parameter("fade_center", fade_center)
	_smoke_material.set_shader_parameter("fade_in", fade_in)
	_smoke_material.set_shader_parameter("fade_out", fade_out)
	_smoke_material.set_shader_parameter("sway", sway)
	_smoke_material.set_shader_parameter("width_variation", width_variation)
	_smoke_material.set_shader_parameter("phase", _phase + phase_offset)
