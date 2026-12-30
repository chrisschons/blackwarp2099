@tool
class_name SkywhaleBrain
extends BossBrain
## The Cold. A whale too big for the screen, so the view pulls out. It swims by, side-on, turns at the end of the room and comes back; it means you no harm till you hurt it, or so it
## looks. It sings (slow rings, very wide), blows (a fountain that comes down as drops), breathes in, and breaches: right down off the screen, then straight up through you. Crystals grow on its back.
## They're what hurts.

@export var drop: ProjectileDef
@export_range(100, 4000, 10, "suffix:px") var long: float = 640.0
@export_range(0, 4000, 10, "suffix:px") var view: float = 1600.0
@export_range(1, 20, 1) var crystals: int = 7
@export_range(0.001, 1, 0.005) var crystal_health: float = 0.085
@export_range(0, 1, 0.05) var hide_takes: float = 0.25


func attacks() -> Array[StringName]:
	return [&"sing", &"blow", &"breach", &"inhale"]


func draw_reach() -> float:
	return 2600.0


static func crystals_left(e: Enemy) -> Array:
	return (e.state.get("crystals", []) as Array).filter(piece_whole)


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, status: bool) -> float:
	return dmg if status or crystals_left(e).is_empty() else dmg * hide_takes


func start(e: Enemy, combat: Combat) -> void:
	e.state.way = FoeArt.side_of(combat.player.position - e.position)
	e.state.side = e.state.way
	e.state.pitch = 0.0
	var list: Array = []
	for i: int in crystals:
		list.append(EnemyPart.make(e, 44.0, e.max_hp * crystal_health, feel, burst_piece))
	e.state.crystals = list
	BossZoom.set_view(e, view)


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	_swim(e, combat, delta, 1.0)


func _swim(e: Enemy, combat: Combat, delta: float, k: float) -> void:
	var p: Vector2 = combat.player.position
	var d: float = p.x - e.position.x
	if absf(d) > 900.0:
		e.state.way = signf(d)
	var want: Vector2 = Vector2(float(e.state.way) * speed, clampf((p.y + 230.0 * sin(e.clock * 0.35) - e.position.y) * 0.8, -150.0, 150.0) + 40.0 * sin(e.clock * 1.1)) * k
	e.vel = e.vel.lerp(want, 1.0 - exp(-1.2 * delta))
	shift(e, e.vel * delta)


func begin(e: Enemy, combat: Combat, attack: StringName) -> void:
	e.state.n = 0
	e.state.next = 0.6
	if attack == &"breach":
		go(e, &"dive", 1.5)
		return
	if attack == &"inhale":
		e.state.way = FoeArt.side_of(combat.player.position - e.position)
	Sfx.play(&"charge", e.position)
	go(e, attack, { &"sing": 4.4, &"blow": 2.6, &"inhale": 3.6 }[attack])


## A point on it: u from -1 (tail) to 1 (nose), v up (-) and down, in px.
func on(e: Enemy, u: float, v: float) -> Vector2:
	var s: float = e.state.get("side", 1.0)
	return Vector2(u * long * s, v + 26.0 * sin(e.clock * 2.0 - u * 2.2) * (1.0 - u) * 0.8).rotated(float(e.state.get("pitch", 0.0)) * (1.0 if s > 0.0 else -1.0))


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var t: float = e.state.t
	var p: Vector2 = combat.player.position
	var room: Area = Area.current(e)
	e.state.next -= delta
	match mode:
		&"sing":
			_swim(e, combat, delta, 0.45)
			e.tell = clampf(1.0 - float(e.state.next) / 0.6, 0.0, 0.99)
			if e.state.next <= 0.0 and t > 0.4:
				e.state.next = 1.15 if not angry(e) else 0.85
				var from: Vector2 = e.position + on(e, 0.72, 20.0)
				var a: float = (p - from).angle() + [0.5, -0.5, 0.0, 0.9][int(e.state.n) % 4]
				e.state.n = int(e.state.n) + 1
				SonicWave.sing(e, from, 0.0, PI, 300.0, 2000.0, Color("#7fe3ff"), { "r": 60.0, "lines": 6, "thick": 9.0, "wobble": 22.0, "pitch": 5.0, "holes": PackedFloat32Array([a, a + TAU / 4.0, a + PI, a - TAU / 4.0]), "hole": 0.55 })
				Sfx.play(&"beast_shockwave", from)
		&"blow":
			_swim(e, combat, delta, 0.6)
			e.tell = clampf(1.0 - float(e.state.next) / 0.6, 0.0, 0.99) if int(e.state.n) == 0 else 0.0
			if e.state.next <= 0.0:
				e.state.next = 0.045
				e.state.n = int(e.state.n) + 1
				e.shoot(drop, Vector2(randf_range(-560.0, 560.0), randf_range(-1050.0, -720.0)), on(e, 0.42, -165.0))
		&"inhale":
			_swim(e, combat, delta, 0.25)
			var k: float = clampf((3.0 - t) / 0.5, 0.0, 1.0)
			e.tell = clampf(1.0 - (t - 3.0) / 0.6, 0.0, 0.99) if t > 3.0 else 0.0
			e.state.gape = move_toward(float(e.state.get("gape", 0.0)), 1.0 if t > 0.4 else 0.0, delta * 3.0)
			var mouth: Vector2 = e.position + on(e, 1.0, 50.0)
			if (p.x - e.position.x) * float(e.state.side) > 0.0:
				FoeKit.suck(combat, mouth, 340.0, 1700.0, k, delta)
			if k > 0.5 and p.distance_to(mouth) < 90.0:
				combat.hurt_player(Vector2(e.state.side, 0))
				combat.player.dash(0.4, Vector2(e.state.side, -0.5).normalized() * 1500.0)
				Sfx.play(&"release", mouth)
		&"dive":  # down, off the screen
			e.state.pitch = lerpf(e.state.pitch, 1.1, 1.0 - exp(-3.0 * delta))
			e.vel = e.vel.lerp(Vector2(float(e.state.way) * 160.0, 1300.0), 1.0 - exp(-2.5 * delta))
			e.position += e.vel * delta  # (it leaves the room)
			if t <= 0.0:
				go(e, &"under", 1.5 if not angry(e) else 1.1)
		&"under":  # where it'll come up
			e.tell = 0.5
			e.state.x = lerpf(e.state.get("x", p.x), p.x, 1.0 - exp(-5.0 * delta)) if t > 0.5 else e.state.x
			var foot: float = minf(room.size.y if room != null else INF, p.y + 1300.0)
			e.position = Vector2(e.state.x, foot + long * 1.3)
			e.vel = Vector2.ZERO
			e.state.pitch = -PI / 2.0
			if fmod(e.clock, 0.1) < delta:
				combat.add_shake(3.0 * (1.0 - t))
			if t <= 0.0:
				e.tell = 0.0
				combat.add_shake(14.0)
				Sfx.play(&"beast_shockwave", p)
				e.state.erase("x")
				go(e, &"rise", 1.5)
		&"rise":
			e.vel = Vector2(float(e.state.way) * 130.0, -1900.0 * clampf(t / 1.1, 0.0, 1.0))
			e.position += e.vel * delta
			if fmod(e.clock, 0.05) < delta:
				e.shoot(drop, Vector2(randf_range(-420.0, 420.0), randf_range(-300.0, 0.0)), on(e, randf_range(-0.8, 0.8), 0.0))
			if t <= 0.0:
				rest(e)
	if t <= 0.0 and mode in [&"sing", &"blow", &"inhale"]:
		e.state.gape = 0.0
		rest(e)


func always(e: Enemy, _combat: Combat, delta: float) -> void:
	FoeKit.turn_to(e, float(e.state.way), delta * 0.5)
	if not e.state.mode in [&"dive", &"under", &"rise"]:
		e.state.pitch = lerpf(e.state.pitch, clampf(e.vel.y * 0.0012, -0.25, 0.25), 1.0 - exp(-2.0 * delta))
	var pts: PackedVector2Array = []
	var radii: PackedFloat32Array = []
	for i: int in 11:
		var u: float = lerpf(-0.8, 0.85, i / 10.0)
		pts.append(e.position + on(e, u, 0.0))
		radii.append(_thick(u) * 0.85)
	e.parts = pts
	e.part_radius = radii
	for i: int in crystals:
		if piece_whole(e.state.crystals[i]):
			var u: float = lerpf(-0.45, 0.62, float(i) / maxi(1, crystals - 1))
			(e.state.crystals[i] as EnemyPart).position = e.position + on(e, u, -_thick(u) - 14.0)


static func _thick(u: float) -> float:
	return 172.0 * sqrt(maxf(0.0, 1.0 - pow(maxf(u, 0.0), 2.6))) * (1.0 if u > 0.0 else pow(1.0 + u, 0.8) * 0.93 + 0.07)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	if not e.state.has("crystals"):
		return true
	var mode: StringName = e.state.mode
	var s: float = e.state.get("side", 1.0)
	if mode == &"under":
		var k: float = 1.0 - clampf(float(e.state.t) / 1.5, 0.0, 1.0)
		e.draw_colored_polygon([Vector2(-150, 0), Vector2(150, 0), Vector2(150, -2600), Vector2(-150, -2600)], Color("#7fe3ff", 0.12 + 0.2 * k))
		for i: int in 14:
			var u: float = fmod(t * 1.4 + i * 0.13, 1.0)
			e.draw_circle(Vector2(140.0 * sin(i * 2.7), -400.0 - 1900.0 * u), 16.0 * (1.0 - u) + 3.0, Color(1, 1, 1, 0.7 * (1.0 - u)))
	var top: PackedVector2Array = []
	var belly: PackedVector2Array = []
	for i: int in 25:
		var u: float = lerpf(-1.0, 1.0, i / 24.0)
		top.append(on(e, u, -_thick(u)))
		belly.append(on(e, u, _thick(u) * 0.86))
	# tail
	var root: Vector2 = on(e, -0.97, 0.0)
	var wag: float = 0.4 * sin(t * 2.0 + 2.2)
	for k: float in [-1.0, 1.0]:
		var a: float = (Vector2(-s, 0).rotated(float(e.state.pitch) * s)).angle() + k * 0.62 + wag * s
		FoeArt.leaf(e, root, a, 250.0, 104.0, col.darkened(0.2 if k < 0.0 else 0.05))
	for i: int in crystals:  # the crystals, behind the back's edge
		var u: float = lerpf(-0.45, 0.62, float(i) / maxi(1, crystals - 1))
		var at: Vector2 = on(e, u, -_thick(u) + 26.0)
		var up: Vector2 = (on(e, u, -_thick(u) - 60.0) - at).normalized()
		if piece_whole(e.state.crystals[i]):
			var lit: bool = (e.state.crystals[i] as EnemyPart).flash > 0.0
			for j: int in 3:
				FoeArt.shard(e, at, up.angle() + (j - 1) * 0.42, 118.0 - 26.0 * absi(j - 1), 40.0, Color.WHITE if lit else FoeKit.blink(Color("#7fe3ff").lerp(Color("#c77dff"), 0.5 + 0.5 * sin(t * 2.0 + i)), e.tell))
		else:
			FoeArt.shard(e, at, up.angle() + 0.2, 42.0, 36.0, Color("#4a5a7a"))
	var body: PackedVector2Array = top.duplicate()
	var back: PackedVector2Array = belly.duplicate()
	back.reverse()
	body.append_array(back)
	FoeKit.poly(e, body, col, 9.0)
	var under: PackedVector2Array = []
	for i: int in range(5, 25):
		under.append(on(e, lerpf(-1.0, 1.0, i / 24.0), _thick(lerpf(-1.0, 1.0, i / 24.0)) * 0.2 + 6.0))
	var low: PackedVector2Array = belly.slice(5, 24)
	low.reverse()
	under.append_array(low)
	FoeKit.poly(e, under, Color("#e8eef8"), 5.0)
	for i: int in 6:  # throat grooves
		var line: PackedVector2Array = []
		for j: int in 7:
			var u: float = lerpf(-0.05 + 0.03 * i, 0.86 - 0.05 * i, j / 6.0)
			line.append(on(e, u, _thick(u) * (0.32 + 0.09 * i)))
		e.draw_polyline(line, Color(FoeKit.INK, 0.55), 4.0)
	var gape: float = float(e.state.get("gape", 0.0)) + (0.35 + 0.2 * sin(t * 6.0) if mode == &"sing" else 0.0)
	var jaw: PackedVector2Array = [on(e, 0.45, 48.0), on(e, 0.82, 34.0 - 30.0 * gape), on(e, 1.02, 12.0 - 46.0 * gape), on(e, 1.03, 40.0 + 70.0 * gape), on(e, 0.82, 60.0 + 74.0 * gape)]
	if gape > 0.05:
		FoeKit.poly(e, jaw, Color("#3a1f4a"), 7.0)
		for i: int in 7:
			var u: float = lerpf(0.6, 0.98, i / 6.0)
			e.draw_line(on(e, u, 40.0 - 40.0 * gape * (u - 0.4)), on(e, u, 60.0 + 8.0 * gape), FoeKit.CREAM, 6.0)
	else:
		e.draw_polyline([on(e, 0.45, 48.0), on(e, 0.75, 34.0), on(e, 1.0, 16.0)], FoeKit.INK, 8.0)
	var eye: Vector2 = on(e, 0.5, 8.0)
	FoeKit.eye(e, eye, 27.0, Combat.current.player.position - e.position - eye, col.darkened(0.25))
	for i: int in 9:  # stars on its side
		var u: float = -0.7 + i * 0.13
		e.draw_circle(on(e, u, -_thick(u) * (0.35 + 0.3 * sin(i * 2.3))), 7.0 + 3.0 * sin(t * 3.0 + i), Color("#c8f4ff"))
	var fin: Vector2 = on(e, 0.16, 74.0)
	FoeArt.leaf(e, fin, (on(e, -0.25, 230.0 + 60.0 * sin(t * 1.6)) - fin).angle(), 300.0, 118.0, col.darkened(0.12))
	if mode == &"blow" and e.tell <= 0.0:
		var hole: Vector2 = on(e, 0.42, -160.0)
		for i: int in 7:
			var u: float = fmod(t * 2.2 + i / 7.0, 1.0)
			e.draw_circle(hole + Vector2(50.0 * sin(i * 2.0) * u, -260.0 * u), 26.0 + 30.0 * u, Color(0.85, 0.96, 1.0, 0.6 * (1.0 - u)))
	return true
