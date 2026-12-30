@tool
class_name HeartArea
extends Area
## A dungeon heart's chamber: gravity shifts here, and differs from place to place. It's an even pull one way
## (`pull`), plus one toward the heart (`radial`; under 0: away from it), plus one round it (`swirl`), all in g's
## (1: today's normal gravity). They ease over to what shift() asks for. It moves the loose pieces (HeartJunk),
## the motes, lobbed shots and effects, and tugs at the player a little (`player_drift`).

## Gravity is on its way to something new.
signal shifted

## How fast 1 g carries the player along (they fly at 380).
@export_range(0, 400, 5, "suffix:px/s") var player_drift: float = 80.0
## How fast gravity eases over (more: quicker).
@export_range(0.1, 10, 0.1) var shift_rate: float = 2.2
## The most it ever pulls, in g's.
@export_range(0.1, 5, 0.1) var most: float = 2.4

## The camera sits this far from you toward the heart (0: on you, 1: on the heart).
@export_range(0, 1, 0.05) var framing: float = 0.5

var heart_at: Vector2
## Extra pull on the player alone (someone carrying something heavy).
var player_load: float = 1.0
## What it's easing to, and what it is now: (pull x, pull y, radial, swirl).
var _want: Vector4 = Vector4(0, 1, 0, 0)
var _now: Vector4 = Vector4(0, 1, 0, 0)


func shift(pull: Vector2, radial: float = 0.0, swirl: float = 0.0) -> void:
	var to: Vector4 = Vector4(pull.x, pull.y, radial, swirl)
	if to.distance_to(_want) > 0.5:
		shifted.emit()
	_want = to


## The whole field at p for these four numbers, in g's.
static func field(f: Vector4, p: Vector2, centre: Vector2) -> Vector2:
	var g: Vector2 = Vector2(f.x, f.y)
	var to: Vector2 = centre - p
	if to.length() > 1.0:
		to = to.normalized()
		g += to * f.z + to.orthogonal() * f.w
	return g


## In g's.
func pull_here(p: Vector2) -> Vector2:
	return field(_now, p, heart_at).limit_length(most)


func camera_guide(p: Vector2) -> Vector2:
	return p.lerp(heart_at, framing)


func gravity_at(p: Vector2) -> Vector2:
	return pull_here(p) * NORMAL_GRAVITY


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or Combat.frozen():
		return
	_now = _now.lerp(_want, 1.0 - exp(-shift_rate * delta))
	gravity = Vector2(_now.x, _now.y) * NORMAL_GRAVITY
	var p: Player = Combat.current.player if Combat.current != null else null
	if p == null or p.fixed or p.dead or p.dashing() or p.grip.held():
		return
	p.move_and_collide(pull_here(p.position) * player_drift * player_load * delta)
