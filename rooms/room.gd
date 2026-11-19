class_name Room
extends Node2D
## A level. Origin is the top-left corner; the player and camera stay inside `size`.

## World size of the room.
@export var size: Vector2 = Vector2(2400, 1400)
## View height in world units (540 = the old normal camera).
@export var view: float = 540.0
## Show the HUD in this room (the playground turns it off).
@export var show_hud: bool = true
## The air: depth fog on its parallax layers. Empty: the JS defaults.
@export var atmosphere: AtmosphereDef

## Every CollisionPolygon2D under a StaticBody2D, as world-space polygons.
var solids: Solids = Solids.new()


func _ready() -> void:
	for body: Node in find_children("*", "StaticBody2D"):
		for shape: Node in body.find_children("*", "CollisionPolygon2D"):
			var cp: CollisionPolygon2D = shape
			solids.add(cp.global_transform * cp.polygon)
	solids.bake(size)
	if atmosphere == null:
		atmosphere = AtmosphereDef.new()
	for n: Node in get_children():  # parallax layers get their depth look
		if n is Parallax2D:
			atmosphere.apply(n, depth_of(n))


## A parallax layer's depth: its "depth" meta if set, else from how slowly it scrolls (0.6 → 12,
## the JS "background far"; faster than 1 → in front).
static func depth_of(layer: Parallax2D) -> float:
	if layer.has_meta(&"depth"):
		return float(layer.get_meta(&"depth"))
	return (1.0 - layer.scroll_scale.x) * 30.0


## The Room that contains `node`, or null.
static func current(node: Node) -> Room:
	var n: Node = node.get_parent()
	while n != null:
		if n is Room:
			return n
		n = n.get_parent()
	return null
