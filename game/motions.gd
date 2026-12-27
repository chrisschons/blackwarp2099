class_name Motions
extends RefCounted
## Small pieces of movement for any enemy (port of game/motions.js). Each pushes e.vel; `speed` is
## the body's own speed (pushes and caps are multiples of it).


## Accelerate toward `to` (a direction × distance from the enemy).
static func seek(e: Enemy, to: Vector2, speed: float, push: float, delta: float) -> void:
	e.vel += to.normalized() * speed * push * delta


## Head back to where it started, unless it's within `slack` of it.
static func go_home(e: Enemy, speed: float, push: float, delta: float, slack: float = 20.0) -> void:
	var h: Vector2 = e.home - e.position
	if h.length() > slack:
		e.vel += h.normalized() * speed * push * delta


## Close in to `keep` away; back off (at `back` of the push) when nearer.
static func keep_distance(e: Enemy, to: Vector2, keep: float, speed: float, push: float, back: float, delta: float) -> void:
	var want: float = 1.0 if to.length() > keep else -back
	e.vel += to.normalized() * speed * push * want * delta


## Circle the target at `ring`: `around` pushes it round, `pull` in or out to the ring. Which way
## round is picked once, at random.
static func circle(e: Enemy, to: Vector2, ring: float, speed: float, around: float, pull: float, delta: float) -> void:
	if not e.state.has("spin"):
		e.state.spin = 1.0 if randf() < 0.5 else -1.0
	var d: float = maxf(to.length(), 0.001)
	var dir: Vector2 = to / d
	var tangent: Vector2 = Vector2(-dir.y, dir.x) * e.state.spin
	var p: float = (d - ring) / ring
	e.vel += (tangent * speed * around + dir * p * speed * pull) * delta


## Pick a direction, hold it for a while (min + up to `plus`), pick another.
static func wander(e: Enemy, speed: float, push: float, hold_min: float, hold_plus: float, delta: float) -> void:
	if e.state.get("wander_t", 0.0) <= 0.0:
		e.state.wander_t = hold_min + randf() * hold_plus
		e.state.wander_a = randf() * TAU
	e.state.wander_t -= delta
	e.vel += Vector2.from_angle(e.state.wander_a) * speed * push * delta


## A jittery, buzzing flight.
static func jitter(e: Enemy, amount: float, delta: float) -> void:
	e.vel += Vector2(randf() - 0.5, randf() - 0.5) * amount * delta


## Keep a little apart from others of its own kind.
static func separate(e: Enemy, others: Array[Enemy], within: float, push: float, delta: float) -> void:
	for o: Enemy in _kin(e, others):
		if o == e or not o.alive():
			continue
		var away: Vector2 = e.position - o.position
		var od: float = away.length()
		if od > 0.0 and od < within:
			e.vel += away / od * push * delta


static var _kinds: Dictionary = {}  ## EnemyDef → the enemies of that kind, sorted out once a tick
static var _kinds_of: Array[Enemy] = []
static var _kinds_tick: int = -1
static var _kinds_size: int = -1


## The ones of its own kind in `others` (it too). A crowd each looking through the whole crowd added up.
static func _kin(e: Enemy, others: Array[Enemy]) -> Array[Enemy]:
	var tick: int = Engine.get_physics_frames()
	if tick != _kinds_tick or others.size() != _kinds_size or not is_same(others, _kinds_of):
		_kinds_tick = tick
		_kinds_size = others.size()
		_kinds_of = others
		_kinds.clear()
		for o: Enemy in others:
			if not _kinds.has(o.def):
				_kinds[o.def] = [] as Array[Enemy]
			(_kinds[o.def] as Array[Enemy]).append(o)
	return _kinds.get(e.def, [] as Array[Enemy])


## Never faster than k × speed.
static func cap(e: Enemy, speed: float, k: float) -> void:
	e.vel = e.vel.limit_length(speed * k)


## Slow to a stop.
static func brake(e: Enemy, drag: float, delta: float) -> void:
	e.vel *= exp(-delta * drag)
