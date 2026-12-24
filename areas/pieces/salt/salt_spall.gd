@tool
extends "res://areas/pieces/salt/salt_emitter.gd"

@export_group("Emission")
@export var emission_size: Vector2 = Vector2(190.0, 60.0):
	set(value):
		emission_size = value.abs()
		_request_rebuild()
@export_range(0.0, 5.0, 0.05, "or_greater") var burst_spread: float = 1.0:
	set(value):
		burst_spread = value
		queue_redraw()
@export_range(0.0, 200.0, 1.0, "or_greater", "suffix:px") var fall_distance: float = 45.0:
	set(value):
		fall_distance = value
		queue_redraw()


func _populate(random: RandomNumberGenerator) -> void:
	for index: int in chip_count:
		_add_chip(random, _sample_rectangle(random))
	for index: int in burst_count:
		_add_burst(random, _sample_rectangle(random))


func _sample_rectangle(random: RandomNumberGenerator) -> Vector2:
	return Vector2(random.randf() - 0.5, random.randf() - 0.5) * emission_size


func _draw() -> void:
	_burst_travel_scale = burst_spread
	_spall_fall = fall_distance
	super._draw()
	if Engine.is_editor_hint():
		draw_rect(Rect2(-emission_size * 0.5, emission_size), Color(0.35, 0.85, 1.0, 0.6), false, 1.5)
