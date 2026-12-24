@tool
extends "res://areas/pieces/salt_reaction.gd"
## Populates the existing salt animations in local pixels so shape edits only move spawn points.

@export_group("Particles")
@export_range(0, 300) var chip_count: int = 50:
	set(value):
		chip_count = value
		_request_rebuild()
## The number of slower surface cells that can grow and burst.
@export_range(0, 150) var burst_count: int = 16:
	set(value):
		burst_count = value
		_request_rebuild()
@export_range(0.1, 8.0, 0.05, "or_greater") var chip_size: float = 1.6:
	set(value):
		chip_size = value
		queue_redraw()
@export_range(0.0, 5.0, 0.05, "or_greater") var animation_speed: float = 1.0
@export var seed: int = 19331:
	set(value):
		seed = value
		_request_rebuild()

var _rebuild_queued: bool = false


func _ready() -> void:
	_study = study
	set_process(not Engine.is_editor_hint())
	_rebuild()


func _validate_property(property: Dictionary) -> void:
	if property.name in ["study", "placement_mask"]:
		property.usage &= ~PROPERTY_USAGE_EDITOR


func _configure_effect() -> void:
	pass


func _process(delta: float) -> void:
	advance(delta * animation_speed)


func _request_rebuild() -> void:
	if is_node_ready() and not _rebuild_queued:
		_rebuild_queued = true
		_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	_inside.clear()
	_surface.clear()
	var random := RandomNumberGenerator.new()
	random.seed = seed
	_populate(random)
	queue_redraw()


func _populate(_random: RandomNumberGenerator) -> void:
	pass


func _add_chip(random: RandomNumberGenerator, point: Vector2) -> Cell:
	var cell: Cell = _make_cell(random, point)
	cell.period = random.randf_range(0.54, 1.35)
	cell.radius = random.randf_range(2.1, 6.2)
	_inside.append(cell)
	return cell


func _add_burst(random: RandomNumberGenerator, point: Vector2) -> void:
	var cell: Cell = _make_cell(random, point)
	cell.period = random.randf_range(3.3, 6.2)
	cell.radius = random.randf_range(2.1, 5.0)
	_surface.append(cell)


func _draw() -> void:
	_chip_scale = chip_size
	_draw_reactions()
