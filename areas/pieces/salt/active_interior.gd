@tool
extends "res://areas/pieces/salt/salt_emitter.gd"

@export_group("Emission")
@export_range(1.0, 1000.0, 1.0, "or_greater", "suffix:px") var radius: float = 76.0:
	set(value):
		radius = value
		_request_rebuild()


func _populate(random: RandomNumberGenerator) -> void:
	for index: int in chip_count:
		_add_chip(random, _sample_circle(random))
	for index: int in burst_count:
		_add_burst(random, _sample_circle(random))


func _sample_circle(random: RandomNumberGenerator) -> Vector2:
	# Bias the fast pockets toward the center, with a soft edge.
	return Vector2.from_angle(random.randf_range(0.0, TAU)) * random.randf() * radius


func _draw() -> void:
	super._draw()
	if Engine.is_editor_hint():
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0.35, 0.85, 1.0, 0.6), 1.5, true)
