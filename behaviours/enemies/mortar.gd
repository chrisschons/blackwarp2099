@tool
class_name MortarBrain
extends EnemyBrain
## A fat toad that hops along the ground and lobs shells high over the terrain at where you are. A
## marker shows where each lands; there it bursts into a ring of shots.

@export_range(0, 10, 0.1, "suffix:s") var every: float = 2.8
@export_range(0, 3, 0.05, "suffix:s") var wind_up: float = 0.6
@export_range(1, 6, 1) var shells: int = 2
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
	e.fire -= delta
	e.tell = 0.0
	var on_ground: bool = e.state.get("ground", false)
	var vx: float = e.state.get("vx", 0.0)
	if on_ground:
		vx = 0.0
		if near and e.fire < wind_up:
			e.tell = 1.0 - maxf(0.0, e.fire) / wind_up
			if e.fire <= 0.0:
				e.fire = every
				e.state.kick = 1.0
				for i: int in shells:
					_lob(e, combat.player.position + Vector2((i - (shells - 1) * 0.5) * 190.0, 0) + combat.player.velocity * 0.3 * i)
		elif near:  # hops, now and then
			e.state.hop = float(e.state.get("hop", 0.6)) - delta
			if e.state.hop <= 0.0:
				e.state.hop = 1.4 + randf()
				vx = signf(to.x) * speed * (1.0 if absf(to.x) > 380.0 else -0.7)
				e.vel.y = -420.0
				e.position.y -= 4.0
	else:
		e.fire = maxf(e.fire, wind_up * 0.5)
	e.state.vx = vx
	var up: bool = e.vel.y < 0.0
	if up:  # rising: no ground check, or it would be pulled back down
		var solids: Solids = FoeKit.solids_of(e)
		e.vel.y += 1400.0 * delta
		var next: Vector2 = e.position + Vector2(vx, e.vel.y) * delta
		if solids != null and solids.has_point_fast(next + Vector2(signf(vx) * e.def.radius, 0)):
			next.x = e.position.x
		if solids != null and solids.has_point_fast(next - Vector2(0, e.def.radius)):
			next.y = e.position.y
			e.vel.y = 0.0
		e.position = next
		e.state.ground = false
	else:
		FoeKit.walk(e, vx, e.def.radius * 0.8, delta)
	e.state.kick = float(e.state.get("kick", 0.0)) * exp(-delta * 9.0)
	_shells(e, combat, delta)


func _lob(e: Enemy, target: Vector2) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	target = solids.push_out(target, 12.0) if solids != null else target
	var list: Array = e.state.get("shells", [])
	list.append({ "from": e.position - Vector2(0, e.def.radius), "to": target, "t": 0.0 })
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
	var squash: float = 1.0 + e.tell * 0.18 - float(e.state.get("kick", 0.0)) * 0.3
	for s: Dictionary in e.state.get("shells", []):
		var land: Vector2 = (s.to as Vector2) - e.position
		var k: float = s.t
		e.draw_arc(land, blast, 0.0, TAU, 28, Color(e.def.color, 0.35 + 0.5 * k), 3.0)
		e.draw_circle(land, blast * k, Color(e.def.color, 0.22))
		for i: int in 4:
			var d: Vector2 = Vector2.from_angle(TAU * i / 4.0 + t)
			e.draw_line(land + d * blast * 0.7, land + d * blast * 1.3, Color(e.def.color, 0.8), 3.0)
		FoeKit.disc(e, shell_at(s, k) - e.position, 13.0, col.darkened(0.2), 3.0)
	for s: float in [-1.0, 1.0]:  # haunches
		FoeKit.disc(e, Vector2(s * r * 0.95, r * 0.35), r * 0.45, col.darkened(0.35), 3.0)
	e.draw_set_transform(Vector2(0, r * 0.8), 0.0, Vector2(squash, 2.0 - squash))
	FoeKit.poly(e, [Vector2(-r * 1.2, 0), Vector2(-r, -r * 0.9), Vector2(-r * 0.45, -r * 1.35), Vector2(r * 0.45, -r * 1.35), Vector2(r, -r * 0.9), Vector2(r * 1.2, 0)], FoeKit.blink(col, e.tell), 3.0)
	FoeKit.poly(e, [Vector2(-r * 0.4, -r * 1.2), Vector2(-r * 0.5, -r * 1.85), Vector2(r * 0.5, -r * 1.85), Vector2(r * 0.4, -r * 1.2)], FoeKit.INK, 3.0)  # the barrel
	e.draw_line(Vector2(-r * 0.8, -r * 0.3), Vector2(r * 0.8, -r * 0.3), FoeKit.INK, 4.0)
	for s: float in [-1.0, 1.0]:
		FoeKit.eye(e, Vector2(s * r * 0.75, -r * 0.95), r * 0.26, Vector2.UP)
	e.draw_set_transform(Vector2.ZERO)
	return true
