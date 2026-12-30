@tool
class_name GunshipBrain
extends BossBrain
## The Fleet. A flat flying platform. Turrets hang in a row along the bottom, a squad stands on top with two captains. It keeps above you and rakes the
## ground with its guns, one end to the other. Come up over the deck to get at the squad (they fly off by themselves when it goes down). Lose the
## guns and the deck and its reactor hangs open under it.

@export var shot: ProjectileDef
@export var shell: ProjectileDef
@export var trooper: EnemyDef
@export var captain: EnemyDef
@export_range(0, 12, 1) var guns: int = 6
@export_range(0, 12, 1) var troopers: int = 5
@export_range(0, 4, 1) var captains: int = 2
@export_range(50, 2000, 10, "suffix:px") var half: float = 430.0
@export_range(0, 1000, 10, "suffix:px") var above: float = 300.0
@export_range(0.001, 1, 0.005) var gun_health: float = 0.09
## Its hull takes this much of a hit while it has guns.
@export_range(0, 1, 0.05) var hull_takes: float = 0.3


func attacks() -> Array[StringName]:
	return [&"rake", &"volley", &"rake", &"shells"]


func draw_reach() -> float:
	return half + 120.0


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, status: bool) -> float:
	return dmg if status or guns_left(e).is_empty() else dmg * hull_takes


static func guns_left(e: Enemy) -> Array:
	return (e.state.get("guns", []) as Array).filter(func(g: Dictionary) -> bool: return piece_whole(g.piece))


func start(e: Enemy, combat: Combat) -> void:
	var list: Array = []
	for i: int in guns:
		list.append({ "x": lerpf(-half * 0.86, half * 0.86, i / maxf(1.0, guns - 1)), "a": PI / 2.0, "kick": 0.0, "piece": EnemyPart.make(e, 25.0, e.max_hp * gun_health, feel, burst_piece) })
	e.state.guns = list
	e.position.y = minf(e.position.y, combat.player.position.y - above)
	var n: int = troopers + captains
	for i: int in n:
		var big: bool = captains > 0 and i in ([n / 2] if captains == 1 else [1, n - 2])
		var def: EnemyDef = captain if big else trooper
		if def == null:
			continue
		var off: Vector2 = Vector2(lerpf(-half * 0.8, half * 0.8, i / maxf(1.0, n - 1)), -34.0 - def.radius * 1.5)
		var o: Enemy = spawn(e, def, e.position + off, Vector2.ZERO)
		TrooperBrain.post(o, e, off)


func begin(e: Enemy, _combat: Combat, attack: StringName) -> void:
	if guns_left(e).is_empty():
		attack = &"shells"
	e.state.next = 0.55
	e.state.from = 0.0 if randf() < 0.5 else 1.0
	go(e, attack, { &"rake": 2.4, &"volley": 1.8, &"shells": 1.6 }[attack])


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	var p: Vector2 = combat.player.position
	var want: Vector2 = Vector2(p.x + sin(e.clock * 0.5) * 210.0, p.y - above)
	e.vel = e.vel.lerp(((want - e.position) * 1.6).limit_length(speed), 1.0 - exp(-1.6 * delta))
	shift(e, e.vel * delta)


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	idle(e, combat, delta)
	var t: float = e.state.t
	var left: Array = guns_left(e)
	e.tell = clampf(1.0 - float(e.state.next) / 0.55, 0.0, 0.99) if e.state.next > 0.12 else 0.0
	e.state.next -= delta
	if e.state.next <= 0.0:
		match mode:
			&"rake":  # one end to the other, straight down
				e.state.next = 0.07
				var u: float = 1.0 - t / 1.85
				var at: float = absf(float(e.state.from) - clampf(u, 0.0, 1.0)) * maxf(0.0, left.size() - 1)
				if not left.is_empty():
					_fire(e, left[clampi(roundi(at), 0, left.size() - 1)], shot, 520.0, 0.09)
			&"volley":  # all of them at you
				e.state.next = 0.5
				for g: Dictionary in left:
					_fire(e, g, shot, 420.0, 0.03)
			&"shells":
				e.state.next = 0.4
				FoeKit.fan(e, shell, 3, 0.7, 330.0, (combat.player.position - e.position).normalized(), Vector2(0, 50.0))
	if t <= 0.0:
		rest(e)


func _fire(e: Enemy, g: Dictionary, def: ProjectileDef, fast: float, off: float) -> void:
	var d: Vector2 = Vector2.from_angle(float(g.a) + randf_range(-off, off))
	g.kick = 1.0
	e.shoot(def, d * fast, Vector2(g.x, 50.0) + d * 30.0)


func always(e: Enemy, combat: Combat, delta: float) -> void:
	var pts: PackedVector2Array = []
	var radii: PackedFloat32Array = []
	for i: int in 11:
		pts.append(e.position + Vector2(lerpf(-half, half, i / 10.0), 0))
		radii.append(34.0)
	e.parts = pts
	e.part_radius = radii
	for g: Dictionary in e.state.guns:
		if not piece_whole(g.piece):
			continue
		var at: Vector2 = e.position + Vector2(g.x, 50.0)
		(g.piece as EnemyPart).position = at
		g.kick = move_toward(g.kick, 0.0, delta * 8.0)
		var want: float = PI / 2.0 if e.state.mode == &"rake" else clampf((combat.player.position - at).angle(), 0.12, PI - 0.12) if combat.player.position.y > at.y else PI / 2.0
		g.a = rotate_toward(g.a, want, 2.6 * delta)


func died(e: Enemy, combat: Combat) -> void:
	for i: int in 7:
		var at: Vector2 = e.position + Vector2(lerpf(-half, half, i / 6.0), 0)
		combat.fx.ring(at, 90.0, FoeArt.HOT)
		combat.fx.sparks(at, FoeArt.HOT, 8, 1.5)
	combat.add_shake(10.0)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	for g: Dictionary in e.state.get("guns", []):  # the guns, under everything
		var at: Vector2 = Vector2(g.x, 50.0)
		if not piece_whole(g.piece):
			FoeKit.poly(e, FoeArt.put([Vector2(-14, -16), Vector2(12, -16), Vector2(7, 4), Vector2(-3, -4), Vector2(-9, 8)], at), FoeKit.INK, 2.0)
			var u: float = fmod(t * 0.8 + g.x * 0.01, 1.0)
			e.draw_circle(at + Vector2(sin(g.x) * 9.0, 10.0 - u * 40.0), 7.0 + 12.0 * u, Color(0.1, 0.09, 0.13, 0.5 * (1.0 - u)))
			continue
		var d: Vector2 = Vector2.from_angle(g.a)
		var c: Color = Color.WHITE if (g.piece as EnemyPart).flash > 0.0 else FoeArt.STEEL_LIGHT
		var back: Vector2 = -d * 9.0 * float(g.kick)
		for s: float in [-6.0, 6.0]:
			e.draw_line(at + d.orthogonal() * s, at + d * 42.0 + d.orthogonal() * s + back, FoeKit.INK, 13.0)
			e.draw_line(at + d.orthogonal() * s, at + d * 39.0 + d.orthogonal() * s + back, c, 6.0)
		FoeKit.disc(e, at, 24.0, FoeKit.blink(c.lerp(col, 0.4), e.tell), 4.0)
		e.draw_circle(at, 9.0, Color("#ff4f5e"))
	if guns_left(e).is_empty() and e.state.has("guns"):  # the reactor
		FoeArt.box(e, Vector2(0, 44), Vector2(62, 26), FoeKit.INK)
		FoeKit.disc(e, Vector2(0, 46), 30.0 + 4.0 * sin(t * 12.0), Color("#7fe3ff"), 5.0)
		e.draw_circle(Vector2(0, 46), 14.0, Color.WHITE)
	var hull: PackedVector2Array = [Vector2(-half - 70, -22), Vector2(half + 70, -22), Vector2(half + 34, 20), Vector2(half - 30, 38), Vector2(-half + 30, 38), Vector2(-half - 34, 20)]
	FoeKit.poly(e, hull, col, 6.0)
	e.draw_rect(Rect2(-half - 66, -28, (half + 66) * 2.0, 11), FoeKit.INK)
	e.draw_rect(Rect2(-half - 63, -26, (half + 63) * 2.0, 6), FoeArt.STEEL_LIGHT)
	for i: int in 9:
		var x: float = lerpf(-half, half, i / 8.0)
		e.draw_line(Vector2(x - 12, -14), Vector2(x + 6, 32), FoeKit.INK, 3.0)
	for i: int in 6:  # stripes
		e.draw_colored_polygon(FoeArt.put([Vector2(0, 0), Vector2(16, 0), Vector2(6, 14), Vector2(-10, 14)], Vector2(-half * 0.3 + i * 34.0, 6)), Color("#ffd447"))
	for s: float in [-1.0, 1.0]:  # lift engines on the ends
		var at: Vector2 = Vector2(s * (half + 26.0), 26.0)
		var far: float = 60.0 + 18.0 * sin(t * 38.0 + s)
		e.draw_colored_polygon([at + Vector2(-20, 10), at + Vector2(20, 10), at + Vector2(0, far)], FoeArt.HOT)
		FoeArt.box(e, at, Vector2(30, 18), FoeArt.STEEL, 0.0, 5.0)
	return true
