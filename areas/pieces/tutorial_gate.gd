@tool
class_name TutorialGate
extends DungeonDoor
## A passage in the tutorial, blocked with the dungeon doors' rubble until its lesson is done. It leads
## on into the same area, so there's nothing to fly through. The rubble is on its left.


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	set_physics_process(false)
	open = true
	var h: float = GAP_SIDE * wide / 2.0
	_plug = PackedVector2Array([Vector2(-76, -h), Vector2(0, -h), Vector2(0, h), Vector2(-76, h)])
	_block()
	_set_rubble(1.0)


## Free for good. `quietly`: it already was (starting again further on).
func free_way(quietly: bool = false) -> void:
	if not blocked():
		return
	if quietly:
		_body.queue_free()
		_body = null
		_set_rubble(0.0)
	else:
		unshut()
		set_physics_process(false)


## The rubble as terrain, in world space.
func shape() -> PackedVector2Array:
	return global_transform * _plug
