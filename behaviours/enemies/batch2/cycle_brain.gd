@tool
class_name CycleBrain
extends EnemyBrain
## What the second batch's smaller enemies share: keep about `keep` from you, and every `every` seconds wind up
## (e.tell, 0 to 1), then do one thing. A subclass fills in begin() (the thing itself; how long it goes on, or 0
## if it's over at once), act() (each step while it goes on), and whatever else it does differently.

@export_range(0, 2000, 10, "suffix:px") var keep: float = 360.0
@export_range(0, 30, 0.1, "suffix:s") var every: float = 2.6
@export_range(0, 5, 0.05, "suffix:s") var wind_up: float = 0.7
## Rooted, on foot or steering itself: Enemy doesn't move it.
@export var stays: bool = false
@export var shot: ProjectileDef
@export_range(0, 3000, 10, "suffix:px/s") var shot_speed: float = 380.0


func moves_itself() -> bool:
	return stays


## Every step, whatever it's doing.
func always(_e: Enemy, _combat: Combat, _to: Vector2, _delta: float) -> void:
	pass


## Between attacks: how it gets about.
func cruise(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	if stays:
		return
	Motions.keep_distance(e, to, keep, speed, 3.0, 0.6, delta)
	e.vel += Vector2(0, cos(e.clock * 2.0)) * 60.0 * delta
	Motions.separate(e, combat.enemies, e.def.radius * 5.0, 700.0, delta)
	Motions.cap(e, speed, 1.0)


## May it start winding up now?
func can(_e: Enemy, _combat: Combat, to: Vector2) -> bool:
	return to.length() < sight


## The wind-up starts.
func wind(_e: Enemy, _combat: Combat, _to: Vector2) -> void:
	pass


## Each step of the wind-up.
func winding(e: Enemy, _combat: Combat, _to: Vector2, delta: float) -> void:
	Motions.brake(e, 5.0, delta)


## Do it. Returns the seconds it goes on for (0: done).
func begin(_e: Enemy, _combat: Combat, _to: Vector2) -> float:
	return 0.0


func act(e: Enemy, _combat: Combat, _to: Vector2, delta: float) -> void:
	Motions.brake(e, 5.0, delta)


## It went on for its time (or was cut short by a stun).
func done(_e: Enemy, _combat: Combat) -> void:
	pass


## Seconds into what it's doing.
static func since(e: Enemy) -> float:
	return float(e.state.get("long", 0.0)) - float(e.state.get("act", 0.0))


static func busy(e: Enemy) -> bool:
	return float(e.state.get("act", 0.0)) > 0.0


static func stop(e: Enemy) -> void:
	e.state.act = 0.0001


## Has `at` seconds into it just gone by? (For things that happen partway.)
static func passes(e: Enemy, at: float, delta: float) -> bool:
	var t: float = since(e)
	return t >= at and t - delta < at


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	always(e, combat, to, delta)
	if not e.alive():
		return
	if FoeKit.stunned(e, delta) or (e.confused() and busy(e)):
		if busy(e):
			e.state.act = 0.0
			done(e, combat)
		Motions.brake(e, 6.0, delta)
		e.tell = 0.0
		e.fire = wind_up + 0.4
		return
	if busy(e):
		e.state.act = float(e.state.act) - delta
		act(e, combat, to, delta)
		if e.state.act <= 0.0:
			e.state.act = 0.0
			e.fire = every
			done(e, combat)
		return
	if (to.length() > sight or e.confused()) and e.tell <= 0.0:
		if not stays:
			Motions.go_home(e, speed, 2.0, delta)
			Motions.cap(e, speed, 1.0)
		e.fire = maxf(e.fire, wind_up + 0.2)
		return
	e.fire -= delta
	if e.fire < wind_up and (e.tell > 0.0 or can(e, combat, to)):
		if e.tell <= 0.0:
			e.fire = wind_up
			wind(e, combat, to)
		e.tell = clampf(1.0 - e.fire / maxf(0.01, wind_up), 0.001, 1.0)
		winding(e, combat, to, delta)
		if e.fire <= 0.0:
			e.tell = 0.0
			var on: float = begin(e, combat, to)
			e.state.act = on
			e.state.long = on
			if on <= 0.0:
				e.fire = every
		return
	e.fire = maxf(e.fire, wind_up * 0.5)
	cruise(e, combat, to, delta)


## Moves an enemy that steers itself, out of terrain and inside the room.
static func shift(e: Enemy, by: Vector2) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	e.position += by
	if solids != null:
		e.position = solids.push_out(e.position, e.def.radius)
	FoeKit.keep_in(e, e.def.radius)
