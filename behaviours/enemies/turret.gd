@tool
class_name TurretBrain
extends EnemyBrain
## Stands still, aims at you, and fires every `every` with a warning `tell` while you're in range.
## (game/enemies/enemies.js turret; confused turrets just hold fire here.)

@export_range(0, 3000, 10, "suffix:px") var range_: float = 720.0
@export_range(0, 10, 0.05, "suffix:s") var every: float = 1.7
@export_range(0, 2, 0.05, "suffix:s") var tell: float = 0.35
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 300.0
@export var shot: ProjectileDef


func moves_itself() -> bool:
	return true


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	e.aim = to.normalized()
	if to.length() < range_ and not e.confused():
		e.fire -= delta
		e.tell = 1.0 - e.fire / tell if e.fire < tell else 0.0
		if e.fire <= 0.0:
			e.fire = every
			e.tell = 0.0
			e.shoot(shot, e.aim * shot_speed, e.aim * e.def.radius)
	else:
		e.fire = maxf(e.fire, tell + 0.2)  # a moment's notice when you come into range
		e.tell = 0.0
