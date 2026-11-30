class_name EyeDeath
extends Node2D
## An eye dying (plans/eyeballs.md EY4), detached from its enemy so Enemy.die(), respawn and
## `once` stay as they are: it takes the Eye (reparented to the area, keeping its place) and plays,
## by the def's Death group: the pupils snap shut and the irises go, the X pops in (x_time); a
## growing shake (death_shake_time); it burns away (dissolve_time) with an ink burst at the end.
## Then it frees itself.

## The pupils shut over this, then the irises fade over the same again.
const SHUT_TIME: float = 0.05

var _eye: Eye
var _d: EyeDef
var _t: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _burst: bool = false


## Hands `eye` to a new EyeDeath under `parent` (the area) and starts it.
static func start(eye: Eye, parent: Node) -> EyeDeath:
	var n: EyeDeath = EyeDeath.new()
	n._eye = eye
	n._d = eye.def if eye.def != null else EyeDef.new()
	parent.add_child(n)
	n.global_position = eye.global_position
	var host: CanvasItem = eye.get_parent() as CanvasItem
	n.z_index = host.z_index if host != null else 0
	eye.reparent(n)
	eye.position = Vector2.ZERO
	eye.set_dying(1.0, 1.0, 0.0, 1.4, 0.0)
	var c: Combat = Combat.current
	if c != null:
		c.add_shake(n._d.death_camera_shake)
	return n


## How long it plays (s): the X, the shake, the burn.
static func total_time(d: EyeDef) -> float:
	return d.x_time + d.death_shake_time + d.dissolve_time


## The pose at time t: [pupil_k, iris_fade, x_amount, x_scale, dissolve, shake (px)].
static func pose(d: EyeDef, t: float) -> Array[float]:
	var pupil_k: float = 1.0 - clampf(t / SHUT_TIME, 0.0, 1.0)
	var fade: float = 1.0 - clampf((t - SHUT_TIME) / SHUT_TIME, 0.0, 1.0)
	var xk: float = clampf(t / d.x_time, 0.0, 1.0)
	var x_amount: float = clampf(xk * 3.0, 0.0, 1.0)
	var x_scale: float = lerpf(1.4, 1.0, 1.0 - pow(1.0 - xk, 3.0))
	var shake_k: float = clampf((t - d.x_time * 0.5) / maxf(d.death_shake_time, 0.01), 0.0, 1.0)
	var burn_from: float = d.x_time + d.death_shake_time
	var dissolve: float = clampf((t - burn_from) / d.dissolve_time, 0.0, 1.0)
	var shake: float = d.death_shake * shake_k if t < total_time(d) else 0.0
	return [pupil_k, fade, x_amount, x_scale, dissolve, shake]


func _process(delta: float) -> void:
	_t += delta
	if _eye == null or not is_instance_valid(_eye):
		queue_free()
		return
	var p: Array[float] = pose(_d, _t)
	_eye.set_dying(p[0], p[1], p[2], p[3], p[4])
	_eye.position = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * p[5]
	if p[4] > 0.6 and not _burst:
		_burst = true
		var c: Combat = Combat.current
		if c != null and c.fx != null:
			c.fx.ink(global_position, Vector2.ZERO, Fx.INK, _d.death_ink, 1.2 + _d.radius / 80.0)
			c.fx.ink(global_position, Vector2.ZERO, _d.dissolve_color, _d.death_ink / 2, 1.0)
	if _t >= total_time(_d):
		queue_free()
