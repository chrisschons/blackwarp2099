@tool
class_name Entrance
extends Node2D
## A room piece: where the player arrives. An exit names a room and one of its entrances (by
## `id`); a room entered with no entrance named uses its first.

@export var id: StringName = &"start"
## Which way the player faces on arrival: 1 right, -1 left.
@export_enum("Left:-1", "Right:1") var face: int = 1


func _enter_tree() -> void:
	add_to_group(&"entrance")


func _draw() -> void:
	if Engine.is_editor_hint():
		draw_circle(Vector2.ZERO, 14.0, Color(0.21, 0.88, 0.75, 0.5))
		draw_line(Vector2.ZERO, Vector2(24.0 * face, 0.0), Color(0.21, 0.88, 0.75), 3.0)
