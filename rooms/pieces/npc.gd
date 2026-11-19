@tool
class_name Npc
extends Node2D
## A room piece: someone to talk to (a JS scene's npcs). Within 70 of them, the prompt says "Talk";
## Use opens the talk box with their lines, one per Use. Drawn as the JS placeholder: a body and a
## head in their colour.

const RANGE: float = 70.0

@export var id: StringName
## Their name in the talk box.
@export var title: String = "Someone"
@export var color: Color = Color("#ffd447"):
	set(v):
		color = v
		queue_redraw()
@export var lines: PackedStringArray = ["..."]
## The talk box portrait: human or big (the barkeep).
@export_enum("human", "big") var build: String = "human"


func _enter_tree() -> void:
	add_to_group(&"npc")


func talk() -> void:
	Rooms.talk({ "id": String(id), "name": title, "color": color, "lines": lines, "build": build,
		"at": global_position })


func _draw() -> void:
	draw_rect(Rect2(-6, -10, 12, 22), color)
	draw_circle(Vector2(0, -17), 7.0, color)
