@tool
class_name BossBrain
extends EnemyBrain
## What the big bosses share: one attack at a time out of a list, a rest between, and getting quicker
## below half health. `e.state.mode` is what it's doing, `e.state.t` the seconds left of it. A subclass
## lists its attacks (their starting modes) and does each in act(), which ends with rest().

## Between attacks.
@export_range(0, 10, 0.1, "suffix:s") var every: float = 1.6
## Below half health, its rests are this much shorter.
@export_range(0.2, 1, 0.01) var rage: float = 0.6


func moves_itself() -> bool:
	return true


## Its attacks, in the order they come.
func attacks() -> Array[StringName]:
	return []


## Setting up: its body, helpers.
func start(_e: Enemy, _combat: Combat) -> void:
	pass


## Between attacks: `mode` is &"rest".
func idle(_e: Enemy, _combat: Combat, _delta: float) -> void:
	pass


## The rest: one step of `mode`, with e.state.t counting down.
func act(_e: Enemy, _combat: Combat, _delta: float, _mode: StringName) -> void:
	pass


## Every step, whatever it's doing.
func always(_e: Enemy, _combat: Combat, _delta: float) -> void:
	pass


func think(e: Enemy, combat: Combat, delta: float) -> void:
	if not e.state.has("mode"):
		e.state.turn = 0
		start(e, combat)
		rest(e)
	e.state.t -= delta
	var mode: StringName = e.state.mode
	if mode == &"rest":
		e.tell = 0.0
		idle(e, combat, delta)
		if e.state.t <= 0.0 and not e.confused() and combat.player.position.distance_to(e.position) < sight:
			var list: Array[StringName] = attacks()
			begin(e, combat, list[int(e.state.turn) % list.size()])
			e.state.turn += 1
	else:
		act(e, combat, delta, mode)
	always(e, combat, delta)


## An attack is starting (it sets its first mode with go()).
func begin(e: Enemy, _combat: Combat, attack: StringName) -> void:
	go(e, attack, 1.0)


static func go(e: Enemy, mode: StringName, seconds: float) -> void:
	e.state.mode = mode
	e.state.t = seconds


func rest(e: Enemy) -> void:
	e.tell = 0.0
	go(e, &"rest", every * (rage if angry(e) else 1.0))


static func angry(e: Enemy) -> bool:
	return e.hp < e.max_hp * 0.5


## Eases toward a point (or the open air nearest it), at up to its speed × `k`.
func glide(e: Enemy, to: Vector2, delta: float, k: float = 1.0, ease_: float = 2.5) -> void:
	var want: Vector2 = ((open_point(e, to, e.def.radius * 0.7) - e.position) * 2.0).limit_length(speed * k)
	e.vel = e.vel.lerp(want, 1.0 - exp(-ease_ * delta))
	shift(e, e.vel * delta)


## Moves it, kept in the room. It goes through terrain: too big to find a way round, it'd get stuck.
static func shift(e: Enemy, by: Vector2) -> void:
	e.position += by
	FoeKit.keep_in(e, e.def.radius)


## A point in the open and in the room, near p.
static func open_point(e: Enemy, p: Vector2, r: float) -> Vector2:
	var room: Area = Area.current(e)
	if room == null:
		return p
	p = p.clamp(Vector2.ONE * r, room.size - Vector2.ONE * r)
	return room.solids.push_out(p, r)


## `a` toward `b`, the same whatever the frame rate.
static func toward(a: Vector2, b: Vector2, rate: float, delta: float) -> Vector2:
	return a.lerp(b, 1.0 - exp(-rate * delta))


# ---------------- pieces that can be shot off (EnemyPart) ----------------

## The whole feels a hit on one of its pieces as much. (A blast over several counts once.) For EnemyPart.make.
static func feel(part: EnemyPart, dmg: float, n: Vector2, source: HitSource, _status: bool = false) -> float:
	var e: Enemy = part.whole
	var tick: int = Engine.get_physics_frames()
	if tick != int(e.state.get("piece_tick", -1)) or e.state.piece_hit == part:
		e.state.piece_tick = tick
		e.state.piece_hit = part
		Combat.current.damage_enemy(e, dmg, n, 0.0, 0.0, 0.0, true, source, true)
	return dmg


static func burst_piece(part: EnemyPart) -> void:
	var combat: Combat = Combat.current
	combat.fx.sparks(part.position, part.def.color, 14, 1.5)
	combat.fx.ring(part.position, part.def.radius * 2.0, part.def.color)
	combat.add_shake(4.0)
	Sfx.play(&"ice_shatter", part.position)


## Is this piece still there?
static func piece_whole(part: Variant) -> bool:
	return is_instance_valid(part) and (part as EnemyPart).dead <= 0.0


## A piece hurts whoever it touches.
static func piece_touch(e: Enemy, combat: Combat, part: EnemyPart) -> void:
	if not e.confused() and part.touches(combat.player.position, combat.player.radius() + 2.0):
		var to: Vector2 = combat.player.position - part.position
		combat.hurt_player(to.normalized() if to.length() > 0.5 else Vector2.UP, e.def.touch_damage)
