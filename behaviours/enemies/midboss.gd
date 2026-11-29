@tool
class_name MidbossBrain
extends EnemyBrain
## Hovers, drifting slowly round its spot. When you're near, every `every` it swells (a warning)
## and lets out a pack of darters or a cloud of swarmers, by turns; never more than `most` out.
## Below half health it's enraged: glows red, drifts faster and further, lets out twice as many.
## (Port of enemies.js midboss.)

@export_range(0, 30, 0.1, "suffix:s") var every: float = 6.0
@export_range(0, 5, 0.05, "suffix:s") var tell: float = 0.9
@export_range(0, 50, 1) var pack: int = 6
@export_range(0, 50, 1) var swarm: int = 10
@export_range(0, 100, 1) var most: int = 18
@export var pack_of: EnemyDef
@export var swarm_of: EnemyDef


func moves_itself() -> bool:
	return true


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var rage: bool = e.hp < e.def.hp / 2.0
	if rage and not e.state.get("rage", false):
		Sfx.play(&"enrage", e.position)
	e.state.rage = rage
	e.state.drift = e.state.get("drift", 0.0) + delta * (2.6 if rage else 1.0)
	var wide: float = 1.8 if rage else 1.0
	e.position = e.home + Vector2(sin(e.state.drift * 0.5) * 40.0, sin(e.state.drift * 0.9) * 24.0) * wide
	release(e, combat, delta, 2.0 if rage else 1.0)


## The waves (shared with TendrilBrain): when you're within sight, every `every` (the first 2.5 s
## after you arrive) a tell, then a pack of darters or a cloud of swarmers by turns, × mult, never
## more than most × mult out.
func release(e: Enemy, combat: Combat, delta: float, mult: float) -> void:
	if combat.player.position.distance_to(e.position) >= sight:
		e.tell = 0.0
		e.state.seen = false
		return
	if not e.state.get("seen", false):
		e.state.seen = true
		e.fire = 2.5  # the first wave comes soon after you arrive
	e.fire -= delta
	e.tell = 1.0 - e.fire / tell if e.fire < tell else 0.0
	if e.fire > 0.0:
		return
	e.fire = every
	e.tell = 0.0
	var out: Array = (e.state.get("out", []) as Array).filter(func(o: Variant) -> bool:
		return is_instance_valid(o) and (o as Enemy).alive())
	e.state.out = out
	var live: int = out.size()
	var cap_: int = roundi(most * mult)
	if live >= cap_:
		return  # enough out already
	e.state.turn = not e.state.get("turn", false)
	var kind: EnemyDef = pack_of if e.state.turn else swarm_of
	var n: int = mini(cap_ - live, roundi((pack if e.state.turn else swarm) * mult))
	for i: int in n:
		var a: float = TAU * i / n
		var o: Enemy = Enemy.new()
		o.def = kind
		o.respawns = false
		o.drops = false
		out.append(o)
		var holder: Node2D = spawn_parent(e)
		o.position = holder.to_local(e.global_position + Vector2.from_angle(a) * (e.def.radius + 20.0))
		holder.add_child(o)
		o.vel = Vector2.from_angle(a) * 260.0  # burst out of it
	combat.add_shake(4.0)
	combat.fx.ink(e.position, Vector2.ZERO, e.def.color, 14, 1.4)


## Where the waves go (next to it).
func spawn_parent(e: Enemy) -> Node2D:
	return e.get_parent() as Node2D
