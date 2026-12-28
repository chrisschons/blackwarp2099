@tool
class_name EyeBossBrain
extends EnemyBrain
## The boss eye (plans/eyeballs.md EY5): big and slow, drifting round its spot, with two attacks
## while you're within sight. Both come faster with each retina lost (× rage per retina).
## - Shots, every `every` s, by turns: a burst (one retina, the next in turn, winds up and fires a
##   ring of `ring` small shots outward) or a volley (all retinas wind up together, then each fires
##   one big ring-shaped shot at you, `group_gap` s apart; fewer retinas, fewer shots).
## - Summons: every `summon_every` s the whole eye winds up (`tell`), then lets out a ring of
##   darter eyes or swarmer eyes round itself, by turns; never more than `most` out.

@export_range(0, 300, 1, "suffix:px") var drift: float = 30.0
@export_range(0.2, 1, 0.01) var rage: float = 0.75

@export_group("Shots")
@export_range(0, 30, 0.1, "suffix:s") var every: float = 2.2
@export_range(0, 3, 0.05, "suffix:s") var tell: float = 0.6
@export_range(1, 48, 1) var ring: int = 12
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 200.0
@export var shot: ProjectileDef
## The volley's big shot (a ring look), its speed, and the gap between retinas firing.
@export var big_shot: ProjectileDef
@export_range(0, 2000, 10, "suffix:px/s") var big_speed: float = 240.0
@export_range(0, 1, 0.01, "suffix:s") var group_gap: float = 0.16

@export_group("Summons")
@export_range(0, 60, 0.1, "suffix:s") var summon_every: float = 7.0
@export_range(0, 5, 0.05, "suffix:s") var summon_tell: float = 0.9
@export_range(0, 50, 1) var pack: int = 6
@export_range(0, 50, 1) var swarm: int = 10
@export_range(0, 100, 1) var most: int = 18
@export var pack_of: EnemyDef
@export var swarm_of: EnemyDef


func moves_itself() -> bool:
	return true


## A timer's length with `lost` retinas gone.
func faster(t: float, lost: int) -> float:
	return t * pow(rage, lost)


## A ring of n shot directions, turned by `turn` (radians).
static func ring_dirs(n: int, turn: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i: int in n:
		out.append(Vector2.from_angle(turn + TAU * i / n))
	return out


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var total: int = Eye.specs_of(e.def.eye).size() if e.def.eye != null else 1
	var left: int = e.eye.left() if e.eye != null else 0
	var lost: int = total - left
	e.state.drift = float(e.state.get("drift", 0.0)) + delta * (1.0 + 0.4 * lost)
	var dt: float = e.state.drift
	e.position = e.home + Vector2(sin(dt * 0.45) * drift, sin(dt * 0.8) * drift * 0.5)
	if e.eye == null or left == 0:
		return
	if combat.player.position.distance_to(e.position) >= sight or e.confused():
		e.state.seen = false
		e.tell = 0.0
		for i: int in left:
			e.eye.iris_tell(i, 0.0)
		return
	if not e.state.get("seen", false):  # you just came in: a moment's notice before each
		e.state.seen = true
		e.state.shot = maxf(float(e.state.get("shot", 0.0)), tell + 0.6)
		e.state.summon = maxf(float(e.state.get("summon", 0.0)), 3.0)
	_rings(e, delta, left, lost)
	_summons(e, combat, delta, lost)


## Every `every` s, by turns: a burst (one retina, the next in turn, winds up and fires a ring of
## small shots) or a volley (all of them wind up, then each fires one big ring shot at you,
## group_gap s apart).
func _rings(e: Enemy, delta: float, left: int, lost: int) -> void:
	var queue: Array = e.state.get("queue", [])
	if not queue.is_empty():  # a volley under way: the next retina fires when its turn comes
		var qt: float = float(e.state.get("q_t", 0.0)) - delta
		e.state.q_t = qt
		if qt <= 0.0:
			var i: int = mini(int(queue.pop_front()), left - 1)
			e.eye.iris_tell(i, 0.0)
			var from: Vector2 = e.eye.pupil_global(i)
			var aim: Vector2 = (Combat.current.player.global_position - from).normalized()
			e.shoot(big_shot if big_shot != null else shot, aim * big_speed, from - e.global_position)
			e.state.q_t = group_gap
		e.state.queue = queue
		return
	var volley: bool = int(e.state.get("volley", 0)) % 2 == 1
	var turn: int = int(e.state.get("turn_i", 0)) % left
	var t: float = float(e.state.get("shot", tell + 0.6)) - delta
	var k: float = 1.0 - t / tell if t < tell else 0.0
	for i: int in left:
		e.eye.iris_tell(i, k if volley or i == turn else 0.0)
	if t > 0.0:
		e.state.shot = t
		return
	e.state.shot = faster(every, lost)
	e.state.volley = int(e.state.get("volley", 0)) + 1
	if volley:
		var q: Array = []
		for i: int in left:
			q.append(i)
		e.state.queue = q
		e.state.q_t = 0.0
		return
	e.state.turn_i = turn + 1
	e.eye.iris_tell(turn, 0.0)
	var from: Vector2 = e.eye.pupil_global(turn) - e.global_position
	var spin: float = PI / ring * posmod(floori(float(e.state.get("volley", 0)) / 2.0), 2)
	for dir: Vector2 in ring_dirs(ring, spin):
		e.shoot(shot, dir * shot_speed, from)


func _summons(e: Enemy, combat: Combat, delta: float, lost: int) -> void:
	var t: float = float(e.state.get("summon", 3.0)) - delta
	e.tell = 1.0 - t / summon_tell if t < summon_tell else 0.0
	if t > 0.0:
		e.state.summon = t
		return
	e.state.summon = faster(summon_every, lost)
	e.tell = 0.0
	var out: Array = (e.state.get("out", []) as Array).filter(func(o: Variant) -> bool:
		return is_instance_valid(o) and (o as Enemy).alive())
	e.state.out = out
	var cap_: int = mini(DungeonRun.crowd(most), out.size() + DungeonRun.guardian_space())
	if out.size() >= cap_:
		return
	e.state.turn = not e.state.get("turn", false)
	var kind: EnemyDef = pack_of if e.state.turn else swarm_of
	if kind == null:
		return
	var n: int = mini(cap_ - out.size(), pack if e.state.turn else swarm)
	var holder: Node2D = e.get_parent() as Node2D
	for i: int in n:
		var a: float = TAU * i / n
		var o: Enemy = Enemy.new()
		o.def = kind
		o.respawns = false
		o.drops = false
		out.append(o)
		o.position = holder.to_local(e.global_position + Vector2.from_angle(a) * (e.def.radius + 24.0))
		holder.add_child(o)
		o.vel = Vector2.from_angle(a) * 260.0  # burst out of it
	combat.add_shake(5.0)
	combat.fx.ink(e.position, Vector2.ZERO, Fx.INK, 16, 1.5)
