@tool
class_name EnemyBrain
extends Resource
## An enemy's behaviour (the Godot version of the JS brain steps and behaviours). Subclasses keep
## their numbers as exported fields and override think(). `e.state` is that enemy's own memory.

## Its own speed (the motions' pushes and caps are multiples of it).
@export_range(0, 2000, 5, "suffix:px/s") var speed: float = 0.0
## Notices the player within this.
@export_range(0, 3000, 10, "suffix:px") var sight: float = 0.0


## One step. delta is the enemy's own time (slowed by ink, 0 when frozen).
func think(_e: Enemy, _combat: Combat, _delta: float) -> void:
	pass


## True if it moves itself (no drag, no velocity step, no pushing out of walls by Enemy).
func moves_itself() -> bool:
	return false


## It just hurt the player by touching them.
func touched(_e: Enemy) -> void:
	pass
