@tool
class_name Exit
extends Node2D
## A room piece: a box (from the node's position, `size` big) that leads to another room's
## entrance (old LevelExit, JS scene exits). Standing in it shows a prompt; Use goes. A door is
## drawn as a dark frame and its prompt sits above it; an edge exit is a faint band.

## The room it leads to (its id, as in content/world.tres).
@export var to: StringName
## The entrance there (empty: that room's first).
@export var at: StringName
## A door (drawn, prompt above it); off: an edge exit.
@export var door: bool = false
## The prompt's word (empty: "Enter" for a door, "Go" otherwise).
@export var label: String = ""
@export var size: Vector2 = Vector2(80, 140):
	set(v):
		size = v
		queue_redraw()


func _enter_tree() -> void:
	add_to_group(&"exit")


func rect() -> Rect2:
	return Rect2(global_position, size)


func prompt() -> String:
	return label if label != "" else ("Enter" if door else "Go")


## Whether a circle (the player) touches the box.
func touches(p: Vector2, r: float) -> bool:
	var q: Vector2 = p.clamp(global_position, global_position + size)
	return p.distance_squared_to(q) < r * r


func _draw() -> void:
	var box: Rect2 = Rect2(Vector2.ZERO, size)
	if door:
		draw_rect(box, Fx.INK)
		draw_rect(box, Color("#ece4d0"), false, 2.0)
	else:
		draw_rect(box, Color(1.0, 0.25, 0.5, 0.18))
	if Engine.is_editor_hint():
		draw_string(ThemeDB.fallback_font, Vector2(4, -6), "→ %s %s" % [to, at], HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
