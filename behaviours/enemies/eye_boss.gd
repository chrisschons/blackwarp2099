@tool
class_name EyeBossBrain
extends EnemyBrain
## The boss eye (plans/eyeballs.md EY5): big and slow, drifting round its spot. Each retina left
## is an attacker: every `every` seconds the next one in turn winds up (its pupil opens) and fires
## `shots` from its pupil, fanned. Each retina lost makes it faster: every × rage per retina lost.
## (The last retina could sweep a stare beam; noted, not built.)

@export_range(0, 300, 1, "suffix:px") var drift: float = 30.0
@export_range(0, 30, 0.1, "suffix:s") var every: float = 1.6
@export_range(0, 3, 0.05, "suffix:s") var tell: float = 0.55
## × every for each retina lost (under 1: faster).
@export_range(0.2, 1, 0.01) var rage: float = 0.75
@export_range(1, 12, 1) var shots: int = 3
@export_range(0, 90, 1, "suffix:°") var fan: float = 18.0
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 280.0
@export var shot: ProjectileDef


func moves_itself() -> bool:
	return true


## The time between shots with `lost` retinas gone.
func every_now(lost: int) -> float:
	return every * pow(rage, lost)


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var lost: int = e.eye.count() - e.eye.left() if e.eye != null else 0
	var lost_total: int = Eye.specs_of(e.def.eye).size() - (e.eye.left() if e.eye != null else 0) \
		if e.def.eye != null else lost
	e.state.drift = float(e.state.get("drift", 0.0)) + delta * (1.0 + 0.4 * lost_total)
	var dt: float = e.state.drift
	e.position = e.home + Vector2(sin(dt * 0.45) * drift, sin(dt * 0.8) * drift * 0.5)
	if e.eye == null or e.eye.left() == 0:
		return
	if combat.player.position.distance_to(e.position) >= sight or e.confused():
		e.fire = maxf(e.fire, tell + 0.4)
		for i: int in e.eye.left():
			e.eye.iris_tell(i, 0.0)
		return
	var turn: int = int(e.state.get("turn", 0)) % e.eye.left()
	e.fire -= delta
	e.eye.iris_tell(turn, 1.0 - e.fire / tell if e.fire < tell else 0.0)
	if e.fire > 0.0:
		return
	e.eye.iris_tell(turn, 0.0)
	e.fire = every_now(lost_total)
	e.state.turn = turn + 1
	var from: Vector2 = e.eye.pupil_global(turn)
	var aim: Vector2 = (combat.player.global_position - from).normalized()
	for k: int in shots:
		var a: float = deg_to_rad(fan) * (k - (shots - 1) / 2.0) if shots > 1 else 0.0
		e.shoot(shot, aim.rotated(a) * shot_speed, from - e.global_position)
