class_name BossZoom
extends ZoomZone
## A boss's say over the camera: a zoom zone over the whole room that only it changes, so the camera's own easing
## does the rest. set_view(e, 1900.0) pulls out, set_view(e, 520.0) goes in, set_view(e, 0.0) gives it back.
## Gone with the boss.

var _whose: Enemy


static func set_view(e: Enemy, high: float) -> void:
	var z: BossZoom = e.state.get("zoom") as BossZoom if is_instance_valid(e.state.get("zoom")) else null
	if z == null:
		if high <= 0.0:
			return
		var room: Area = Area.current(e)
		if room == null:
			return
		z = BossZoom.new()
		z._whose = e
		z.size = room.size
		e.state.zoom = z
		e.get_parent().add_child.call_deferred(z)
	z.view = high * Tune.view_scale


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_whose) or not _whose.alive():
		queue_free()
