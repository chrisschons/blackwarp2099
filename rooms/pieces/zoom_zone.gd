@tool
class_name ZoomZone
extends Node2D
## A room piece: inside this rectangle (from the node's position, `size` big) the camera eases to
## `view` and drops its look-ahead. (Port of the JS scene zoomZones.) view 0: leaves the camera be.
## With an `atmosphere`, the room's depth tint eases to it while the player is inside (a cave
## pocket, the bleed).

@export var size: Vector2 = Vector2(400, 300):
	set(v):
		size = v
		queue_redraw()
## View height in world units inside the zone. 0: off.
@export_range(0, 2000, 10) var view: float = 0.0
## The air inside (a whole AtmosphereDef: what the zone doesn't change, copy from the room's).
@export var atmosphere: AtmosphereDef


func _enter_tree() -> void:
	add_to_group(&"zoom_zone")


func has_point(p: Vector2) -> bool:
	return Rect2(global_position, size).has_point(p)


## The first zone with a view that contains `p`, or null.
static func at(tree: SceneTree, p: Vector2) -> ZoomZone:
	for z: Node in tree.get_nodes_in_group(&"zoom_zone"):
		var zone: ZoomZone = z
		if zone.view > 0.0 and zone.has_point(p):
			return zone
	return null


## The first zone with an atmosphere that contains `p`, or null.
static func air_at(tree: SceneTree, p: Vector2) -> ZoomZone:
	for z: Node in tree.get_nodes_in_group(&"zoom_zone"):
		var zone: ZoomZone = z
		if zone.atmosphere != null and zone.has_point(p):
			return zone
	return null


func _draw() -> void:
	if Engine.is_editor_hint():  # only in the editor
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.4, 0.8, 1.0, 0.6), false, 2.0)
