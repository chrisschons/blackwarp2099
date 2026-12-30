@tool
class_name HydraTrapBrain
extends BossBrain
## The Overgrowth. Three flytraps out of one bulb. They take turns to lunge, and if one gets you the other two join in. Each head can be shot off; it grows back after a while.
## With all three off, the bulb opens and hurts twice as much.

@export_range(1, 6, 1) var heads: int = 3
@export_range(50, 2000, 10, "suffix:px") var neck: float = 470.0
@export_range(0.001, 1, 0.005) var head_health: float = 0.16
@export_range(0.5, 60, 0.5, "suffix:s") var grows_back: float = 7.0
@export_range(1, 60, 1) var presses: int = 12


func attacks() -> Array[StringName]:
	return [&"lunge"]


func draw_reach() -> float:
	return neck + 80.0


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, status: bool) -> float:
	return dmg if status else dmg * (2.0 if whole_heads(e).is_empty() else 0.4)


static func whole_heads(e: Enemy) -> Array:
	return (e.state.get("heads", []) as Array).filter(func(h: Dictionary) -> bool: return piece_whole(h.piece))


func _piece(e: Enemy) -> EnemyPart:
	return EnemyPart.make(e, 40.0, e.max_hp * head_health, feel, burst_piece)


func start(e: Enemy, _combat: Combat) -> void:
	if not FoeArt.root_near(e):
		FoeArt.up_of(e)
	var list: Array = []
	for i: int in heads:
		list.append({ "p": e.position, "a": 0.0, "open": 0.3, "off": 0.0, "piece": _piece(e) })
	e.state.heads = list


func begin(e: Enemy, combat: Combat, _attack: StringName) -> void:
	e.state.who = -1
	for i: int in heads:
		var k: int = (int(e.state.turn) + i) % heads
		if piece_whole(e.state.heads[k].piece):
			e.state.who = k
			break
	if int(e.state.who) < 0 or combat.player.position.distance_to(e.position) > neck * 1.25:
		rest(e)
		if combat.player.position.distance_to(e.position) > neck * 2.0 and FoeArt.root_near(e, 220.0):
			for h: Dictionary in e.state.heads:
				h.p = e.position
		return
	go(e, &"rear", 0.55)


func always(e: Enemy, combat: Combat, delta: float) -> void:
	var up: Vector2 = e.state.up
	var p: Player = combat.player
	var held: bool = p.grip.held_by(e)
	for i: int in heads:
		var h: Dictionary = e.state.heads[i]
		if not piece_whole(h.piece):
			h.off = float(h.off) + delta
			h.p = e.position + up * 30.0
			if h.off > grows_back:
				h.off = 0.0
				h.piece = _piece(e)
			continue
		var mine: bool = i == int(e.state.get("who", -1)) and e.state.mode in [&"rear", &"bite", &"hang", &"hold"]
		var to: Vector2 = p.position - (h.p as Vector2)
		if not mine:
			var side: float = i - (heads - 1) * 0.5
			var rest_: Vector2 = e.position + up.rotated(side * 0.75) * neck * 0.62 + Vector2(sin(e.clock * 1.3 + i * 2.0), cos(e.clock * 1.7 + i)) * 26.0
			if held:  # the others join in
				rest_ = p.position + Vector2.from_angle(e.clock * 1.5 + i * 2.4) * 105.0
			h.p = toward(h.p, rest_, 3.0, delta)
			h.open = 0.25 + 0.15 * sin(e.clock * (3.0 if not held else 12.0) + i)
		if e.state.mode != &"bite" or not mine:
			h.a = lerp_angle(h.a, to.angle(), minf(1.0, 6.0 * delta))
		(h.piece as EnemyPart).position = h.p
	if not held:
		for h: Dictionary in whole_heads(e):
			piece_touch(e, combat, h.piece)


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var h: Dictionary = e.state.heads[e.state.who]
	var p: Player = combat.player
	var t: float = e.state.t
	if not piece_whole(h.piece):
		if p.grip.held_by(e):
			p.grip.let_go()
		rest(e)
		return
	match mode:
		&"rear":
			e.tell = clampf(1.0 - t / 0.55, 0.001, 1.0)
			h.open = maxf(h.open, e.tell)
			h.p = toward(h.p, e.position + ((h.p as Vector2) - e.position) * 0.9 - (p.position - (h.p as Vector2)).normalized() * 40.0, 5.0, delta)
			if t <= 0.0:
				e.tell = 0.0
				e.state.go = e.position + (p.position + p.velocity * 0.12 - e.position).limit_length(neck)
				e.state.was = h.p
				go(e, &"bite", 0.2)
				Sfx.play(&"release", h.p)
		&"bite":
			h.p = (e.state.was as Vector2).lerp(e.state.go, pow(1.0 - clampf(t / 0.2, 0.0, 1.0), 2.0))
			if p.position.distance_to((h.p as Vector2) + Vector2.from_angle(h.a) * 30.0) < 52.0 + p.radius() and HeldLook.grab(e, HeldLook.Kind.VINES, presses, 4.5, FoeArt.LEAF):
				e.state.chew = 0.4
				h.open = 0.1
				go(e, &"hold", 5.0)
			elif t <= 0.0:
				h.open = 0.0
				combat.add_shake(3.0)
				go(e, &"hang", 0.55 if not angry(e) else 0.3)
		&"hang":
			if t <= 0.0:
				rest(e)
		&"hold":
			if not p.grip.held_by(e):
				rest(e)
				return
			h.open = 0.15 + 0.15 * absf(sin(e.clock * 11.0))
			h.p = toward(h.p, e.position + (e.state.up as Vector2) * neck * 0.7, 2.0, delta) + Vector2(sin(e.clock * 38.0) * 1.6, 0)
			p.position = (h.p as Vector2) + Vector2.from_angle(h.a) * 44.0
			p.velocity = Vector2.ZERO
			e.state.chew -= delta
			if e.state.chew <= 0.0:
				e.state.chew = 1.05
				combat.hurt_player(Vector2.from_angle(h.a))


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	if not e.state.has("heads"):
		return true
	var up: Vector2 = e.state.up
	var bare: bool = whole_heads(e).is_empty()
	for i: int in 7:
		FoeArt.leaf(e, -up * r * 0.5, up.angle() + (i - 3) * 0.5, r * 2.0, r * 0.75, FoeArt.LEAF.darkened(0.18 * (i % 2)))
	for i: int in heads:
		var h: Dictionary = e.state.heads[i]
		var at: Vector2 = (h.p as Vector2) - e.position
		if piece_whole(h.piece):
			FoeArt.stem(e, up * r * 0.5, at - Vector2.from_angle(h.a) * 14.0, 70.0 * (i - (heads - 1) * 0.5) + 20.0 * sin(t * 1.4 + i), 17.0, 11.0)
			var lit: Color = Color.WHITE if (h.piece as EnemyPart).flash > 0.0 else col
			FoeArt.jaws(e, at - Vector2.from_angle(h.a) * 32.0, h.a, 44.0, h.open, FoeKit.blink(lit, e.tell if i == int(e.state.get("who", -1)) else 0.0))
			for s: float in [-1.0, 1.0]:
				FoeKit.eye(e, at + Vector2.from_angle(h.a + s * (0.9 + 0.8 * float(h.open))) * 26.0, 8.0, Vector2.from_angle(h.a))
		else:  # a stump, budding
			var k: float = clampf(float(h.off) / grows_back, 0.0, 1.0)
			var stump: Vector2 = up.rotated((i - (heads - 1) * 0.5) * 0.7) * r * (1.2 + 0.6 * k)
			FoeKit.limb(e, [Vector2.ZERO, stump], 15.0, 11.0, FoeArt.STEM)
			FoeKit.disc(e, stump, 11.0 + 9.0 * k, col.darkened(0.3 * (1.0 - k)), 4.0)
	FoeKit.disc(e, Vector2.ZERO, r, FoeKit.blink(col.darkened(0.25), 0.7 if bare and fmod(t, 0.4) < 0.2 else 0.0), 5.0)
	for i: int in 4:
		e.draw_arc(Vector2.ZERO, r * 0.9, up.angle() + (i - 1.5) * 0.5 - 0.1, up.angle() + (i - 1.5) * 0.5 + 0.1, 4, FoeKit.INK, 5.0)
	FoeKit.eye(e, up * r * 0.15, r * (0.6 if bare else 0.36), Combat.current.player.position - e.position, Color.TRANSPARENT if bare else FoeArt.STEM)
	return true
