@tool
class_name HoarfrostBrain
extends BossBrain
## The Cold. A golem of ice round something small and warm. It pounds its fists together and a ring of frost goes out: get caught and you're in a block of ice, and then it puts its
## head down and charges. Out of a block it just charges. Its armour breaks off in pieces (four of them); under each it's bare.

@export var shot: ProjectileDef
@export_range(0, 2000, 10, "suffix:px") var keep: float = 380.0
@export_range(1, 60, 1) var presses: int = 13
@export_range(0, 20, 0.1, "suffix:s") var holds: float = 3.6
@export_range(0, 3000, 10, "suffix:px/s") var charge: float = 1050.0
@export_range(0.001, 1, 0.005) var plate_health: float = 0.13


func attacks() -> Array[StringName]:
	return [&"pound", &"spikes", &"charge"]


func draw_reach() -> float:
	return 160.0


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, status: bool) -> float:
	return dmg if status else dmg * lerpf(1.3, 0.35, plates_left(e).size() / 4.0)


static func plates_left(e: Enemy) -> Array:
	return (e.state.get("plates", []) as Array).filter(piece_whole)


func start(e: Enemy, _combat: Combat) -> void:
	var list: Array = []
	for i: int in 4:
		list.append(EnemyPart.make(e, e.def.radius * 0.52, e.max_hp * plate_health, feel, _chipped))
	e.state.plates = list


func _chipped(part: EnemyPart) -> void:
	burst_piece(part)
	FoeKit.ring(part.whole, shot, 7, 420.0, randf(), part.position - part.whole.position)


func begin(e: Enemy, combat: Combat, attack: StringName) -> void:
	e.state.n = 0
	e.aim = (combat.player.position - e.position).normalized()
	go(e, StringName("wind_" + attack), { &"pound": 0.95, &"spikes": 0.6, &"charge": 0.75 }[attack])


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	glide(e, combat.player.position + Vector2(-FoeArt.side_of(to) * keep, -40.0), delta)


func always(e: Enemy, combat: Combat, delta: float) -> void:
	if e.state.mode != &"charge":
		FoeKit.turn_to(e, combat.player.position.x - e.position.x, delta)
	var s: float = e.state.get("side", 1.0)
	for i: int in 4:
		if piece_whole(e.state.plates[i]):
			(e.state.plates[i] as EnemyPart).position = e.position + _plate_at(i, s) * e.def.radius


static func _plate_at(i: int, s: float) -> Vector2:
	return [Vector2(-0.75 * s, -0.55), Vector2(0.75 * s, -0.55), Vector2(0.0, 0.55), Vector2(0.15 * s, -1.05)][i]


func _freeze(w: SonicWave, e: Enemy) -> void:
	if is_instance_valid(e) and e.alive() and is_instance_valid(w):
		if HeldLook.grab(e, HeldLook.Kind.ICE, presses, holds):
			e.state.caught = true


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var t: float = e.state.t
	var to: Vector2 = combat.player.position - e.position
	match mode:
		&"wind_pound", &"wind_spikes", &"wind_charge":
			var whole: float = { &"wind_pound": 0.95, &"wind_spikes": 0.6, &"wind_charge": 0.75 }[mode]
			e.tell = clampf(1.0 - t / whole, 0.001, 1.0)
			glide(e, e.position, delta)
			if e.tell < 0.75:
				e.aim = to.normalized()
			if t > 0.0:
				return
			e.tell = 0.0
			match mode:
				&"wind_pound":
					e.state.caught = false
					SonicWave.sing(e, e.position, 0.0, PI, 420.0, 640.0, FoeArt.ICE, { "r": e.def.radius, "lines": 4, "thick": 10.0, "wobble": 7.0, "pitch": 18.0, "holes": PackedFloat32Array([to.angle() + 0.75, to.angle() - 0.75, to.angle() + PI]), "hole": 0.6, "on_hit": _freeze.bind(e) })
					combat.add_shake(7.0)
					Sfx.play(&"beast_shockwave", e.position)
					go(e, &"pound", 1.3)
				&"wind_spikes":
					go(e, &"spikes", 1.1)
				&"wind_charge":
					go(e, &"charge", 0.75)
					Sfx.play(&"release", e.position)
		&"pound":
			glide(e, e.position, delta)
			if e.state.get("caught", false):
				e.state.caught = false
				go(e, &"wind_charge", 0.75)
			elif t <= 0.0:
				rest(e)
		&"spikes":  # a wall of spikes growing out along the air toward you
			glide(e, e.position, delta)
			var n: int = floori((1.1 - t) / 0.09)
			while int(e.state.n) < mini(n, 11):
				e.state.n = int(e.state.n) + 1
				for s: float in ([-0.35, 0.0, 0.35] if angry(e) else [-0.22, 0.22]):
					FoeHazard.leave(e, FoeHazard.Kind.ICE, e.position + e.aim.rotated(s) * (70.0 + 62.0 * int(e.state.n)), 34.0, 1.6, FoeArt.ICE, { "arm": 0.35 })
			if t <= 0.0:
				rest(e)
		&"charge":
			e.vel = e.aim * charge
			shift(e, e.vel * delta)
			if combat.player.grip.held_by(e) and to.length() < e.def.radius + 40.0:  # the block goes to pieces
				combat.player.grip.let_go()
				combat.hurt_player(e.aim, 2.0)
				combat.player.dash(0.25, e.aim * 1200.0)
				combat.add_shake(9.0)
				Sfx.play(&"ice_shatter", e.position)
			if t <= 0.0:
				e.vel *= 0.1
				rest(e)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	var mode: StringName = e.state.get("mode", &"rest")
	var charging: bool = mode == &"charge"
	if mode == &"wind_charge":
		FoeKit.aim_line(e, Vector2.ZERO, e.aim * 780.0, e.tell, FoeArt.ICE)
	var lean: Vector2 = Vector2(0.25 * s, 0.1) * r * (1.0 if charging else 0.0)
	for leg: float in [-0.45, 0.45]:
		FoeKit.limb(e, [Vector2(leg, 0.6) * r, Vector2(leg * 1.25, 1.15 + 0.06 * sin(t * 4.0 + leg * 5.0)) * r], r * 0.26, r * 0.3, col.darkened(0.25))
	FoeKit.poly(e, FoeArt.put([Vector2(-0.8, -0.7), Vector2(0.8, -0.7), Vector2(0.95, 0.1), Vector2(0.55, 0.85), Vector2(-0.55, 0.85), Vector2(-0.95, 0.1)], lean, 0.0, r), col.darkened(0.15), 5.0)
	FoeKit.disc(e, lean + Vector2(0, 0.05) * r, r * 0.36, Color("#ff8a3c").lerp(Color("#ffe36a"), 0.5 + 0.5 * sin(t * 5.0)), 5.0)  # the warm thing
	var head: Vector2 = lean * 2.0 + Vector2(0.15 * s, -1.0) * r
	FoeKit.poly(e, FoeArt.put([Vector2(-0.36, 0.25), Vector2(-0.42, -0.25), Vector2(0.0, -0.45), Vector2(0.42, -0.22), Vector2(0.4, 0.28)], head, 0.0, r), FoeKit.blink(col, e.tell), 4.0)
	for x: float in [-0.05, 0.25]:
		e.draw_line(head + Vector2((x - 0.08) * s, -0.08) * r, head + Vector2((x + 0.1) * s, 0.02) * r, Color("#ff8a3c"), 7.0)
	var plates: Array = e.state.get("plates", [])
	for i: int in plates.size():
		if not piece_whole(plates[i]):
			continue
		var at: Vector2 = _plate_at(i, s) * r + lean
		var c: Color = Color.WHITE if (plates[i] as EnemyPart).flash > 0.0 else FoeArt.ICE
		var a0: float = at.angle()
		for j: int in 4:
			FoeArt.shard(e, at - Vector2.from_angle(a0) * r * 0.25, a0 + (j - 1.5) * 0.5, r * (0.85 + 0.12 * (j % 2)), r * 0.42, c)
	for k: float in [-1.0, 1.0]:
		var fist: Vector2 = Vector2(k * 1.35, 0.45 + 0.08 * sin(t * 3.0 + k)) * r
		if mode == &"wind_pound":
			fist = Vector2(k * lerpf(1.35, 1.6, e.tell), lerpf(0.4, -0.9, e.tell)) * r
		elif mode == &"pound":
			fist = Vector2(k * 0.32, 0.15) * r
		elif charging:
			fist = Vector2(1.2 * s + k * 0.2, 0.2 + k * 0.35) * r
		FoeKit.limb(e, [Vector2(k * 0.75, -0.45) * r + lean, (Vector2(k * 1.35, -0.1) * r + fist) * 0.5 + lean, fist], r * 0.24, r * 0.22, col.darkened(0.1))
		FoeKit.poly(e, FoeArt.put([Vector2(-0.4, -0.25), Vector2(0, -0.45), Vector2(0.42, -0.2), Vector2(0.38, 0.3), Vector2(-0.05, 0.44), Vector2(-0.42, 0.22)], fist, 0.0, r), FoeArt.ICE, 4.0)
	return true
