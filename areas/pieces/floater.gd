@tool
class_name Floater
extends Sprite2D
## Something floating on water (plans/complete/water.md SW4, SW5): a sprite that bobs on the surface under
## it, tilts with the surface's slope, slides down the waves, drifts with the area's wind, and is
## pushed by the player and thrown by blasts. It follows the average surface under its width,
## eased, with a critically damped bob and hard caps, and only pushes the water when something
## hits it (never from its own bobbing, which used to feed on itself and grow without end).
## Place it near the surface of a Water; it finds the water under it when the area starts.

## How far below the surface its centre sits (px).
@export_range(-60, 60, 0.5, "suffix:px") var draft: float = 4.0
## Its width on the water (px; 0: the texture's width × scale). Tilt and height are read across it.
@export_range(0, 800, 1, "suffix:px") var width: float = 0.0
## Its own rotation on top of the tilt (a ribcage lying on its side: -90).
@export_range(-180, 180, 1, "suffix:°") var lean: float = 0.0
## How much of the wind pushes it along.
@export_range(0, 2, 0.05) var wind_share: float = 0.25
## How hard it bobs back to the surface (higher: quicker).
@export_range(1, 200, 1) var bob: float = 40.0
## Its bob's damping ratio: 1 settles without overshooting; under 1 bounces a little; over 1 is slow.
@export_range(0.2, 3, 0.05) var bob_ratio: float = 1.0
## It never gets further than this from the surface it rides (px), or faster than max_bob_speed.
@export_range(1, 200, 1, "suffix:px") var max_bob: float = 24.0
@export_range(10, 2000, 10, "suffix:px/s") var max_bob_speed: float = 300.0

## Sliding down a wave: px/s² per unit of slope. Water drag on its drift (per second).
const SLIDE: float = 900.0
const DRAG: float = 1.2
## The player touching it shoves it at this speed.
const SHOVE: float = 160.0
## The surface it rides is eased over about this long (s), so small waves don't shake it.
const SMOOTH: float = 0.15
## The surface is read at this many points across its width.
const SAMPLES: int = 5

var vel: Vector2 = Vector2.ZERO
var _water: Water
var _area: Area
var _ride: float = NAN  ## the eased surface height it rides (global y, draft included)
var _touching: bool = false  ## the player was touching it last step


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
	ride_on(_area.water_at(global_position.x))


## Rides `w` (tests and _find_water).
func ride_on(w: Water) -> void:
	_water = w
	if _water != null and not _water.floaters.has(self):
		_water.floaters.append(self)


## Half its width on the water.
func half_width() -> float:
	if width > 0.0:
		return width * 0.5
	return (texture.get_width() * absf(global_scale.x) * 0.5) if texture != null else 16.0


## Where it rests on `w` at global x: Vector2(its centre's y, its tilt in radians). The height is
## the average of the surface across `half` px each side of x (plus `draft_px`), the tilt the
## slope between its ends. Off the water's ends, the nearest surface the water has there.
static func pose(w: Water, gx: float, half: float, draft_px: float) -> Vector2:
	var c: float = w.surface_global(gx)
	var sum: float = 0.0
	for k: int in SAMPLES:
		var y: float = w.surface_global(gx + half * (2.0 * k / (SAMPLES - 1) - 1.0))
		sum += y if not is_nan(y) else c
	var l: float = w.surface_global(gx - half)
	var r: float = w.surface_global(gx + half)
	if is_nan(l):
		l = c
	if is_nan(r):
		r = c
	return Vector2(sum / SAMPLES + draft_px, atan2(r - l, half * 2.0))


## The bob's damping (per second) for a stiffness and damping ratio (ratio 1: critical).
static func bob_damping(stiffness: float, ratio: float) -> float:
	return 2.0 * ratio * sqrt(maxf(stiffness, 0.0))


## Thrown (a blast, a first touch): adds to its speed and pushes the water under it, once.
func kick(dv: Vector2) -> void:
	vel += dv
	vel.y = clampf(vel.y, -max_bob_speed, max_bob_speed)
	if _water != null:
		var k: float = _water.f().small_push
		if k > 0.0:
			_water.disturb(_water.local_x(global_position.x), half_width() * 2.0, clampf(dv.y * 0.02, -6.0, 6.0) * k)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _water == null:
		return
	_shoved_by_player()
	step(delta)


## The player touching it: shoved away; the water is pushed only on the first touch.
func _shoved_by_player() -> void:
	var c: Combat = Combat.current
	if c == null or c.player == null or c.player.dead:
		_touching = false
		return
	var d: Vector2 = global_position - c.player.global_position
	var touching: bool = d.length() < half_width() + c.player.radius() and d.length() > 0.001
	if touching:
		var shove: Vector2 = d.normalized() * SHOVE * Vector2(1.0, 0.5)
		if not _touching:
			kick(shove - vel * 0.5)
		elif (vel - shove).dot(d) < 0.0:
			vel = vel.lerp(shove, 0.2)
	_touching = touching


## One step on the water: bob toward the eased surface, tilt, slide, drift. Never pushes the water.
func step(delta: float) -> void:
	var p: Vector2 = global_position
	if _water == null or is_nan(_water.surface_global(p.x)):
		return
	var half: float = half_width()
	var at: Vector2 = pose(_water, p.x, half, draft)
	_ride = at.x if is_nan(_ride) else lerpf(_ride, at.x, 1.0 - exp(-delta / SMOOTH))
	vel.y += ((_ride - p.y) * bob - vel.y * bob_damping(bob, bob_ratio)) * delta
	vel.y = clampf(vel.y, -max_bob_speed, max_bob_speed)
	var push: float = tan(at.y) * SLIDE
	var wind: Dictionary = _area.wind() if _area != null else {}
	if not wind.is_empty():
		push += Area.wind_from(wind, p, Area.wind_clock()).x * wind_share * DRAG
	vel.x += (push - vel.x * DRAG) * delta
	p += vel * delta
	p.y = clampf(p.y, _ride - max_bob, _ride + max_bob)
	var lo: float = _water.to_global(Vector2(_water.left, 0.0)).x + half
	var hi: float = _water.to_global(Vector2(_water.right, 0.0)).x - half
	if p.x < lo or p.x > hi:  # the water's ends: it stops there
		p.x = clampf(p.x, lo, hi)
		vel.x = 0.0
	global_position = p
	rotation = lerp_angle(rotation, at.y + deg_to_rad(lean), 1.0 - exp(-delta * 6.0))
