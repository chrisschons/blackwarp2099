@tool
class_name MawroseBrain
extends BossBrain
## The Overgrowth. A flower as tall as a house, rooted where it stands, with teeth. It breathes in and everything goes with it; if you go too, you're in its stomach: mash
## to be spat out. Roots come up under you. It coughs seeds that grow into snapping seedlings. Six petals cover its throat and each one can be torn off; the more
## that are gone the more it hurts.

@export var shot: ProjectileDef
@export var seedling: EnemyDef
@export_range(1, 12, 1) var petals: int = 6
@export_range(0.001, 1, 0.005) var petal_health: float = 0.075
@export_range(1, 60, 1) var presses: int = 15
@export_range(0, 2000, 10, "suffix:px") var tall: float = 420.0
@export_range(0, 2000, 10, "suffix:px/s") var pull: float = 330.0
@export_range(0, 30, 1) var most: int = 6


func attacks() -> Array[StringName]:
	return [&"roots", &"breathe", &"seeds", &"roots", &"pollen"]


func draw_reach() -> float:
	return 1800.0


static func petals_left(e: Enemy) -> Array:
	return (e.state.get("petals", []) as Array).filter(piece_whole)


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, status: bool) -> float:
	return dmg if status else dmg * lerpf(1.6, 0.3, petals_left(e).size() / float(petals))


func start(e: Enemy, _combat: Combat) -> void:
	if not FoeArt.root_near(e):
		FoeArt.up_of(e)
	e.state.foot = e.position
	e.state.open = 0.2
	e.state.roots = []
	e.state.look = Vector2.UP.angle()
	var list: Array = []
	for i: int in petals:
		list.append(EnemyPart.make(e, 58.0, e.max_hp * petal_health, feel, burst_piece))
	e.state.petals = list


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	e.state.far = float(e.state.get("far", 0.0)) + delta if combat.player.position.distance_to(e.state.foot) > 1300.0 else 0.0
	if e.state.far > 1.0:  # you've gone off: it comes up nearer
		e.state.far = 0.0
		if FoeArt.root_near(e, 320.0):
			e.state.foot = e.position
	_sway(e, combat, delta, 0.0)


## The head sways over the root, leaning your way.
func _sway(e: Enemy, combat: Combat, delta: float, lean: float) -> void:
	var up: Vector2 = e.state.up
	var to: Vector2 = combat.player.position - (e.state.foot as Vector2)
	var want: Vector2 = (e.state.foot as Vector2) + up * tall + up.orthogonal() * clampf(to.dot(up.orthogonal()) * 0.35, -190.0, 190.0) + Vector2(sin(e.clock * 0.9) * 30.0, cos(e.clock * 1.3) * 16.0) + to.normalized() * lean
	e.position = toward(e.position, want, 2.2, delta)
	e.state.look = lerp_angle(e.state.look, (combat.player.position - e.position).angle(), minf(1.0, 3.5 * delta))
	e.state.open = move_toward(e.state.open, 0.22 + 0.08 * sin(e.clock * 2.0), delta * 2.0)


func begin(e: Enemy, combat: Combat, attack: StringName) -> void:
	e.state.next = 0.1
	e.state.n = 0
	if attack == &"breathe":
		Sfx.play(&"charge", e.position)
	if attack == &"seeds" and _mine(e) >= most:
		attack = &"pollen"
	if attack == &"pollen":
		e.state.next = 0.6
	go(e, attack, { &"roots": 2.6, &"breathe": 3.6, &"seeds": 1.8, &"pollen": 2.8 }[attack])
	if combat.player.grip.held_by(e):
		combat.player.grip.let_go()


func _mine(e: Enemy) -> int:
	return (e.state.get("kids", []) as Array).filter(func(k: Variant) -> bool: return is_instance_valid(k) and (k as Enemy).alive()).size()


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var t: float = e.state.t
	var p: Player = combat.player
	e.state.next -= delta
	match mode:
		&"roots":
			_sway(e, combat, delta, 0.0)
			if e.state.next <= 0.0 and int(e.state.n) < (5 if not angry(e) else 8):
				e.state.next = 0.42 if not angry(e) else 0.28
				e.state.n = int(e.state.n) + 1
				_root(e, p.position + p.velocity * 0.35)
		&"breathe":
			_sway(e, combat, delta, 40.0)
			var k: float = clampf((3.6 - t - 0.6) / 0.5, 0.0, 1.0)
			e.tell = clampf(1.0 - (t - 3.0) / 0.6, 0.0, 0.99) if t > 3.0 else 0.0
			e.state.open = move_toward(e.state.open, 1.0, delta * 4.0)
			FoeKit.suck(combat, e.position, pull, 1100.0, k, delta)
			if k > 0.5 and p.position.distance_to(e.position) < e.def.radius * 0.8 and p.grip.grab(e, presses, 6.0):
				combat.add_shake(8.0)
				Sfx.play(&"enemy_tell", e.position)
				e.state.next = 0.8
				go(e, &"swallowed", 7.0)
				return
		&"swallowed":
			_sway(e, combat, delta, 0.0)
			if not p.grip.held_by(e):  # out, and it hurts it
				combat.damage_enemy(e, e.max_hp * 0.05, Vector2.UP, 0.0, 0.0, 0.0, true, null, true)
				p.position = e.position + Vector2.from_angle(e.state.look) * e.def.radius
				p.dash(0.35, Vector2.from_angle(e.state.look) * 1200.0)
				e.state.open = 1.0
				combat.add_shake(8.0)
				combat.fx.sparks(p.position, Color("#c8f04a"), 18, 1.6)
				rest(e)
				return
			e.state.open = 0.0
			p.position = e.position
			p.velocity = Vector2.ZERO
			if e.state.next <= 0.0:
				e.state.next = 1.4
				combat.hurt_player(Vector2.UP)
		&"seeds":
			_sway(e, combat, delta, -30.0)
			e.state.open = move_toward(e.state.open, 0.8, delta * 4.0)
			e.tell = clampf(1.0 - (t - 1.2) / 0.6, 0.0, 0.99) if t > 1.2 else 0.0
			if t < 1.2 and e.state.next <= 0.0 and int(e.state.n) < 3:
				e.state.next = 0.3
				e.state.n = int(e.state.n) + 1
				var d: Vector2 = Vector2.from_angle(float(e.state.look) + randf_range(-0.8, 0.8))
				var kids: Array = (e.state.get("kids", []) as Array).filter(func(k: Variant) -> bool: return is_instance_valid(k))
				kids.append(spawn(e, seedling, e.position + d * e.def.radius, d * 420.0))
				e.state.kids = kids
				Sfx.play(&"release", e.position)
		&"pollen":  # a slow turning pinwheel, and a cloud or two
			_sway(e, combat, delta, 0.0)
			e.state.open = 0.6
			e.tell = clampf(1.0 - float(e.state.next) / 0.6, 0.0, 0.99) if int(e.state.n) == 0 else 0.0
			if e.state.next <= 0.0 and t > 0.3:
				e.state.next = 0.13
				var n: int = e.state.n
				e.state.n = n + 1
				for i: int in 3:
					e.shoot(shot, Vector2.from_angle(n * 0.19 + TAU * i / 3.0) * 260.0, Vector2.from_angle(n * 0.19 + TAU * i / 3.0) * e.def.radius * 0.6)
				if n % 7 == 3:
					FoeHazard.leave(e, FoeHazard.Kind.CLOUD, e.position, 80.0, 3.5, Color("#e8b83c"), { "vel": (p.position - e.position).normalized().rotated(randf_range(-0.4, 0.4)) * 480.0, "arm": 0.7 })
	if t <= 0.0:
		if p.grip.held_by(e):
			p.grip.let_go()
		rest(e)


## A root that comes up out of the nearest ground under `at` (or out of the air's edge, 420 px below).
func _root(e: Enemy, at: Vector2) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	var d: Vector2 = Vector2.UP.rotated(randf_range(-0.3, 0.3))
	var down: float = FoeKit.beam_length(solids, at, -d, 620.0)
	(e.state.roots as Array).append({ "a": at - d * down, "d": d, "long": down + 170.0, "t": -0.7 })
	Sfx.play(&"enemy_tell", at)


func always(e: Enemy, combat: Combat, delta: float) -> void:
	var roots: Array = e.state.roots
	for i: int in range(roots.size() - 1, -1, -1):
		var v: Dictionary = roots[i]
		var was: float = v.t
		v.t = was + delta
		if was < 0.0 and v.t >= 0.0:
			FoeKit.dirt(combat, v.a, v.d, 10, 1.4)
			combat.add_shake(3.0)
			Sfx.play(&"beast_swipe", v.a)
		if v.t > 1.3:
			roots.remove_at(i)
		elif v.t >= 0.0 and v.t < 1.1 and not e.confused():
			FoeKit.hurt_line(combat, v.a, (v.a as Vector2) + (v.d as Vector2) * float(v.long) * clampf(v.t / 0.13, 0.0, 1.0), 20.0)
	for i: int in petals:
		if piece_whole(e.state.petals[i]):
			(e.state.petals[i] as EnemyPart).position = e.position + _petal(e, i) * e.def.radius * 1.35


func _petal(e: Enemy, i: int) -> Vector2:
	var u: float = (i + 0.5) / petals
	return Vector2.from_angle(float(e.state.look) + PI + (u - 0.5) * 4.4 * (1.0 - 0.12 * float(e.state.open)))


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	if not e.state.has("foot"):
		return true
	var r: float = e.def.radius
	var foot: Vector2 = (e.state.foot as Vector2) - e.position
	var up: Vector2 = e.state.up
	var mode: StringName = e.state.mode
	var full: bool = mode == &"swallowed"
	for v: Dictionary in e.state.roots:
		var a: Vector2 = (v.a as Vector2) - e.position
		var d: Vector2 = v.d
		if v.t < 0.0:
			var k: float = 1.0 + v.t / 0.7
			e.draw_line(a, a + d * float(v.long), Color(col, 0.12 + 0.25 * k), 44.0 * (1.2 - 0.4 * k))
			for i: int in 4:
				e.draw_circle(a + d.orthogonal() * (i - 1.5) * 14.0 + d * randf() * 16.0, 7.0, FoeArt.STEM)
			continue
		var out: float = clampf(v.t / 0.13, 0.0, 1.0) * clampf((1.3 - v.t) / 0.25, 0.02, 1.0)
		var pts: PackedVector2Array = []
		for i: int in 10:
			var u: float = i / 9.0
			pts.append(a + d * float(v.long) * out * u + d.orthogonal() * 14.0 * sin(u * 9.0 + t * 4.0) * u)
		FoeKit.limb(e, pts, 26.0, 5.0, FoeArt.STEM, 5.0)
		for i: int in range(1, 9):
			var s: float = 1.0 if i % 2 == 0 else -1.0
			FoeKit.poly(e, FoeArt.put([Vector2(-8, 0), Vector2(8, 0), Vector2(3, 22)], pts[i] + d.orthogonal() * s * (22.0 - 2.0 * i), (d.orthogonal() * s).angle() - PI / 2.0), FoeKit.CREAM, 2.0)
	for i: int in 9:  # the leaves at its foot
		FoeArt.leaf(e, foot - up * 20.0, up.angle() + (i - 4) * 0.38 + 0.04 * sin(t * 1.5 + i), 250.0 - 12.0 * absi(i - 4), 78.0, FoeArt.LEAF.darkened(0.16 * (i % 2)))
	FoeArt.stem(e, foot, Vector2.ZERO, 60.0 * sin(t * 0.8), 46.0, 30.0)
	for i: int in 3:
		var at: Vector2 = foot * (0.3 + 0.22 * i)
		FoeArt.leaf(e, at, up.angle() + (0.9 if i % 2 == 0 else -0.9), 130.0, 54.0, FoeArt.LEAF)
	var look: float = e.state.look
	var fwd: Vector2 = Vector2.from_angle(look)
	for pass_: int in 2:
		for i: int in petals:
			if i % 2 != pass_:
				continue
			var d: Vector2 = _petal(e, i)
			if piece_whole(e.state.petals[i]):
				var lit: bool = (e.state.petals[i] as EnemyPart).flash > 0.0
				FoeArt.leaf(e, d * r * 0.4, d.angle() + 0.06 * sin(t * 2.0 + i), r * 1.65, r * 1.25, Color.WHITE if lit else col.darkened(0.14 * (i % 2)))
				for k: int in 3:
					e.draw_circle(d * r * (0.95 + 0.27 * k), r * (0.11 - 0.02 * k), Color.WHITE if lit else col.lightened(0.35))
			else:
				FoeArt.leaf(e, d * r * 0.5, d.angle(), r * 0.75, r * 0.35, col.darkened(0.5))
	FoeKit.disc(e, Vector2.ZERO, r * (1.0 + (0.1 * sin(t * 14.0) if full else 0.0)), FoeKit.blink(col.darkened(0.35), e.tell), 7.0)
	var open: float = e.state.open
	var throat: float = r * (0.3 + 0.5 * open)
	FoeKit.disc(e, fwd * r * 0.12, throat, Color("#4a1030"), 5.0)
	for ring: int in 2:  # two rings of teeth
		var n: int = 14 - ring * 4
		var far: float = throat * (1.0 - 0.34 * ring)
		for i: int in n:
			var a: float = TAU * i / n + ring * 0.2 + (t * 2.5 * (1.0 if ring == 0 else -1.0) if mode == &"breathe" else 0.0)
			var at: Vector2 = fwd * r * 0.12 + Vector2.from_angle(a) * far
			FoeKit.poly(e, FoeArt.put([Vector2(-r * 0.08, 0), Vector2(r * 0.08, 0), Vector2(0, r * 0.26)], at, a + PI / 2.0), FoeKit.CREAM, 3.0)
	if mode == &"breathe" and e.state.t < 3.0:
		for i: int in 12:
			var u: float = 1.0 - fmod(t * 1.1 + i / 12.0, 1.0)
			var a: float = look + 1.1 * sin(i * 2.4)
			e.draw_line(Vector2.from_angle(a) * (r + 760.0 * u), Vector2.from_angle(a) * (r + 760.0 * u + 90.0), Color(1, 1, 1, 0.5 * (1.0 - u)), 5.0)
	if full:
		FoeKit.disc(e, Vector2(sin(t * 20.0) * 7.0, 0), r * 0.4, Color("#c8f04a", 0.8), 4.0)
	for i: int in 5:  # eyes round the rim
		var a: float = look + PI + (i - 2) * 0.42
		FoeKit.eye(e, Vector2.from_angle(a) * r * 0.82, r * 0.13, fwd, col.darkened(0.5))
	return true
