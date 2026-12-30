@tool
class_name DreadnoughtBrain
extends BossBrain
## The Fleet. A warship wider than the screen, so the view pulls right out while it's here. It doesn't turn: it sails to and fro across the room, always side-on. Guns on the
## deck, guns under the keel, missile hatches, two engines and the great cannon in its bow, and every one of them can be shot off, and stops doing what it did. The hull hardly feels a
## thing till half of them are gone. Then the armour over its reactor falls away.

@export var shot: ProjectileDef
@export var shell: ProjectileDef
@export var torpedo: EnemyDef
@export_range(100, 4000, 10, "suffix:px") var half: float = 860.0
@export_range(0, 4000, 10, "suffix:px") var view: float = 1750.0
@export_range(0.001, 1, 0.005) var gun_health: float = 0.045
@export_range(0, 1, 0.01) var hull_takes: float = 0.1
@export_range(0, 200, 1, "suffix:px") var beam_width: float = 120.0

## Its fittings: kind, place (in halves along, px down), size.
const FIT: Array = [
	["gun", -0.66, -128.0, 40.0], ["gun", -0.36, -150.0, 40.0], ["gun", 0.3, -150.0, 40.0], ["gun", 0.6, -118.0, 40.0],
	["gun", -0.52, 152.0, 40.0], ["gun", -0.17, 172.0, 40.0], ["gun", 0.17, 172.0, 40.0], ["gun", 0.5, 142.0, 40.0],
	["hatch", -0.52, 10.0, 46.0], ["hatch", -0.28, 10.0, 46.0],
	["engine", -1.0, -56.0, 62.0], ["engine", -1.0, 66.0, 62.0],
	["bow", 0.95, 14.0, 74.0],
]


func attacks() -> Array[StringName]:
	return [&"guns", &"cannon", &"torpedoes", &"broadside", &"cannon"]


func draw_reach() -> float:
	return 4200.0


static func fittings(e: Enemy, kind: String = "") -> Array:
	return (e.state.get("fit", []) as Array).filter(func(f: Dictionary) -> bool: return (kind == "" or f.kind == kind) and piece_whole(f.piece))


## The reactor shows once half of its fittings are gone.
static func bare(e: Enemy) -> bool:
	return e.state.has("fit") and fittings(e).size() <= (e.state.fit as Array).size() / 2


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, status: bool) -> float:
	return dmg if status or bare(e) else dmg * hull_takes


func start(e: Enemy, _combat: Combat) -> void:
	var list: Array = []
	for f: Array in FIT:
		var tough: float = { "gun": 1.0, "hatch": 1.2, "engine": 1.5, "bow": 2.4 }[f[0]]
		list.append({ "kind": f[0], "off": Vector2(float(f[1]) * half, f[2]), "r": f[3], "a": 0.0, "kick": 0.0,
			"piece": EnemyPart.make(e, f[3], e.max_hp * gun_health * tough, feel, _lost) })
	e.state.fit = list
	e.state.way = 1.0
	BossZoom.set_view(e, view)


func _lost(part: EnemyPart) -> void:
	burst_piece(part)
	FoeBlast.burst(part.whole, part.position, 150.0, FoeArt.HOT, false, 0.0)
	if bare(part.whole) and not part.whole.state.get("opened", false):
		part.whole.state.opened = true
		Combat.current.add_shake(16.0)
		for i: int in 5:
			Combat.current.fx.ring(part.whole.position + Vector2((i - 2) * 70.0, 20.0), 160.0, FoeArt.HOT)


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	_sail(e, combat, delta)


## To and fro over the room, keeping you off its hull: it sits a little above or below you.
func _sail(e: Enemy, combat: Combat, delta: float, k: float = 1.0) -> void:
	var room: Area = Area.current(e)
	var p: Vector2 = combat.player.position
	if e.position.x > p.x + half * 0.55:
		e.state.way = -1.0
	elif e.position.x < p.x - half * 0.9:
		e.state.way = 1.0
	if not e.state.has("lane") or fmod(e.clock, 9.0) < delta:
		var roomy: bool = room == null or p.y > 760.0
		e.state.lane = -1.0 if roomy and (room == null or p.y > room.size.y - 760.0 or randf() < 0.6) else 1.0
	var engines: float = 0.35 + 0.325 * fittings(e, "engine").size()
	var want: Vector2 = Vector2(float(e.state.way) * speed * engines, clampf((p.y + float(e.state.lane) * 470.0 - e.position.y) * 0.7, -150.0, 150.0)) * k
	e.vel = e.vel.lerp(want, 1.0 - exp(-1.1 * delta))
	shift(e, e.vel * delta)


func begin(e: Enemy, _combat: Combat, attack: StringName) -> void:
	if attack == &"cannon" and fittings(e, "bow").is_empty():
		attack = &"guns"
	if attack == &"torpedoes" and fittings(e, "hatch").is_empty():
		attack = &"broadside"
	if attack == &"guns" and fittings(e, "gun").is_empty():
		attack = &"broadside"
	e.state.next = 0.4
	e.state.n = 0
	if attack == &"cannon":
		Sfx.play(&"charge", e.position)
	go(e, attack, { &"guns": 3.4, &"cannon": 4.0, &"torpedoes": 1.8, &"broadside": 2.6 }[attack])


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var t: float = e.state.t
	e.state.next -= delta
	match mode:
		&"guns":  # one after another along the ship, each at you
			_sail(e, combat, delta)
			var guns: Array = fittings(e, "gun")
			if e.state.next <= 0.0 and not guns.is_empty():
				e.state.next = 0.09
				var g: Dictionary = guns[(int(e.state.n) / 4) % guns.size()]
				e.state.n = int(e.state.n) + 1
				g.kick = 1.0
				var d: Vector2 = Vector2.from_angle(float(g.a) + randf_range(-0.05, 0.05))
				e.shoot(shot, d * 560.0, (g.off as Vector2) + d * 74.0)
		&"cannon":  # 1.6 s to get out of its way, then the beam, dipping and rising
			_sail(e, combat, delta, 0.25)
			if fittings(e, "bow").is_empty():
				rest(e)
				return
			if t > 2.4:
				e.tell = clampf(1.0 - (t - 2.4) / 1.6, 0.001, 0.99)
			else:
				if e.tell > 0.0:
					e.tell = 0.0
					combat.add_shake(12.0)
					Sfx.play(&"beast_shockwave", e.position)
				e.state.beam = 0.33 * sin((2.4 - t) * 2.0) * (1.0 if int(e.state.turn) % 2 == 0 else -1.0)
				var from: Vector2 = e.position + Vector2(half * 1.05, 14.0)
				var d: Vector2 = Vector2.from_angle(e.state.beam)
				e.state.far = 3600.0  # (nothing in here stops it)
				FoeKit.hurt_line(combat, from, from + d * float(e.state.far), beam_width * 0.45)
				if e.state.next <= 0.0:
					e.state.next = 0.1
					combat.add_shake(2.0)
		&"torpedoes":
			_sail(e, combat, delta, 0.6)
			var hatches: Array = fittings(e, "hatch")
			if e.state.next <= 0.0 and not hatches.is_empty() and int(e.state.n) < hatches.size() * 3:
				e.state.next = 0.22
				var h: Dictionary = hatches[int(e.state.n) % hatches.size()]
				e.state.n = int(e.state.n) + 1
				h.kick = 1.0
				spawn(e, torpedo, e.position + (h.off as Vector2) + Vector2(0, -150.0), Vector2(0, -200.0)).state.a = -PI / 2.0
				Sfx.play(&"release", e.position + (h.off as Vector2))
		&"broadside":  # the portholes, all along, with a gap to sit in
			_sail(e, combat, delta, 0.5)
			e.tell = clampf(1.0 - float(e.state.next) / 0.4, 0.001, 0.99)
			if e.state.next <= 0.0:
				e.state.next = 0.62
				e.state.n = int(e.state.n) + 1
				var down: float = signf(combat.player.position.y - e.position.y)
				var gap: int = clampi(roundi((combat.player.position.x - e.position.x) / (half * 0.15) + 5.5) + (1 if randf() < 0.5 else -2), 1, 9)
				for i: int in 12:
					if absi(i - gap) > 1:
						e.shoot(shell, Vector2(0, down * 360.0), Vector2((i - 5.5) * half * 0.15, down * 120.0))
				combat.add_shake(5.0)
				Sfx.play(&"release", e.position)
	if t <= 0.0:
		rest(e)


func always(e: Enemy, combat: Combat, delta: float) -> void:
	var pts: PackedVector2Array = []
	var radii: PackedFloat32Array = []
	for i: int in 13:
		var u: float = lerpf(-1.0, 1.0, i / 12.0)
		pts.append(e.position + Vector2(u * half, 0))
		radii.append(118.0 * (1.0 - 0.45 * pow(absf(u), 3.0)))
	e.parts = pts
	e.part_radius = radii
	for f: Dictionary in e.state.fit:
		if not piece_whole(f.piece):
			continue
		var at: Vector2 = e.position + (f.off as Vector2)
		(f.piece as EnemyPart).position = at
		f.kick = move_toward(f.kick, 0.0, delta * 6.0)
		if f.kind == "gun":
			var a: float = (combat.player.position - at).angle()
			var out: float = -PI / 2.0 if (f.off as Vector2).y < 0.0 else PI / 2.0
			a = out + clampf(angle_difference(out, a), -1.5, 1.5)
			f.a = rotate_toward(f.a, a, 2.4 * delta)


func died(e: Enemy, combat: Combat) -> void:
	for i: int in 16:
		var at: Vector2 = e.position + Vector2(randf_range(-half, half), randf_range(-110.0, 110.0))
		combat.after(i * 0.07, func() -> void:
			Combat.current.fx.ring(at, 170.0, FoeArt.HOT)
			Combat.current.fx.sparks(at, FoeArt.HOT, 14, 2.0)
			Combat.current.add_shake(8.0)
			Sfx.play(&"ice_shatter", at))


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var h: float = half
	var list: Array = e.state.get("fit", [])
	var mode: StringName = e.state.get("mode", &"rest")
	for f: Dictionary in list:
		if f.kind == "engine":
			var at: Vector2 = f.off
			if piece_whole(f.piece):
				var far: float = 170.0 + 40.0 * sin(t * 37.0 + at.y)
				e.draw_colored_polygon([at + Vector2(-30, -42), at + Vector2(-30, 42), at + Vector2(-30 - far, 0)], Color("#5fd0ff"))
				e.draw_colored_polygon([at + Vector2(-30, -20), at + Vector2(-30, 20), at + Vector2(-30 - far * 0.6, 0)], Color.WHITE)
			FoeArt.box(e, at, Vector2(58, 50), Color.WHITE if piece_whole(f.piece) and (f.piece as EnemyPart).flash > 0.0 else FoeArt.STEEL if piece_whole(f.piece) else FoeKit.INK, 0.0, 6.0)
			_wreck(e, f, t)
	for f: Dictionary in list:  # guns go behind the hull's edge
		if f.kind == "gun":
			_gun(e, f, col, t)
	# the bridge
	FoeKit.poly(e, [Vector2(-0.16 * h, -110), Vector2(-0.12 * h, -262), Vector2(0.03 * h, -262), Vector2(0.1 * h, -190), Vector2(0.16 * h, -110)], col.darkened(0.2), 7.0)
	FoeKit.poly(e, [Vector2(-0.02 * h, -244), Vector2(0.028 * h, -244), Vector2(0.076 * h, -196), Vector2(-0.02 * h, -196)], Color("#ffd447"), 5.0)
	e.draw_line(Vector2(-0.09 * h, -262), Vector2(-0.09 * h, -350), FoeKit.INK, 9.0)
	e.draw_circle(Vector2(-0.09 * h, -350), 10.0, Color("#ff4f5e") if fmod(t, 1.0) < 0.5 else FoeKit.INK)
	for i: int in 2:
		e.draw_arc(Vector2(-0.05 * h, -290 + 6 * i), 30.0 - 10.0 * i, PI + 0.4 * sin(t), TAU + 0.4 * sin(t), 10, FoeArt.STEEL_LIGHT, 5.0)
	var hull: PackedVector2Array = [Vector2(-1.0 * h, -96), Vector2(-0.8 * h, -122), Vector2(0.5 * h, -122), Vector2(0.86 * h, -76), Vector2(1.12 * h, -18), Vector2(1.0 * h, 52), Vector2(0.72 * h, 112), Vector2(0.4 * h, 146), Vector2(-0.6 * h, 146), Vector2(-0.84 * h, 116), Vector2(-1.0 * h, 100)]
	FoeKit.poly(e, hull, col, 9.0)
	FoeKit.poly(e, [Vector2(-1.0 * h, 40), Vector2(1.02 * h, 40), Vector2(0.72 * h, 108), Vector2(0.4 * h, 141), Vector2(-0.6 * h, 141), Vector2(-0.84 * h, 111), Vector2(-0.99 * h, 96)], col.darkened(0.35), 4.0)
	e.draw_line(Vector2(-0.98 * h, -58), Vector2(0.9 * h, -58), Color("#e8483c"), 13.0)
	for i: int in 9:  # plates
		var x: float = lerpf(-0.86, 0.72, i / 8.0) * h
		e.draw_line(Vector2(x, -116), Vector2(x + 14, 104), FoeKit.INK, 4.0)
	for i: int in 12:  # portholes
		var lit: bool = mode == &"broadside" and e.tell > 0.0
		FoeKit.disc(e, Vector2((i - 5.5) * h * 0.15, 76), 19.0, FoeKit.blink(Color("#ff8a3c"), e.tell) if lit else FoeKit.INK.lightened(0.15), 5.0)
	var eye: Vector2 = Vector2(0.83 * h, -20)  # nose art: teeth and an eye
	for i: int in 6:
		FoeKit.poly(e, [Vector2(0.68 * h + i * 36.0, 34), Vector2(0.68 * h + i * 36.0 + 30.0, 34), Vector2(0.68 * h + i * 36.0 + 15.0, 66)], FoeKit.CREAM, 3.0)
	FoeKit.eye(e, eye, 25.0, Combat.current.player.position - e.position - eye, col.darkened(0.3))
	for f: Dictionary in list:
		var at: Vector2 = f.off
		if f.kind == "hatch":
			FoeArt.box(e, at, Vector2(52, 38), FoeKit.INK.lightened(0.1) if not piece_whole(f.piece) else Color.WHITE if (f.piece as EnemyPart).flash > 0.0 else Color("#d8b03c"), 0.0, 6.0)
			if piece_whole(f.piece):
				for i: int in 3:
					e.draw_circle(at + Vector2((i - 1) * 32.0, 0), 12.0, FoeKit.INK if f.kick < 0.3 else Color.WHITE)
					e.draw_circle(at + Vector2((i - 1) * 32.0, 0), 6.0, Color("#e8483c"))
			_wreck(e, f, t)
	if bare(e):
		var c: Vector2 = Vector2(0.06 * h, 8)
		FoeKit.poly(e, FoeArt.put([Vector2(-1.5, -0.8), Vector2(-0.7, -1.1), Vector2(0.3, -0.85), Vector2(1.3, -1.0), Vector2(1.6, 0.2), Vector2(0.9, 0.95), Vector2(-0.4, 0.75), Vector2(-1.4, 0.9)], c, 0.0, 84.0), FoeKit.INK, 4.0)
		FoeKit.disc(e, c, 60.0 + 6.0 * sin(t * 9.0), Color("#7fe3ff") if e.flash <= 0.0 else Color.WHITE, 7.0)
		e.draw_circle(c, 32.0 + 6.0 * sin(t * 13.0), Color.WHITE)
		for i: int in 3:
			e.draw_arc(c, 76.0, t * 2.0 + TAU * i / 3.0, t * 2.0 + TAU * i / 3.0 + 1.2, 8, FoeArt.STEEL_LIGHT, 11.0)
	for f: Dictionary in list:
		if f.kind != "bow":
			continue
		var at: Vector2 = f.off
		var ok: bool = piece_whole(f.piece)
		FoeKit.poly(e, [at + Vector2(-90, -52), at + Vector2(70, -66), at + Vector2(112, -44), at + Vector2(112, 44), at + Vector2(70, 66), at + Vector2(-90, 52)], FoeArt.STEEL if ok else FoeKit.INK, 7.0)
		if not ok:
			_wreck(e, f, t)
			continue
		if (f.piece as EnemyPart).flash > 0.0:
			FoeKit.disc(e, at, 52.0, Color.WHITE, 5.0)
		var mouth: Vector2 = Vector2(h * 1.05 + 20.0, 14.0)
		if mode == &"cannon" and e.tell > 0.0:
			FoeKit.aim_line(e, mouth, mouth + Vector2(3000, 0), e.tell, Color("#7fe3ff"))
			e.draw_line(mouth, mouth + Vector2(3000, 0), Color("#7fe3ff", 0.12 + 0.12 * e.tell), beam_width * 0.9)
			for i: int in 8:
				var u: float = fmod(t * 1.8 + i * 0.125, 1.0)
				e.draw_circle(mouth + Vector2.from_angle(i * 2.4) * 170.0 * (1.0 - u), 9.0 * u + 2.0, Color.WHITE)
			FoeKit.disc(e, mouth, 14.0 + 42.0 * e.tell, Color("#c8f4ff"), 5.0)
		elif mode == &"cannon" and e.state.has("far"):
			var d: Vector2 = Vector2.from_angle(e.state.get("beam", 0.0))
			FoeKit.beam(e, mouth, mouth + d * float(e.state.far), beam_width, Color("#5fd0ff"), t)
		else:
			e.draw_circle(mouth - Vector2(16, 0), 28.0, FoeKit.INK)
	return true


func _gun(e: Enemy, f: Dictionary, col: Color, t: float) -> void:
	var at: Vector2 = f.off
	var up: float = signf(at.y)
	if piece_whole(f.piece):
		var d: Vector2 = Vector2.from_angle(f.a)
		var c: Color = Color.WHITE if (f.piece as EnemyPart).flash > 0.0 else FoeArt.STEEL_LIGHT
		for s: float in [-12.0, 12.0]:
			var a: Vector2 = at + d.orthogonal() * s
			var b: Vector2 = a + d * (78.0 - 18.0 * float(f.kick))
			e.draw_line(a, b, FoeKit.INK, 23.0)
			e.draw_line(a, b - d * 5.0, c, 12.0)
		FoeKit.disc(e, at, 42.0, c.lerp(col, 0.35), 6.0)
		e.draw_circle(at, 13.0, Color("#ff4f5e"))
	FoeArt.box(e, at - Vector2(0, up * 34.0), Vector2(50, 20), FoeArt.STEEL, 0.0, 5.0)
	_wreck(e, f, t)


## What's left where one was.
func _wreck(e: Enemy, f: Dictionary, t: float) -> void:
	if piece_whole(f.piece):
		return
	var at: Vector2 = f.off
	FoeKit.poly(e, FoeArt.put([Vector2(-1.0, 0.3), Vector2(-0.6, -0.7), Vector2(-0.1, -0.2), Vector2(0.4, -0.9), Vector2(1.0, 0.2), Vector2(0.3, 0.8), Vector2(-0.5, 0.7)], at, 0.0, float(f.r) * 0.85), FoeKit.INK, 3.0)
	for i: int in 3:
		var u: float = fmod(t * 0.7 + i / 3.0 + at.x * 0.013, 1.0)
		e.draw_circle(at + Vector2(-u * 60.0 + 8.0 * sin(i * 5.0 + t), -u * 110.0), 12.0 + 22.0 * u, Color(0.1, 0.09, 0.13, 0.6 * (1.0 - u)))
	e.draw_circle(at, 9.0 + 5.0 * sin(t * 23.0 + at.x), FoeArt.HOT)
