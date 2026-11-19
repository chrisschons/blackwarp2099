@tool
class_name OrbiterBrain
extends EnemyBrain
## Circles you at a distance when it sees you, firing at you every so often with a warning flash;
## goes home when it loses you. (content/entities/orbiter.json steps.)

@export_range(0, 1000, 5, "suffix:px") var ring: float = 180.0
@export_range(0, 10, 0.1) var around: float = 3.0
@export_range(0, 10, 0.1) var pull: float = 4.0
## A shot every `every` × (vary_min + up to vary_plus), with a `tell` warning first.
@export_range(0, 10, 0.05, "suffix:s") var every: float = 2.2
@export_range(0, 2, 0.05) var vary_min: float = 0.8
@export_range(0, 2, 0.05) var vary_plus: float = 0.4
@export_range(0, 2, 0.05, "suffix:s") var tell: float = 0.4
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 240.0
@export var shot: ProjectileDef


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	if to.length() < sight and not e.confused():
		Motions.circle(e, to, ring, speed, around, pull, delta)
		e.fire -= delta
		e.tell = 1.0 - e.fire / tell if e.fire < tell else 0.0
		if e.fire <= 0.0:
			e.fire = every * (vary_min + randf() * vary_plus)
			e.tell = 0.0
			e.shoot(shot, to.normalized() * shot_speed)
	else:
		Motions.go_home(e, speed, 2.0, delta)
		e.tell = 0.0
	Motions.cap(e, speed, 1.0)
