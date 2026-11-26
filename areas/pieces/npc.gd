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
## Their drawing on the talk screen (none: just the name and line over the backdrop).
@export var portrait: Texture2D
## Where the drawing sits: centred, or on the bottom-left / bottom-right corner.
@export_enum("center", "bottom_left", "bottom_right") var portrait_align: String = "center"
## The drawing's height as a share of the screen height (over 1 overflows the top).
@export_range(0.1, 2.0, 0.01) var portrait_scale: float = 1.0
## When the talk box closes, the clock jumps to this hour and the area is entered again through
## the usual fade (so everything set by the time is fresh), as a RestSpot does. -1: nothing.
@export_range(-1, 24, 0.25, "suffix:h") var then_hour: float = -1.0
## The entrance you come back at after `then_hour` (empty: the area's first).
@export var then_at: StringName


func _enter_tree() -> void:
	add_to_group(&"npc")


func talk() -> void:
	Areas.talk({ "id": String(id), "name": title, "color": color, "lines": lines, "portrait": portrait,
		"portrait_align": portrait_align, "portrait_scale": portrait_scale, "at": global_position },
		_then if then_hour >= 0.0 else Callable())


## After talking: the clock jumps to then_hour and the area is entered again.
func _then() -> void:
	var a: Area = Area.current(self)
	if a == null:
		return
	WorldTime.set_hour(then_hour)
	Areas.go(a.id, then_at)


func _draw() -> void:
	draw_rect(Rect2(-6, -10, 12, 22), color)
	draw_circle(Vector2(0, -17), 7.0, color)
