@tool
class_name WarpWyrmlingBrain
extends EnemyBrain
## A young Warp Wyrm. It weaves about near you, right through terrain; then it glows, and darts past you with the
## warp tearing open behind it (WarpTear). The tear stays a while and hurts to touch: don't get boxed in.

@export_range(1, 40, 1) var segments: int = 9
@export_range(0.2, 3, 0.05) var spacing: float = 1.05
## It circles about this far from you.
@export_range(0, 1000, 10, "suffix:px") var keep: float = 300.0
@export_range(0, 20, 0.1, "suffix:rad/s") var turn: float = 3.4
@export_group("Tearing")
@export_range(0, 20, 0.1, "suffix:s") var every: float = 2.6
@export_range(0, 5, 0.05, "suffix:s") var wind_up: float = 0.6
## The dart lasts this long, this fast, and weaves this much.
@export_range(0, 10, 0.05, "suffix:s") var tears: float = 1.5
@export_range(0, 3000, 10, "suffix:px/s") var tear_speed: float = 620.0
@export_range(0, 10, 0.1, "suffix:rad/s") var tear_turn: float = 1.9
## Its tear stays open this long.
@export_range(0, 20, 0.1, "suffix:s") var lasts: float = 1.9

const VIOLET: Color = Color("#8a4dff")
const SHELL: Color = Color("#191022")
const PALE: Color = Color("#e6d4ff")


func moves_itself() -> bool:
	return true


func draw_reach() -> float:
	return 260.0


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	if not e.state.has("heading"):
		e.state.heading = to.angle() + randf_range(-0.8, 0.8)
		e.state.way = 1.0 if randf() < 0.5 else -1.0
		e.state.phase = randf() * TAU
		e.fire = every * randf_range(0.5, 1.1)
		FoeKit.grow_body(e, segments, e.def.radius * spacing, Vector2.from_angle(e.state.heading), e.def.radius * 0.9, e.def.radius * 0.35)
	var h: float = e.state.heading
	var fast: float = speed
	var near: bool = to.length() < sight and not e.confused()
	var left: float = e.state.get("left", 0.0)
	var wave: float = sin(e.clock * 5.0 + e.state.phase)
	if left > 0.0:  # tearing
		e.state.left = left - delta
		fast = tear_speed
		h = rotate_toward(h, to.angle(), tear_turn * delta) if to.length() > 220.0 and not e.state.get("past", false) else h + wave * 1.2 * delta
		if to.length() < 220.0:
			e.state.past = true  # (then it only goes on)
		(e.state.tear as WarpTear).add(e.position)
		if e.state.left <= 0.0 or not near:
			_stop(e)
	else:
		var want: float = to.angle() if to.length() > keep * 1.5 else to.angle() + e.state.way * (PI * 0.5 + clampf((keep - to.length()) / keep, -0.8, 0.8))
		if e.tell > 0.0:
			want = to.angle()
			fast *= 0.45
		h = rotate_toward(h, want + wave * 0.5, turn * (1.6 if e.tell > 0.0 else 1.0) * delta)
		if near or e.tell > 0.0:
			e.fire -= delta
			if e.fire < wind_up:
				e.tell = clampf(1.0 - e.fire / wind_up, 0.001, 1.0)
			if e.fire <= 0.0:
				e.tell = 0.0
				e.state.left = tears
				e.state.past = false
				var tear: WarpTear = WarpTear.new()
				tear.lasts = lasts
				tear.width = e.def.radius * 0.62
				e.get_parent().add_child.call_deferred(tear)
				e.state.tear = tear
				Sfx.play(&"tear", e.position)
	e.state.heading = h
	e.vel = e.vel.lerp(Vector2.from_angle(h) * fast, 1.0 - exp(-7.0 * delta))
	e.position += e.vel * delta
	for o: Enemy in combat.enemies:  # (they don't bunch up)
		if o != e and is_instance_valid(o) and o.def == e.def and o.alive() and left <= 0.0:
			var off: Vector2 = e.position - o.position
			if off.length() < 150.0 and off.length() > 0.5:
				e.position += off.normalized() * 90.0 * (1.0 - off.length() / 150.0) * delta
	FoeKit.keep_in(e, e.def.radius)
	FoeKit.follow(e, e.def.radius * spacing)


func _stop(e: Enemy) -> void:
	e.state.left = 0.0
	e.state.way = -float(e.state.get("way", 1.0))
	e.fire = every
	if is_instance_valid(e.state.get("tear")):
		(e.state.tear as WarpTear).done()
	e.state.erase("tear")


func died(e: Enemy, combat: Combat) -> void:
	_stop(e)
	for p: Vector2 in e.parts:
		combat.fx.sparks(p, VIOLET, 4, 1.0)


func draw(e: Enemy, _col: Color, _ink: Color, t: float) -> bool:
	if not e.state.has("heading"):
		return true
	var r: float = e.def.radius
	var tearing: bool = float(e.state.get("left", 0.0)) > 0.0
	var plain: Color = FoeKit.blink(e._tinted(e.def.color), e.tell)  # (not white all over when it's hit: lit_of)
	var before: PackedVector2Array = [e.position]
	before.append_array(e.parts)
	for i: int in range(e.parts.size() - 1, -1, -1):
		var q: Vector2 = e.parts[i] - e.position
		var br: float = e.part_radius[i]
		var part_lit: float = FoeKit.lit_of(e, i)
		var hot: Color = plain.lerp(Color.WHITE, part_lit)
		var shell: Color = SHELL.lerp(Color.WHITE, part_lit)
		e.draw_set_transform(q, (before[i] - e.parts[i]).angle())
		for s: float in [-1.0, 1.0]:  # little fins
			FoeKit.poly(e, [Vector2(br * 0.4, s * br * 0.7), Vector2(-br * 0.9, s * br * (1.6 + 0.2 * sin(t * 12.0 + i))), Vector2(-br * 0.3, s * br * 0.7)], hot.darkened(0.25), 2.0)
		FoeKit.disc(e, Vector2.ZERO, br, hot, 3.0)
		e.draw_circle(Vector2(-br * 0.1, 0), br * 0.72, shell)
		e.draw_line(Vector2(-br * 0.7, 0), Vector2(br * 0.6, 0), hot, 3.0)
	var lit: float = FoeKit.lit_of(e, -1)
	var hot: Color = plain.lerp(Color.WHITE, lit)
	var shell: Color = SHELL.lerp(Color.WHITE, lit)
	e.draw_set_transform(Vector2.ZERO, e.state.heading)
	if tearing:  # the point of it that cuts
		FoeKit.poly(e, [Vector2(r * 0.7, -r * 0.7), Vector2(r * 2.1, 0), Vector2(r * 0.7, r * 0.7)], PALE, 3.0)
	for s: float in [-1.0, 1.0]:  # horns, still short
		FoeKit.poly(e, [Vector2(r * 0.1, s * r * 0.7), Vector2(-r * 0.9, s * r * 1.35), Vector2(-r * 0.4, s * r * 0.5)], shell, 3.0)
	FoeKit.disc(e, Vector2.ZERO, r, hot, 3.0)
	FoeKit.poly(e, [Vector2(r * 0.5, 0), Vector2(0, -r * 0.85), Vector2(-r * 0.75, -r * 0.4), Vector2(-r * 0.75, r * 0.4), Vector2(0, r * 0.85)], shell, 3.0)
	for s: float in [-1.0, 1.0]:  # big eyes: it's young
		FoeKit.eye(e, Vector2(r * 0.35, s * r * 0.48), r * 0.36, Vector2.RIGHT)
		FoeKit.poly(e, [Vector2(r * 0.85, s * r * 0.15), Vector2(r * (1.4 + 0.3 * e.tell), s * r * 0.4), Vector2(r * 0.8, s * r * 0.5)], PALE, 2.0)
	e.draw_set_transform(Vector2.ZERO)
	return true
