@tool
class_name WatcherBrain
extends EnemyBrain
## A watcher (plans/eyeballs.md EY3; the Look): floats slowly at home, bobbing, and stares. It
## never rushes. With stare_shoot on, after watching you for `stare` seconds it winds up (`tell`,
## its pupil opening) and fires one shot from its pupil, then starts staring again. Leave its sight
## and the stare starts over. Harmless to touch (its def's touch_damage 0).

## The slow bob (px) and how fast (cycles/s).
@export_range(0, 200, 1, "suffix:px") var drift: float = 14.0
@export_range(0, 3, 0.01) var drift_speed: float = 0.25
@export var stare_shoot: bool = true
## Seconds of watching before it shoots, and the wind-up.
@export_range(0, 20, 0.1, "suffix:s") var stare: float = 2.5
@export_range(0, 3, 0.05, "suffix:s") var tell: float = 0.6
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 260.0
@export var shot: ProjectileDef


func moves_itself() -> bool:
	return true


## The stare after a step: grows while it can see you, starts over the moment it can't.
static func stare_step(stare_t: float, seen: bool, delta: float) -> float:
	return stare_t + delta if seen else 0.0


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var t: float = e.clock * drift_speed * TAU
	e.position = e.home + Vector2(sin(t * 0.7) * drift * 0.6, sin(t) * drift)
	var to: Vector2 = combat.player.position - e.position
	var seen: bool = to.length() < sight and not e.confused()
	e.aim = to.normalized()
	var s: float = stare_step(float(e.state.get("stare", 0.0)), seen, delta)
	e.state.stare = s
	if not stare_shoot or not seen:
		e.tell = 0.0
		return
	e.tell = clampf((s - stare) / maxf(tell, 0.01), 0.0, 1.0) if s > stare else 0.0
	if s >= stare + tell:
		var from: Vector2 = e.eye.pupil_global(0) - e.global_position if e.eye != null else e.aim * e.def.radius
		var dir: Vector2 = (combat.player.position - (e.position + from)).normalized()
		e.shoot(shot, dir * shot_speed, from)
		e.state.stare = 0.0
		e.tell = 0.0
