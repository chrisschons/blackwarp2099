@tool
class_name SwarmBrain
extends EnemyBrain
## Seeks the player when seen (and not confused), else goes home; a jittery flight; keeps apart from
## its pack; capped speed. The swarmer.

@export_range(0, 20, 0.1) var seek_push: float = 5.0
@export_range(0, 5000, 50) var jitter: float = 2400.0
## Keeps this far from its pack.
@export_range(0, 200, 1, "suffix:px") var apart: float = 22.0
@export_range(0, 2000, 10) var apart_push: float = 600.0
## Top speed, as a multiple of `speed`.
@export_range(0, 3, 0.05) var speed_max: float = 1.3


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	if to.length() < sight and not e.confused():
		Motions.seek(e, to, speed, seek_push, delta)
	else:
		Motions.go_home(e, speed, 2.0, delta)
	Motions.jitter(e, jitter, delta)
	Motions.separate(e, combat.enemies, apart, apart_push, delta)
	Motions.cap(e, speed, speed_max)
