@tool
extends "res://areas/pieces/salt/salt_emitter.gd"

const PULSE_PERIOD: float = 1.65

## Full width of the emission band along the path.
@export_group("Emission")
@export_range(0.0, 200.0, 1.0, "or_greater", "suffix:px") var width: float = 18.0:
	set(value):
		width = value
		_request_rebuild()
@export_range(1.0, 800.0, 1.0, "or_greater", "suffix:px/s") var travel_speed: float = 115.0:
	set(value):
		travel_speed = value
		_request_rebuild()
@export_range(0.0, 5.0, 0.05, "or_greater") var burst_spread: float = 1.0:
	set(value):
		burst_spread = value
		queue_redraw()


var _curve: Curve2D


func _ready() -> void:
	_bind_curve()
	super._ready()
	set_process(true)


func _process(delta: float) -> void:
	# Inspector replacement changes the resource itself, while point edits emit changed.
	if get("curve") != _curve:
		_bind_curve()
		_request_rebuild()
	if not Engine.is_editor_hint():
		super._process(delta)


func _bind_curve() -> void:
	if _curve != null:
		_curve.changed.disconnect(_request_rebuild)
	_curve = get("curve") as Curve2D
	if _curve != null:
		_curve.changed.connect(_request_rebuild)


func _populate(random: RandomNumberGenerator) -> void:
	var curve: Curve2D = _curve
	var length: float = curve.get_baked_length() if curve != null else 0.0
	if length <= 0.0:
		return
	for index: int in chip_count:
		var distance: float = length * (float(index) + random.randf()) / float(chip_count)
		var cell: Cell = _add_chip(random, _sample_band(curve, distance, random))
		cell.period = PULSE_PERIOD
		cell.phase = -distance / (maxf(travel_speed, 1.0) * PULSE_PERIOD)
	for index: int in burst_count:
		_add_burst(random, _sample_band(curve, random.randf_range(0.0, length), random))


func _sample_band(curve: Curve2D, distance: float, random: RandomNumberGenerator) -> Vector2:
	var frame: Transform2D = curve.sample_baked_with_rotation(distance)
	return frame.origin + frame.x.orthogonal() * random.randf_range(-width * 0.5, width * 0.5)


func _draw() -> void:
	_burst_travel_scale = burst_spread
	super._draw()
