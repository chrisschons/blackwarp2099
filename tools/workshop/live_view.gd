class_name LiveView
extends Camera2D
## Live's camera (WS-R1). It fits the arena (Live's walls) to the view, and the wheel (or a
## trackpad pinch) zooms toward the cursor between ZOOM_MIN and ZOOM_MAX × that fit; a middle-drag,
## a Space-drag or a two-finger scroll pans; `fit()` (0 or Home in Live, Reset view in the Workshop)
## puts it back. It runs on idle frames, so it keeps working while Live is paused (time scale 0).
## Screen shake and the effect punch still play on top, as with the game's camera.
## The rules are static so tests can check them.

const ZOOM_MIN: float = 0.5  ## × the fit zoom
const ZOOM_MAX: float = 8.0
const WHEEL: float = 1.15  ## zoom per wheel notch
const PAN_GESTURE: float = 12.0  ## screen pixels per unit of a trackpad's two-finger scroll

var arena: Vector2 = Vector2(2400, 1350)
## Still showing the whole arena: a resize fits it again (else it only clamps).
var fitted: bool = true
var _z: float = 1.0  ## the zoom without the effect punch


func _ready() -> void:
	process_callback = Camera2D.CAMERA2D_PROCESS_IDLE
	anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	fit()


func _process(_delta: float) -> void:
	var s: float = Combat.current.shake if Combat.current != null else 0.0
	offset = Vector2(randf_range(-s, s), randf_range(-s, s)) if s > 0.01 else Vector2.ZERO
	var kick: float = Combat.current.fx.punch if Combat.current != null and Combat.current.fx != null else 0.0
	zoom = Vector2.ONE * _z * (1.0 + kick)


## The arena changed (the view was resized): fit again if nothing moved the view, else clamp.
func set_arena(size: Vector2) -> void:
	arena = size
	if fitted:
		fit()
	else:
		_z = clampf(_z, _fit_zoom() * ZOOM_MIN, _fit_zoom() * ZOOM_MAX)
		_settle()


func fit() -> void:
	fitted = true
	_z = _fit_zoom()
	position = arena / 2.0
	_settle()


## Zoom by `factor` (> 1 in) keeping the world point under `screen` (a viewport position) still.
func zoom_at(screen: Vector2, factor: float) -> void:
	var r: Array = zoom_about(position, _z, screen, get_viewport_rect().size, factor,
		_fit_zoom() * ZOOM_MIN, _fit_zoom() * ZOOM_MAX)
	position = r[0]
	_z = r[1]
	fitted = false
	_settle()


## Move the view by a drag of `screen_delta` viewport pixels (the world follows the cursor).
func pan(screen_delta: Vector2) -> void:
	position -= screen_delta / _z
	fitted = false
	_settle()


func _fit_zoom() -> float:
	return fit_zoom(get_viewport_rect().size, arena)


func _settle() -> void:
	position = clamp_center(position, arena)
	zoom = Vector2.ONE * _z
	reset_physics_interpolation()


# ---------------- the rules ----------------

## The zoom that shows the whole arena in a view of `vp` pixels.
static func fit_zoom(vp: Vector2, size: Vector2) -> float:
	if size.x <= 0.0 or size.y <= 0.0:
		return 1.0
	return minf(vp.x / size.x, vp.y / size.y)


## [new centre, new zoom] after zooming by `factor` about `screen` (clamped to lo..hi).
static func zoom_about(center: Vector2, z: float, screen: Vector2, vp: Vector2, factor: float, lo: float,
		hi: float) -> Array:
	var nz: float = clampf(z * factor, lo, hi)
	var from_mid: Vector2 = screen - vp / 2.0
	var world: Vector2 = center + from_mid / z
	return [world - from_mid / nz, nz]


## The view's centre stays over the arena.
static func clamp_center(center: Vector2, size: Vector2) -> Vector2:
	return Vector2(clampf(center.x, 0.0, size.x), clampf(center.y, 0.0, size.y))


## The arena for a view of `vp` pixels at `units` world units per pixel: the view, at fit, is
## exactly the arena, so the walls sit on its edges.
static func arena_for(vp: Vector2, units: float) -> Vector2:
	return (vp * units).round()


## The four walls, `t` thick, inside the arena's edges: top, bottom, left, right.
static func wall_rects(size: Vector2, t: float) -> Array[Rect2]:
	return [
		Rect2(0.0, 0.0, size.x, t),
		Rect2(0.0, size.y - t, size.x, t),
		Rect2(0.0, 0.0, t, size.y),
		Rect2(size.x - t, 0.0, t, size.y),
	]


## Where a body of radius `r` may be: inside the walls.
static func inside(p: Vector2, r: float, size: Vector2, t: float) -> Vector2:
	var lo: Vector2 = Vector2(t + r, t + r)
	var hi: Vector2 = (size - lo).max(lo)
	return p.clamp(lo, hi)
