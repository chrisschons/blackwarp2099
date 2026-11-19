@tool
class_name DarterBrain
extends EnemyBrain
## Stalks at a distance; when it's about there, it stops, flashes and aims, then darts straight at
## where you were; rests; and again. Touching you sends it to rest. (content/entities/darter.json
## states: stalk, aim, dash, rest.)

@export_range(0, 1000, 5, "suffix:px") var keep: float = 230.0
## It starts aiming when it's within this of `keep`.
@export_range(0, 300, 5, "suffix:px") var aim_within: float = 60.0
@export_range(0, 20, 0.1) var push: float = 4.0
@export_range(0, 2, 0.05) var back: float = 0.5
@export_range(0, 3, 0.01, "suffix:s") var aim_time: float = 0.45
@export_range(0, 3, 0.01, "suffix:s") var dash_time: float = 0.32
@export_range(0, 3000, 10, "suffix:px/s") var dash_speed: float = 760.0
@export_range(0, 3, 0.01, "suffix:s") var rest_time: float = 0.6


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	var near: bool = to.length() < sight
	var mode: StringName = e.state.get("mode", &"stalk")
	if e.confused():
		e.tell = 0.0
		e.state.mode = &"stalk"
		Motions.go_home(e, speed, 2.0, delta)
		Motions.cap(e, speed, 1.0)
		return
	e.state.t = e.state.get("t", 0.0) - delta
	match mode:
		&"stalk":
			e.tell = 0.0
			if near:
				Motions.keep_distance(e, to, keep, speed, push, back, delta)
			else:
				Motions.go_home(e, speed, 2.0, delta)
			Motions.cap(e, speed, 1.0)
			if near and absf(to.length() - keep) < aim_within:
				_enter(e, &"aim", aim_time)
		&"aim":
			Motions.brake(e, 10.0, delta)
			e.tell = 1.0 - e.state.t / aim_time
			e.aim = to.normalized()
			if e.state.t <= 0.0:
				_enter(e, &"dash", dash_time)
				e.tell = 0.0
		&"dash":
			e.vel = e.aim * dash_speed
			if e.state.t <= 0.0:
				_enter(e, &"rest", rest_time)
		&"rest":
			Motions.brake(e, 4.0, delta)
			if e.state.t <= 0.0:
				_enter(e, &"stalk", 0.0)


func _enter(e: Enemy, mode: StringName, time: float) -> void:
	e.state.mode = mode
	e.state.t = time
	if mode == &"dash":
		e.vel = e.aim * dash_speed


func touched(e: Enemy) -> void:
	_enter(e, &"rest", rest_time)
