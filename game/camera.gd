extends Camera2D
## Port of theblackwarp engine/camera.js (itself from CameraControl.cs).
##
## Chases a guide point, not the player: guide = player + look_ahead * facing.
## Flipping just moves the guide; the easing glides the camera over. The guide and the view are
## kept inside the room. Zoom is a view height in world units, eased toward the room's view.
## Lerped by hand (not position_smoothing) so the numbers mean the same as in the JS build.

@export var target: Player

var view: float = 540.0
var _loop_room: Area  ## the looping area whose `looped` it follows


func _ready() -> void:
	snap()


func _physics_process(delta: float) -> void:
	var room: Area = Area.current(self)
	if target == null or room == null:
		return
	_follow_loop(room)
	view += (_target_view(room) - view) * Tune.ease_step(Tune.zoom_ease, delta)
	_apply_zoom()
	var g: Vector2 = _guide(room)
	position.x += (g.x - position.x) * Tune.ease_step(Tune.follow_x, delta)
	position.y += (g.y - position.y) * Tune.ease_step(Tune.follow_y, delta)
	position = _clamp_view(position, room)


func _process(_delta: float) -> void:
	# Screen shake: a random nudge each frame, in world units.
	var s: float = Combat.current.shake if Combat.current != null else 0.0
	offset = Vector2(randf_range(-s, s), randf_range(-s, s)) if s > 0.01 else Vector2.ZERO


## Jump straight to the resting position (scene load, respawn).
func snap() -> void:
	var room: Area = Area.current(self)
	if target == null or room == null:
		return
	_follow_loop(room)
	view = _target_view(room)
	_apply_zoom()
	position = _guide(room)
	reset_physics_interpolation()


## Inside a zoom zone (with a view): its view, and no look-ahead. Else the room's view. A locked
## area (a room) always uses its own view.
func _target_view(room: Area) -> float:
	if room.lock_camera:
		return room.view * Tune.view_scale
	var zone: ZoomZone = ZoomZone.at(get_tree(), target.position)
	return zone.view if zone != null else room.view * Tune.view_scale


func _apply_zoom() -> void:
	var kick: float = Combat.current.fx.punch if Combat.current != null and Combat.current.fx != null else 0.0
	var z: float = get_viewport_rect().size.y / view * (1.0 + kick)
	zoom = Vector2(z, z)


func _view_size() -> Vector2:
	var vp: Vector2 = get_viewport_rect().size
	return Vector2(view * vp.x / vp.y, view)


func _guide(room: Area) -> Vector2:
	if room.lock_camera:
		return locked_at(room.size)
	var look: float = 0.0 if ZoomZone.at(get_tree(), target.position) != null else Tune.look_ahead
	var p: Vector2 = room.camera_guide(target.position + Vector2(look * target.face, 0.0))
	return _clamp_view(p, room)


## Where a locked camera sits: the area's centre.
static func locked_at(area_size: Vector2) -> Vector2:
	return area_size / 2.0


## A looping area: when the player wraps, the camera shifts by the same step (no jump on screen).
func _follow_loop(room: Area) -> void:
	if room == _loop_room or not room.loop:
		return
	_loop_room = room
	room.looped.connect(func(step: Vector2) -> void:
		position += step
		reset_physics_interpolation())


func _clamp_view(p: Vector2, room: Area) -> Vector2:
	if room.lock_camera:
		return locked_at(room.size)
	if room.loop:  # (a loop has no edges to stop at)
		return p
	var v: Vector2 = _view_size()
	return Vector2(_clamp_axis(p.x, v.x, room.size.x), _clamp_axis(p.y, v.y, room.size.y))


func _clamp_axis(v: float, size: float, max_v: float) -> float:
	if size >= max_v:
		return max_v / 2.0  # room smaller than the view: centre it
	return clampf(v, size / 2.0, max_v - size / 2.0)
