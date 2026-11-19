@tool
class_name HoverBrain
extends EnemyBrain
## Drifts round its home on a looping path (a figure-eight when y's rate is twice x's). The drifter.

## Path size (x, y) around home.
@export var size: Vector2 = Vector2(120, 50)
## Speed round the path on each axis, in radians per second.
@export var rate: Vector2 = Vector2(0.7, 1.4)
## How hard it pulls back onto the path.
@export_range(0, 20, 0.1) var pull: float = 4.0


func think(e: Enemy, _combat: Combat, delta: float) -> void:
	var target: Vector2 = e.home + Vector2(sin(e.clock * rate.x) * size.x, sin(e.clock * rate.y) * size.y)
	e.vel += (target - e.position) * pull * delta
