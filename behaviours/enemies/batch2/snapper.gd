@tool
class_name SnapperBrain
extends CycleBrain
## The Overgrowth. A flytrap on a long stem. The head sways after you, gapes, and lunges; if it closes on you it holds on and
## chews till you mash loose. The head is what you shoot; missing leaves it stretched out for a moment.

@export_range(0, 2000, 10, "suffix:px") var stem_long: float = 380.0
@export_range(0, 5, 0.05, "suffix:s") var lunge: float = 0.22
@export_range(0, 5, 0.05, "suffix:s") var hangs: float = 0.9
@export_range(1, 60, 1) var presses: int = 8
@export_range(0, 20, 0.1, "suffix:s") var holds: float = 4.0
@export_range(0.1, 5, 0.05, "suffix:s") var chews: float = 1.1


func draw_reach() -> float:
	return stem_long + 60.0


func can(e: Enemy, _combat: Combat, _to: Vector2) -> bool:
	return (Combat.current.player.position - _root(e)).length() < stem_long * 1.15


## Its roots: where it was planted.
func _root(e: Enemy) -> Vector2:
	if not e.state.has("root"):
		e.state.root = e.position
		FoeArt.up_of(e)
	return e.state.root


func always(e: Enemy, combat: Combat, _to: Vector2, delta: float) -> void:
	var root: Vector2 = _root(e)
	var up: Vector2 = e.state.up
	var to: Vector2 = combat.player.position - root
	if e.state.get("has", false):
		return
	if not busy(e):
		var rest: Vector2 = root + up * stem_long * 0.42 + to.limit_length(90.0) + up.orthogonal() * sin(e.clock * 1.7) * 26.0
		if e.tell > 0.0:
			rest -= to.normalized() * 60.0 * e.tell
		e.position = e.position.lerp(rest, 1.0 - exp(-delta * 5.0))
		e.aim = e.aim.slerp((combat.player.position - e.position).normalized(), minf(1.0, 7.0 * delta)).normalized()
	e.state.open = move_toward(float(e.state.get("open", 0.2)), maxf(0.15 + 0.1 * sin(e.clock * 3.0), e.tell), delta * 6.0) if not busy(e) else float(e.state.open)


func begin(e: Enemy, combat: Combat, _to: Vector2) -> float:
	var root: Vector2 = _root(e)
	e.state.go = root + (combat.player.position - root).limit_length(stem_long)
	e.state.was = e.position
	Sfx.play(&"release", e.position)
	return lunge + hangs


func act(e: Enemy, combat: Combat, _to: Vector2, delta: float) -> void:
	var p: Player = combat.player
	if e.state.get("has", false):
		if not p.grip.held_by(e):
			stop(e)
			return
		e.state.act = 1.0
		e.state.open = 0.18 + 0.18 * absf(sin(e.clock * 12.0))
		var home_: Vector2 = _root(e) + (e.state.up as Vector2) * stem_long * 0.5
		e.position = e.position.lerp(home_, 1.0 - exp(-delta * 3.0)) + Vector2(sin(e.clock * 40.0), 0) * 1.5
		p.position = e.position + e.aim * e.def.radius * 0.9
		p.velocity = Vector2.ZERO
		e.state.bite = float(e.state.get("bite", 0.0)) - delta
		if e.state.bite <= 0.0:
			e.state.bite = chews
			combat.hurt_player(e.aim)
		return
	var t: float = since(e)
	if t < lunge:
		var u: float = t / lunge
		e.position = (e.state.was as Vector2).lerp(e.state.go, u * u)
		if p.position.distance_to(e.position + e.aim * e.def.radius) < e.def.radius * 1.2 + p.radius():
			e.state.open = 0.0
			if HeldLook.grab(e, HeldLook.Kind.VINES, presses, holds, FoeArt.LEAF):
				e.state.has = true
				e.state.bite = 0.35
	else:
		e.state.open = 0.0


func done(e: Enemy, _combat: Combat) -> void:
	if Combat.current.player.grip.held_by(e):
		Combat.current.player.grip.let_go()
	e.state.has = false


func draw(e: Enemy, col: Color, _ink: Color, _t: float) -> bool:
	var r: float = e.def.radius
	if not e.state.has("root"):
		return true
	var root: Vector2 = (e.state.root as Vector2) - e.position
	var up: Vector2 = e.state.up
	for i: int in 4:
		FoeArt.leaf(e, root, up.angle() + (i - 1.5) * 0.75, r * 2.0, r * 0.9, FoeArt.LEAF.darkened(0.12 * (i % 2)))
	FoeArt.stem(e, root, -e.aim * r * 0.2, 46.0 * sin(e.clock * 1.3) * (0.2 if busy(e) else 1.0), r * 0.34, r * 0.24)
	for i: int in 3:
		FoeKit.poly(e, FoeArt.put([Vector2(0, -5), Vector2(15, 0), Vector2(0, 5)], root * (0.3 + 0.2 * i), up.angle() + (1.2 if i % 2 == 0 else -1.2)), FoeKit.CREAM, 2.0)
	FoeArt.jaws(e, -e.aim * r * 0.7, e.aim.angle(), r * 1.05, float(e.state.get("open", 0.2)), FoeKit.blink(col, e.tell))
	return true
