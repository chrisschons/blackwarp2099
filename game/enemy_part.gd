@tool
class_name EnemyPart
extends Enemy
## A piece of an enemy that's hit apart from its body (the Strider's leg joints, the Discus's disc in the
## air): an Enemy, so every weapon, blast and status works on it, but it doesn't think, move, draw, drop
## anything or count as an enemy (is_foe). Its owner's brain moves it (`position`) and draws it, and hears of hits.
## Gone when its owner dies.
##   var part: EnemyPart = EnemyPart.make(e, 18.0, 40.0, _on_part_hit, _on_part_broken)

## Whose it is.
var whole: Enemy
## A hit on it: (part, damage, n, source, status) → the damage it takes itself (0: blocked, no flash). Not set: all of it.
var on_hit: Callable
## Its health ran out: (part). It's freed after.
var on_broken: Callable


## Hits on a part go to its owner's `on_hit`.
class PartBrain extends EnemyBrain:
	func guard(e: Enemy, dmg: float, n: Vector2, source: HitSource, status: bool) -> float:
		var part: EnemyPart = e as EnemyPart
		return part.on_hit.call(part, dmg, n, source, status) if part.on_hit.is_valid() else dmg


## A new part of `of`, joining at the end of the frame. `hp_` as it is (work it out from the owner's max_hp, and
## it's tougher in deeper dungeons too). INF: it can't be broken.
static func make(of: Enemy, radius: float, hp_: float, hit: Callable = Callable(), broken: Callable = Callable()) -> EnemyPart:
	var p: EnemyPart = EnemyPart.new()
	p.def = EnemyDef.new()
	p.def.name = of.def.name
	p.def.color = of.def.color
	p.def.radius = radius
	p.def.hp = minf(hp_, 1.0e9)
	p.def.mass = 0.0
	p.def.brain = PartBrain.new()
	p.whole = of
	p.on_hit = hit
	p.on_broken = broken
	p.respawns = false
	p.drops = false
	p.position = of.position
	of.get_parent().add_child.call_deferred(p)
	return p


func is_foe() -> bool:
	return false


func alive() -> bool:
	return dead <= 0.0 and is_instance_valid(whole) and whole.alive()


func _spawn() -> void:
	super._spawn()
	max_hp = def.hp  # (not scaled again)
	hp = max_hp


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or Combat.frozen():
		return
	if not alive():
		queue_free()
		return
	flash = maxf(0.0, flash - delta)
	_tick_statuses(delta, Combat.current)


func die() -> void:
	statuses.clear()
	dead = INF
	if on_broken.is_valid() and is_instance_valid(whole):
		on_broken.call(self)
	queue_free()


func _draw() -> void:
	pass
