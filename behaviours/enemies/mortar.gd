@tool
class_name MortarBrain
extends EnemyBrain
## A launcher bolted to the ground: a fat barrel that turns to you and lobs shells high over the terrain at
## where you are, one after another. A marker shows where each lands; there it bursts into a ring of shots.

@export_range(0, 10, 0.1, "suffix:s") var every: float = 2.8
@export_range(0, 3, 0.05, "suffix:s") var wind_up: float = 0.6
@export_range(1, 6, 1) var shells: int = 3
@export_range(0, 3, 0.01, "suffix:s") var gap: float = 0.28
## A shell's time in the air.
@export_range(0.3, 5, 0.05, "suffix:s") var flight: float = 1.35
@export_range(0, 60, 1) var ring_shots: int = 10
@export_range(0, 1000, 10, "suffix:px/s") var shot_speed: float = 210.0
@export var shot: ProjectileDef
@export_range(0, 200, 5, "suffix:px") var blast: float = 46.0
const FALL: float = 900.0


func moves_itself() -> bool:
	return true


func draw_reach() -> float:
	return 1400.0


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	var near: bool = to.length() < sight and not e.confused()
	FoeKit.walk(e, 0.0, e.def.radius * 0.8, delta)  # (it stands where it is, or drops to the ground)
	e.fire -= delta
	e.tell = 0.0
	if near:
		e.state.turn = rotate_toward(float(e.state.get("turn", -PI / 2.0)), _launch(e, combat.player.position).angle(), 2.5 * delta)
	if near and e.state.get("ground", false):
		if e.fire < wind_up:
			e.tell = 1.0 - maxf(0.0, e.fire) / wind_up
			if e.fire <= 0.0:
				e.fire = every
				e.tell = 0.0
				e.state.left = shells
				e.state.next = 0.0
	else:
		e.fire = maxf(e.fire, wind_up)
	if int(e.state.get("left", 0)) > 0:  # thump, thump, thump
		e.state.next -= delta
		if e.state.next <= 0.0:
			var i: int = shells - int(e.state.left)
			e.state.left -= 1
			e.state.next = gap
			e.state.kick = 1.0
			var side: float = ([0.0, 1.0, -1.0, 2.0, -2.0, 3.0] as Array)[i % 6]
			_lob(e, combat.player.position + Vector2(side * 150.0, 0) + combat.player.velocity * 0.3 * i)
	e.state.kick = float(e.state.get("kick", 0.0)) * exp(-delta * 9.0)
	_shells(e, combat, delta)


## The way a shell leaves to come down on `target`.
func _launch(e: Enemy, target: Vector2) -> Vector2:
	return (target - _pivot(e)) / flight - Vector2(0, 0.5 * FALL * flight)


func _pivot(e: Enemy) -> Vector2:
	return e.position - Vector2(0, e.def.radius * 0.35)


func _lob(e: Enemy, target: Vector2) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	target = solids.push_out(target, 12.0) if solids != null else target
	var list: Array = e.state.get("shells", [])
	list.append({ "from": _pivot(e) + Vector2.from_angle(float(e.state.get("turn", -PI / 2.0))) * e.def.radius * 1.5, "to": target, "t": 0.0 })
	e.state.shells = list
	Sfx.play(&"enemy_shot", e.position)


## Where a shell is, k (0 → 1) through its flight.
func shell_at(s: Dictionary, k: float) -> Vector2:
	var rise: float = FALL * flight * flight / 8.0
	return (s.from as Vector2).lerp(s.to, k) - Vector2(0, 4.0 * k * (1.0 - k) * rise)


func _shells(e: Enemy, combat: Combat, delta: float) -> void:
	var list: Array = e.state.get("shells", [])
	for i: int in range(list.size() - 1, -1, -1):
		var s: Dictionary = list[i]
		s.t += delta / flight
		if s.t < 1.0:
			continue
		list.remove_at(i)
		FoeKit.ring(e, shot, ring_shots, shot_speed, randf(), (s.to as Vector2) - e.position)
		combat.fx.ring(s.to, blast * 1.4, e.def.color)
		FoeKit.hurt_line(combat, s.to, (s.to as Vector2) + Vector2(1, 0), blast)
		combat.add_shake(3.0)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	for s: Dictionary in e.state.get("shells", []):
		var land: Vector2 = (s.to as Vector2) - e.position
		var k: float = s.t
		e.draw_arc(land, blast, 0.0, TAU, 28, Color(e.def.color, 0.35 + 0.5 * k), 3.0)
		e.draw_circle(land, blast * k, Color(e.def.color, 0.22))
		for i: int in 4:
			var d: Vector2 = Vector2.from_angle(TAU * i / 4.0 + t)
			e.draw_line(land + d * blast * 0.7, land + d * blast * 1.3, Color(e.def.color, 0.8), 3.0)
		FoeKit.disc(e, shell_at(s, k) - e.position, 13.0, col.darkened(0.2), 3.0)
	var kick: float = e.state.get("kick", 0.0)
	var foot: float = r * 0.8
	for s: float in [-1.0, 1.0]:  # feet, bolted down
		FoeKit.poly(e, [Vector2(s * r * 0.5, foot - r * 0.5), Vector2(s * r * 1.35, foot - r * 0.18), Vector2(s * r * 1.45, foot), Vector2(s * r * 0.4, foot)], col.darkened(0.45), 3.0)
		e.draw_circle(Vector2(s * r * 1.12, foot - r * 0.1), r * 0.09, FoeKit.CREAM)
	e.draw_set_transform(Vector2(0, -r * 0.35), float(e.state.get("turn", -PI / 2.0)))
	var back: float = -r * 0.45 * kick
	var wide: float = r * (0.5 + 0.1 * e.tell)
	FoeKit.poly(e, [Vector2(back - r * 0.5, -r * 0.42), Vector2(back + r * 1.3, -r * 0.42), Vector2(back + r * 1.3, r * 0.42), Vector2(back - r * 0.5, r * 0.42)], FoeKit.blink(col, e.tell), 3.0)  # the barrel
	FoeKit.poly(e, [Vector2(back + r * 1.2, -wide), Vector2(back + r * 1.6, -wide), Vector2(back + r * 1.6, wide), Vector2(back + r * 1.2, wide)], col.darkened(0.3), 3.0)
	e.draw_line(Vector2(back + r * 0.5, -r * 0.4), Vector2(back + r * 0.5, r * 0.4), FoeKit.INK, 4.0)
	e.draw_set_transform(Vector2.ZERO)
	FoeKit.poly(e, [Vector2(-r * 0.95, foot - r * 0.1), Vector2(-r * 0.75, -r * 0.35), Vector2(-r * 0.3, -r * 0.62), Vector2(r * 0.3, -r * 0.62), Vector2(r * 0.75, -r * 0.35), Vector2(r * 0.95, foot - r * 0.1)], col.darkened(0.2), 3.0)  # its housing
	var look: Vector2 = (Combat.current.player.position - e.position).normalized() if Combat.current != null else Vector2.UP
	FoeKit.eye(e, Vector2(0, -r * 0.05), r * 0.34, look, col.darkened(0.45))
	return true
