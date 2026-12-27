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


## A hit is landing: what it really does (0: nothing, it was blocked). `n`: which way the hit goes.
## `source`: who did it (null: a status). Shields break here (source.heavy).
func guard(_e: Enemy, dmg: float, _n: Vector2, _source: HitSource, _status: bool) -> float:
	return dmg


## It just died, before it's freed. (Add anything new with EnemyBrain.spawn.)
func died(_e: Enemy, _combat: Combat) -> void:
	pass


## Draws it, in its own coordinates; true: done (its def's Look isn't used). `col`: its colour now
## (white while flashing).
func draw(_e: Enemy, _col: Color, _ink: Color, _t: float) -> bool:
	return false


## How far outside its body it draws (beams, shells): it's still redrawn this far off screen.
func draw_reach() -> float:
	return 0.0


## A new enemy from this one (a piece of it, or something it lets out), at world point `at`. It joins
## at the end of the frame, so a blast going through the list of enemies doesn't meet it.
static func spawn(from: Enemy, def: EnemyDef, at: Vector2, vel: Vector2) -> Enemy:
	var o: Enemy = Enemy.new()
	o.def = def
	o.respawns = false
	o.drops = from.drops
	o.hunts = true
	var holder: Node2D = from.get_parent() as Node2D
	var room: Area = Area.current(from)
	var p: Vector2 = room.solids.push_out(at, def.radius) if room != null else at
	o.position = holder.to_local(p)
	o.vel = vel
	holder.add_child.call_deferred(o)
	return o


## It just hurt the player by touching them.
func touched(_e: Enemy) -> void:
	pass
