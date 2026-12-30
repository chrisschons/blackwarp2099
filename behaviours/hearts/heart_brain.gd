@tool
class_name HeartBrain
extends EnemyBrain
## What dungeon hearts share: their size, how long they stay open, the attacks they choose from, how they're drawn.
## Each heart is a subclass: raise() sets out its way in, shield() runs it (Heart.bump for each one done),
## lower() clears up, draw_way() draws it.

@export_multiline var hint: String = ""
## Behind everything, and its shots.
@export var back_color: Color = Color("#5a4a58")
@export var shot_color: Color = Color("#ff8a5c")
@export var plate_color: Color = Color("#4b4754")
@export var junk_kind: HeartJunk.Kind = HeartJunk.Kind.ROCK
@export var shot: ProjectileDef = preload("res://content/projectiles/boss_ring.tres")
## Falls the way gravity pulls.
@export var shell_shot: ProjectileDef = preload("res://content/projectiles/boss_warp.tres")
@export_group("Rounds")
## Shields, open, shields… this many times at least: it can lose this share of its health at a time.
@export_range(1, 6, 1) var rounds: int = 3
@export_range(1, 60, 0.5, "suffix:s") var open_time: float = 14.0
## Its casing in the first round, and in the last.
@export var shell: Vector2 = Vector2(300, 205)
@export_range(10, 400, 5, "suffix:px") var core_radius: float = 125.0
@export_range(400, 3000, 10, "suffix:px") var view_out: float = 1480.0
@export_range(400, 3000, 10, "suffix:px") var view_in: float = 1230.0
## How far the camera leans from you to the heart (0: on you, 1: on it).
@export_range(0, 1, 0.05) var framing: float = 0.5
@export_group("Attacks")
## ring, spiral, fan, lob, sweep, wave: in this order.
@export var shield_attacks: Array[StringName] = [&"fan"]
@export var open_attacks: Array[StringName] = [&"ring", &"lob"]
@export_range(0, 20, 0.1, "suffix:s") var shield_every: float = 3.2
@export_range(0, 20, 0.1, "suffix:s") var open_every: float = 1.5
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 290.0

const TELL: float = 0.65


func moves_itself() -> bool:
	return true


func draw_reach() -> float:
	return 4000.0


func think(e: Enemy, combat: Combat, delta: float) -> void:
	(e as Heart).step(combat, delta)


func guard(e: Enemy, dmg: float, n: Vector2, _source: HitSource, _status: bool) -> float:
	return (e as Heart).take(dmg, n)


func shell_at(round_: int) -> float:
	return lerpf(shell.x, shell.y, float(round_) / maxf(1.0, rounds - 1))


# ---------------- each heart's own ----------------

func start(_h: Heart) -> void:
	pass


## The shields are up: set out the way in (h.need, h.piece). h.round_ makes it harder.
func raise(_h: Heart, _combat: Combat) -> void:
	pass


func shield(_h: Heart, _combat: Combat, _delta: float) -> void:
	pass


## The way in is over (done, or the heart died).
func lower(_h: Heart, _combat: Combat) -> void:
	pass


func open(_h: Heart, _combat: Combat, _delta: float) -> void:
	pass


## Gravity while it's open: a light fall toward it.
func gravity_open(h: Heart) -> void:
	h.area.shift(Vector2.ZERO, 0.55)


## What the HUD points at while its shields are up.
func targets(h: Heart) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for p: Variant in h.pieces:
		if Heart.whole(p):
			out.append((p as EnemyPart).position)
	return out


## Under the heart, in its own coordinates.
func draw_way(_h: Heart, _t: float) -> void:
	pass


## Over it.
func draw_over(_h: Heart, _t: float) -> void:
	pass


## Its own mark, on the heart (radius r).
func draw_mark(_h: Heart, _r: float, _t: float) -> void:
	pass


# ---------------- attacks ----------------

## Stops whatever it's doing.
func quiet(h: Heart) -> void:
	h.state.attack = &""
	h.state.wait = 1.0
	h.tell = 0.0
	h.waves.clear()


## In this heart's colour (its defs are shared).
func _mine(h: Heart, d: ProjectileDef) -> ProjectileDef:
	var all: Dictionary = h.state.get_or_add("shots", {})
	if not all.has(d):
		var own: ProjectileDef = d.duplicate()
		own.color = shot_color
		all[d] = own
	h.state.shots = all
	return all[d]


## One shot from its edge.
func spit(h: Heart, dir: Vector2, speed_: float, d: ProjectileDef = null) -> void:
	h.shoot(_mine(h, d if d != null else shot), dir * speed_, dir * h.def.radius * 0.95)


func step_attack(h: Heart, combat: Combat, delta: float, list: Array[StringName], every: float) -> void:
	if list.is_empty():
		return
	var now: StringName = h.state.get("attack", &"")
	if now == &"":
		h.state.wait = float(h.state.get("wait", 1.0)) - delta
		if h.state.wait <= 0.0:
			var turn: int = h.state.get("turn", 0)
			h.state.turn = turn + 1
			h.state.attack = list[turn % list.size()]
			h.state.clock = -TELL
			h.state.n = 0
			h.state.angle = (combat.player.position - h.position).angle()
			h.state.spin = 1.0 if randf() < 0.5 else -1.0
		return
	h.state.clock += delta
	var at: float = h.state.clock
	h.tell = clampf(1.0 + at / TELL, 0.001, 1.0) if at < 0.0 else 0.0
	if at < 0.0:
		return
	var more: int = h.round_
	var n: int = h.state.n
	var over: bool = false
	match now:
		&"ring":
			if at >= n * 0.55:
				var count: int = 18 + more * 4
				for i: int in count:
					spit(h, Vector2.from_angle(float(h.state.angle) + TAU * (i + 0.5 * n) / count), shot_speed)
				combat.add_shake(2.0)
				h.state.n = n + 1
			over = n >= 2
		&"spiral":
			while n < int(at / 0.075) and n < 34:
				for i: int in 2 + mini(more, 2):
					spit(h, Vector2.from_angle(float(h.state.angle) + n * 0.17 * float(h.state.spin) + TAU * i / (2 + mini(more, 2))), shot_speed * 0.9)
				n += 1
			h.state.n = n
			over = n >= 34
		&"fan":
			if at >= n * 0.42:
				var to: float = (combat.player.position - h.position).angle()
				var count: int = 5 + more * 2
				for i: int in count:
					spit(h, Vector2.from_angle(to + (float(i) / (count - 1) - 0.5) * 0.85), shot_speed * 1.25)
				h.state.n = n + 1
			over = n >= 2 + more
		&"lob":
			if at >= n * 0.16:
				spit(h, Vector2.from_angle(float(h.state.angle) + n * 2.4), 430.0, shell_shot)
				h.state.n = n + 1
			over = n >= 14 + more * 4
		&"wave":
			if at >= n * 0.95:
				h.wave(430.0, 2, 1.05 - 0.12 * more)
				combat.add_shake(4.0)
				Sfx.play(&"beast_shockwave", h.position, 1.0, -4.0)
				h.state.n = n + 1
			over = n >= 1 + more
		&"sweep":
			h.state.angle += float(h.state.spin) * (0.42 + 0.07 * more) * delta * smoothstep(0.0, 0.6, at)
			for ab: PackedVector2Array in beams(h):
				FoeKit.hurt_line(combat, ab[0], ab[1], 15.0)
			over = at > 4.0
		_:
			over = true
	if over:
		h.state.attack = &""
		h.state.wait = every


## Its sweeping beams, each [from, to] in the area. (Between where you were when it took aim.)
func beams(h: Heart) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var count: int = 2 + mini(h.round_, 2)
	for i: int in count:
		var d: Vector2 = Vector2.from_angle(float(h.state.angle) + TAU * (i + 0.5) / count)
		var from: Vector2 = h.position + d * h.def.radius * 0.9
		out.append(PackedVector2Array([from, from + d * FoeKit.beam_length(h.area.solids, from, d, 2600.0)]))
	return out


# ---------------- drawing ----------------

## Lub-dub: 0 to 1, for a beat every `period` seconds.
static func lub_dub(t: float, period: float) -> float:
	var x: float = fposmod(t, period) / period
	return maxf(exp(-pow((x - 0.12) * 14.0, 2.0)), 0.7 * exp(-pow((x - 0.34) * 14.0, 2.0)))


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var h: Heart = e as Heart
	draw_way(h, t)
	_draw_attack_under(h, t)
	var hurry: float = 1.25 - 0.22 * h.round_
	if h.phase == Heart.Phase.DYING:
		hurry = 0.35
	var beat: float = lub_dub(t, hurry)
	_draw_plates(h, t, true)
	_draw_heart(h, col, beat, t)
	_draw_plates(h, t, false)
	_draw_shield(h, t)
	draw_over(h, t)
	for w: Dictionary in h.waves:
		_draw_wave(h, w)
	return true


func _draw_attack_under(h: Heart, t: float) -> void:
	if h.state.get("attack", &"") != &"sweep":
		return
	for ab: PackedVector2Array in beams(h):
		if h.state.clock < 0.0:
			FoeKit.aim_line(h, ab[0] - h.position, ab[1] - h.position, h.tell, shot_color)
		else:
			FoeKit.beam(h, ab[0] - h.position, ab[1] - h.position, 24.0, shot_color, t)


func _draw_wave(h: Heart, w: Dictionary) -> void:
	var n: int = w.gaps
	for i: int in n:
		var a0: float = float(w.gap) + TAU * i / n + float(w.wide) * 0.5
		var a1: float = float(w.gap) + TAU * (i + 1) / n - float(w.wide) * 0.5
		var fade: float = clampf((1900.0 - float(w.r)) / 400.0, 0.0, 1.0)
		h.draw_arc(Vector2.ZERO, w.r, a0, a1, 48, Color(FoeKit.INK, fade), 32.0)
		h.draw_arc(Vector2.ZERO, w.r, a0 + 0.01, a1 - 0.01, 48, Color(shot_color, fade), 20.0)
		h.draw_arc(Vector2.ZERO, w.r + 3.0, a0 + 0.02, a1 - 0.02, 48, Color(1, 1, 1, 0.8 * fade), 6.0)


## A heart's outline: half anatomy, half valentine.
static func organ(r: float, swell: float) -> PackedVector2Array:
	var pts: PackedVector2Array = []
	for i: int in 40:
		var a: float = TAU * i / 40.0
		var v: Vector2 = Vector2(16.0 * pow(sin(a), 3.0), -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))) / 16.0
		var o: Vector2 = Vector2(sin(a), -cos(a))
		pts.append((v.lerp(o, 0.42) * r * (1.0 + swell * (0.10 + 0.05 * sin(a * 2.0)))).rotated(0.22))
	return pts


func _draw_heart(h: Heart, col: Color, beat: float, t: float) -> void:
	var r: float = core_radius * (0.96 + (0.25 if h.phase == Heart.Phase.DYING else 0.0) * sin(t * 40.0) * 0.3)
	var white: bool = h.flash > 0.0 or (h.phase == Heart.Phase.DYING and fmod(t * 9.0, 1.0) > 0.6)
	var body: Color = Color.WHITE if white else col
	var dark: Color = body if white else col.darkened(0.38)
	var glow: float = h.open_k
	if glow > 0.0:
		h.draw_circle(Vector2.ZERO, r * (1.65 + 0.35 * beat), Color(col, 0.16 * glow))
		h.draw_circle(Vector2.ZERO, r * (1.3 + 0.25 * beat), Color(col, 0.22 * glow))
	for v: Array in [[Vector2(-0.12, -0.55), Vector2(-0.22, -1.1), Vector2(0.18, -1.42), Vector2(0.62, -1.2), 0.2],
			[Vector2(-0.5, -0.5), Vector2(-0.72, -0.95), Vector2(-0.78, -1.3), Vector2(-0.7, -1.5), 0.13],
			[Vector2(0.45, -0.5), Vector2(0.8, -0.78), Vector2(1.12, -0.8), Vector2(1.35, -0.72), 0.13],
			[Vector2(0.05, 0.75), Vector2(0.0, 1.1), Vector2(-0.18, 1.32), Vector2(-0.45, 1.4), 0.1]]:
		var pts: PackedVector2Array = []
		for k: int in 9:
			pts.append((v[0] as Vector2).bezier_interpolate(v[1], v[2], v[3], k / 8.0) * r)
		FoeKit.limb(h, pts, r * float(v[4]) * (1.0 + 0.25 * beat), r * float(v[4]) * 0.8, dark, 5.0)
		h.draw_circle(pts[-1], r * float(v[4]) * 0.45, FoeKit.INK)
	var shape: PackedVector2Array = organ(r, beat)
	FoeKit.poly(h, shape, body, 8.0)
	var inner: PackedVector2Array = organ(r * 0.72, beat)
	for i: int in inner.size():
		inner[i] += Vector2(-r * 0.07, -r * 0.07)
	h.draw_colored_polygon(inner, body.lightened(0.0 if white else 0.12 + 0.2 * beat))
	for i: int in 6:  # veins
		var a: float = i * 1.05 + 0.4
		var from: Vector2 = Vector2.from_angle(a) * r * 0.2
		var to: Vector2 = Vector2.from_angle(a + 0.25) * r * 0.86
		var mid: Vector2 = from.lerp(to, 0.5) + (to - from).orthogonal() * 0.18 * (1.0 if i % 2 == 0 else -1.0)
		h.draw_polyline([from, mid, to], dark, 5.0)
		h.draw_line(mid, mid + (to - from).rotated(0.9) * 0.3, dark, 3.5)
	h.draw_circle(Vector2(-r * 0.38, -r * 0.42), r * 0.13, Color(1, 1, 1, 0.75))
	draw_mark(h, r, t)


## The casing: a ring of plates for every layer it has left, turning against each other. They fold out as it opens.
func _draw_plates(h: Heart, t: float, back: bool) -> void:
	var out: float = smoothstep(0.0, 1.0, h.open_k)
	var layers: int = rounds - h.round_
	for layer: int in layers:
		var r1: float = lerpf(shell_at(rounds - 1), h._shell, float(layer) / maxf(1.0, layers - 1)) if layers > 1 else h._shell
		var r0: float = maxf(core_radius * (0.55 if layer == 0 else 1.15), r1 - 62.0) if layer > 0 else core_radius * 0.55
		if back:  # the dark behind the plates
			if layer == layers - 1:
				var dark: float = lerpf(r1, core_radius * 1.8, out)  # (it draws in as the plates go)
				h.draw_circle(Vector2.ZERO, dark + 9.0, FoeKit.INK)
				h.draw_circle(Vector2.ZERO, dark - 2.0, plate_color.darkened(0.62))
			continue
		var n: int = 6 + layer * 2
		var turn: float = t * (0.12 + 0.05 * layer) * (1.0 if layer % 2 == 0 else -1.0)
		for i: int in n:
			var a: float = turn + TAU * i / n
			var half: float = PI / n * 0.93 * (1.0 - 0.5 * out)
			var push: Vector2 = Vector2.from_angle(a) * out * (r1 - r0 * 0.45 + 24.0)
			var pts: PackedVector2Array = []
			for k: int in 6:
				pts.append(push + Vector2.from_angle(a - half + half * 2.0 * k / 5.0) * r1)
			var thin: float = lerpf(r0, maxf(r0, r1 - 46.0), out)
			for k: int in 4:
				pts.append(push + Vector2.from_angle(a + half - half * 2.0 * k / 3.0) * thin)
			var c: Color = plate_color.lightened(0.09 * layer + (0.05 if i % 2 == 0 else 0.0))
			FoeKit.poly(h, pts, c.lerp(SHIELD_TINT, 0.35 * h.flare), 5.0)
			FoeKit.disc(h, push + Vector2.from_angle(a) * (r1 - 20.0), 7.0, c.lightened(0.3), 3.0)


const SHIELD_TINT: Color = Color("#c9f4ff")


func _draw_shield(h: Heart, t: float) -> void:
	if h.bubble <= 0.01:
		return
	var r: float = h.def.radius * (1.0 + 0.012 * sin(t * 3.0)) * h.bubble + 14.0
	h.draw_circle(Vector2.ZERO, r, Color(FoeKit.SHIELD, 0.07 + 0.22 * h.flare))
	for s: float in [1.0, -1.0]:
		var pts: PackedVector2Array = []
		for i: int in 13:
			pts.append(Vector2.from_angle(t * 0.35 * s + TAU * i / 12.0) * r)
		h.draw_polyline(pts, FoeKit.INK, 9.0)
		h.draw_polyline(pts, FoeKit.SHIELD.lerp(Color.WHITE, h.flare), 4.5)
	# What's still to do: lit pips round it.
	for i: int in h.need:
		var p: Vector2 = Vector2.from_angle(-PI / 2.0 + (i - (h.need - 1) * 0.5) * 0.16) * (r + 26.0)
		FoeKit.disc(h, p, 9.0, FoeKit.INK if i < h.done else FoeKit.SHIELD, 4.0)
