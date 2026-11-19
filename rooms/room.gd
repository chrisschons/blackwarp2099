class_name Room
extends Node2D
## A level. Origin is the top-left corner; the player and camera stay inside `size`.

## World size of the room.
@export var size: Vector2 = Vector2(2400, 1400)
## View height in world units (540 = the old normal camera).
@export var view: float = 540.0
## Show the HUD in this room (the playground turns it off).
@export var show_hud: bool = true

## Every CollisionPolygon2D under a StaticBody2D, as world-space polygons.
var solids: Solids = Solids.new()


func _ready() -> void:
	for body: Node in find_children("*", "StaticBody2D"):
		for shape: Node in body.find_children("*", "CollisionPolygon2D"):
			var cp: CollisionPolygon2D = shape
			solids.add(cp.global_transform * cp.polygon)
	solids.bake(size)


## The Room that contains `node`, or null.
static func current(node: Node) -> Room:
	var n: Node = node.get_parent()
	while n != null:
		if n is Room:
			return n
		n = n.get_parent()
	return null
