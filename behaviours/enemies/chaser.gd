@tool
class_name ChaserBrain
extends EnemyBrain
## Chases you when it sees you and bites; goes home when you're far; wanders when confused.
## (content/entities/chaser.json steps.)

@export_range(0, 20, 0.1) var seek_push: float = 4.0
@export_range(0, 20, 0.1) var home_push: float = 4.0
@export_range(0, 3, 0.05) var speed_max: float = 1.6


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	var near: bool = to.length() < sight
	if e.confused():
		Motions.wander(e, speed, 3.0, 0.5, 0.5, delta)
		Motions.cap(e, speed, 1.0)
		return
	if near:
		Motions.seek(e, to, speed, seek_push, delta)
	else:
		Motions.go_home(e, speed, home_push, delta)
	Motions.cap(e, speed, speed_max)
