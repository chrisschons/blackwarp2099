@tool
class_name TendrilBrain
extends MidbossBrain
## A planet core tendril's waves (TendrilTarget): the midboss's rules (when you're near, every
## `every` a tell, then darters or swarmers by turns, never more than `most` out), but it doesn't
## move, and instead of doubling below half health the waves and the cap grow as it's hurt:
## × mult_for(hp share), 1 at full health up to max_mult near dead.

@export_range(1, 5, 0.05) var max_mult: float = 2.0


func think(e: Enemy, combat: Combat, delta: float) -> void:
	release(e, combat, delta, mult_for(e.hp / maxf(e.def.hp, 0.001), max_mult))


## × this at `share` of its hp left: 1 at full, max_mult at none, straight between.
static func mult_for(share: float, max_mult_: float) -> float:
	return lerpf(max_mult_, 1.0, clampf(share, 0.0, 1.0))


## The area's Enemies node (with the waves'), else the area.
func spawn_parent(e: Enemy) -> Node2D:
	var area: Node = Area.current(e)
	if area == null:
		return e.get_parent() as Node2D
	var holder: Node2D = area.get_node_or_null(^"Enemies") as Node2D
	return holder if holder != null else area as Node2D
