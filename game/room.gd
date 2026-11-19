class_name Room
extends Node2D
## A level. Origin is the top-left corner; the player and camera stay inside `size`.

## World size of the room.
@export var size: Vector2 = Vector2(2400, 1400)
## View height in world units (540 = the old normal camera).
@export var view: float = 540.0


## The Room that contains `node`, or null.
static func current(node: Node) -> Room:
	var n: Node = node.get_parent()
	while n != null:
		if n is Room:
			return n
		n = n.get_parent()
	return null
