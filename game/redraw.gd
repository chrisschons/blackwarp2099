class_name Redraw
extends RefCounted
## Redraws asked for from _physics_process, once per drawn frame. The engine draws what a physics tick
## marked with queue_redraw() before it runs the next tick: at 120 ticks and 60 frames everything was
## drawn twice, and in a slow frame, which runs several ticks to catch up, up to 8 times, so busy fights
## slowed down more the slower they got (NOTES.md, "Busy fights: slowdowns"). In _process, plain
## queue_redraw() is fine.

static var _due: Dictionary = {}  ## instance id → true
static var _tree: SceneTree


static func once(item: CanvasItem) -> void:
	if Engine.is_editor_hint() or not item.is_inside_tree():
		item.queue_redraw()
		return
	if _tree != item.get_tree():
		_tree = item.get_tree()
		_tree.process_frame.connect(_flush)
	_due[item.get_instance_id()] = true


## How many are waiting for the next frame (tests).
static func waiting() -> int:
	return _due.size()


static func _flush() -> void:
	for id: int in _due:
		var item: CanvasItem = instance_from_id(id) as CanvasItem
		if item != null:
			item.queue_redraw()
	_due.clear()
