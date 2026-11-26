@tool
class_name Floater
extends Sprite2D
## Something floating on water (plans/water.md SW4): a sprite that bobs on the surface under it
## (Water.surface_global), tilts with the surface's slope, slides down the waves, drifts with the
## area's wind, and is pushed by the player and thrown by blasts, pushing the water as it goes.
## Place it near the surface of a Water; it finds the water under it when the area starts.

## How far below the surface its centre sits (px).
@export_range(-60, 60, 0.5, "suffix:px") var draft: float = 4.0
## Its width on the water (px; 0: the texture's width × scale). Tilt is read across it.
@export_range(0, 800, 1, "suffix:px") var width: float = 0.0
## Its own rotation on top of the tilt (a ribcage lying on its side: -90).
@export_range(-180, 180, 1, "suffix:°") var lean: float = 0.0
## How much of the wind pushes it along.
@export_range(0, 2, 0.05) var wind_share: float = 0.25
## How hard it bobs back to the surface (higher: stiffer) and how quickly that settles.
@export_range(1, 200, 1) var bob: float = 40.0
@export_range(0, 20, 0.1) var bob_damp: float = 3.0

## Sliding down a wave: px/s² per unit of slope. Water drag on its drift (per second).
const SLIDE: float = 900.0
const DRAG: float = 1.2
## The player touching it shoves it at this speed.
const SHOVE: float = 160.0

var vel: Vector2 = Vector2.ZERO
var _water: Water
var _area: Area


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_area = Area.current(self)
	_find_water.call_deferred()  # (the water adds itself to the area in its own _ready)


func _exit_tree() -> void:
	if _water != null:
		_water.floaters.erase(self)


func _find_water() -> void:
	if _area == null:
		return
	_water = _area.water_at(global_position.x)
	if _water != null and not _water.floaters.has(self):
		_water.floaters.append(self)


## Half its width on the water.
func half_width() -> float:
	if width > 0.0:
		return width * 0.5
	return (texture.get_width() * absf(global_scale.x) * 0.5) if texture != null else 16.0


## Where it rests on `w` at global x: Vector2(its centre's y, its tilt in radians), read across
## `half` px each side of x. Off the water's ends, the nearest surface the water has there.
static func pose(w: Water, gx: float, half: float, draft_px: float) -> Vector2:
	var c: float = w.surface_global(gx)
	var l: float = w.surface_global(gx - half)
	var r: float = w.surface_global(gx + half)
	if is_nan(l):
		l = c
	if is_nan(r):
		r = c
	return Vector2((l + r + 2.0 * c) * 0.25 + draft_px, atan2(r - l, half * 2.0))


## Thrown (a blast): adds to its speed and pushes the water under it.
func kick(dv: Vector2) -> void:
	vel += dv
	if _water != null:
		_water.disturb(_water.local_x(global_position.x), half_width() * 2.0, clampf(dv.y * 0.02, -6.0, 6.0))


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _water == null:
		return
	var p: Vector2 = global_position
	if is_nan(_water.surface_global(p.x)):
		return
	var half: float = half_width()
	var at: Vector2 = pose(_water, p.x, half, draft)
	vel.y += ((at.x - p.y) * bob - vel.y * bob_damp) * delta
	var push: float = tan(at.y) * SLIDE
	var wind: Dictionary = _area.wind() if _area != null else {}
	if not wind.is_empty():
		push += Area.wind_from(wind, p, Area.wind_clock()).x * wind_share * DRAG
	vel.x += (push - vel.x * DRAG) * delta
	var c: Combat = Combat.current
	if c != null and c.player != null and not c.player.dead:  # shoved by the player
		var d: Vector2 = p - c.player.global_position
		var reach: float = half + c.player.radius()
		if d.length() < reach and d.length() > 0.001:
			var shove: Vector2 = d.normalized() * SHOVE
			if (vel - shove).dot(d) < 0.0:
				kick((shove - vel) * Vector2(1.0, 0.5) * minf(1.0, delta * 10.0))
	p += vel * delta
	var lo: float = _water.to_global(Vector2(_water.left, 0.0)).x + half
	var hi: float = _water.to_global(Vector2(_water.right, 0.0)).x - half
	if p.x < lo or p.x > hi:  # the water's ends: it stops there
		p.x = clampf(p.x, lo, hi)
		vel.x = 0.0
	global_position = p
	rotation = lerp_angle(rotation, at.y + deg_to_rad(lean), 1.0 - exp(-delta * 6.0))
	if absf(vel.y) > 40.0:  # bobbing hard: it rings the water a little
		_water.disturb(_water.local_x(p.x), half * 2.0, vel.y * 0.003 * delta * 60.0)
