@tool
class_name BeastBehaviour
extends Resource
## A Beast attack's own code: its strike's shape (who it reaches), anything that lasts after the press
## (the ram's dash, the slam's ring) and its drawing. The slot does what every Beast attack shares: the
## input, the cooldown, the block, `Events.beast` (see BeastSlot). Subclasses keep their shape
## numbers as exported fields (as GatlingBehaviour does). `st` is this Beast attack's own state in the
## slot (a Dictionary, emptied when the Beast attack changes).


## The press: the slot has already set the cooldown.
func strike(_slot: BeastSlot, _h: BeastDef, _st: Dictionary) -> void:
	pass


## One physics step (every step, strike or not).
func tick(_slot: BeastSlot, _h: BeastDef, _st: Dictionary, _delta: float) -> void:
	pass


## Draw onto the slot (player-relative coordinates, not flipped).
func draw(_canvas: Node2D, _slot: BeastSlot, _h: BeastDef, _st: Dictionary) -> void:
	pass


## An arc of an ellipse (centre, radii) from angle a0 to a1, for the strikes' drawings.
static func draw_ellipse_arc(canvas: Node2D, at: Vector2, radii: Vector2, a0: float, a1: float,
		color: Color, width: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in 17:
		var a: float = lerpf(a0, a1, i / 16.0)
		pts.append(at + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	canvas.draw_polyline(pts, color, width, true)


## A Dictionary used as a set of enemies (each strike that lasts hits an enemy once).
static func first_touch(hit: Dictionary, e: Enemy) -> bool:
	if hit.has(e.get_instance_id()):
		return false
	hit[e.get_instance_id()] = true
	return true
