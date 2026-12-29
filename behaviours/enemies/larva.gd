@tool
class_name LarvaBrain
extends EnemyBrain
## A Moth Queen's young: a fat little grub that humps along through the air after you, faster and fatter as it
## goes. Let it live and it bursts, and if you're near it wraps you in silk: you're stuck for a moment. Shot
## first, it only pops.

@export_range(0, 60, 0.1, "suffix:s") var fuse: float = 6.0
## Shakes and blinks this long before it bursts.
@export_range(0, 5, 0.05, "suffix:s") var warn: float = 1.2
@export_range(0, 1000, 5, "suffix:px") var reach: float = 150.0
## How long you're stuck.
@export_range(0, 10, 0.1, "suffix:s") var holds: float = 1.7
@export_range(0, 10, 0.1, "suffix:rad/s") var turn: float = 3.2
const SEGMENTS: int = 4


func moves_itself() -> bool:
	return true


func draw_reach() -> float:
	return reach


## How fat it is, `left` seconds before it bursts.
func fat(left: float) -> float:
	return lerpf(1.0, 1.55, 1.0 - clampf(left / maxf(fuse, 0.01), 0.0, 1.0))


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	if not e.state.has("left"):
		e.state.left = fuse * randf_range(0.9, 1.15)
		e.state.heading = e.vel.angle() if e.vel.length() > 1.0 else to.angle()
		e.state.push = e.vel
		e.state.phase = randf() * TAU
		FoeKit.grow_body(e, SEGMENTS, e.def.radius * 0.95, Vector2.from_angle(e.state.heading), e.def.radius * 0.95, e.def.radius * 0.6)
	e.state.left -= delta
	var left: float = e.state.left
	e.tell = clampf(1.0 - left / warn, 0.0, 1.0)
	if left <= 0.0 or (to.length() < e.def.radius + combat.player.radius() + 4.0 and left < fuse - 0.8):
		_burst(e, combat, to)
		return
	var h: float = rotate_toward(e.state.heading, to.angle() + sin(e.clock * 4.0 + e.state.phase) * 0.6, turn * delta)
	e.state.heading = h
	var hump: float = 0.55 + 0.45 * sin(e.clock * 9.0 + e.state.phase)  # it goes in little heaves
	var fast: float = speed * lerpf(1.0, 1.9, 1.0 - clampf(left / fuse, 0.0, 1.0)) * hump * (0.35 if e.tell > 0.0 else 1.4)
	e.state.push = (e.state.push as Vector2) * exp(-3.0 * delta)
	for o: Enemy in combat.enemies:  # (they don't bunch up)
		if o != e and is_instance_valid(o) and o.def == e.def and o.alive():
			var off: Vector2 = e.position - o.position
			var room_for: float = e.def.radius * 5.0
			if off.length() < room_for and off.length() > 0.5:
				e.state.push += off.normalized() * 900.0 * (1.0 - off.length() / room_for) * delta
	e.position += (Vector2.from_angle(h) * fast + (e.state.push as Vector2)) * delta
	e.vel = Vector2.from_angle(h) * fast
	var solids: Solids = FoeKit.solids_of(e)
	if solids != null:
		e.position = solids.push_out(e.position, e.def.radius)
	FoeKit.keep_in(e, e.def.radius)
	FoeKit.follow(e, e.def.radius * (0.8 + 0.3 * hump))


func _burst(e: Enemy, combat: Combat, to: Vector2) -> void:
	e.state.spent = true
	FoeBlast.burst(e, e.position, reach, PlayerWebs.SILK, false, 0.0)
	combat.fx.sparks(e.position, PlayerWebs.SILK, 16, 1.6)
	if to.length() < reach + combat.player.radius() * 0.5 and not combat.player.dead:
		combat.player.webs.cocoon(holds)
	e.die()


func died(e: Enemy, combat: Combat) -> void:
	combat.fx.ink(e.position, Vector2.UP, e.def.color, 6 if e.state.get("spent", false) else 12, 1.1)
	for p: Vector2 in e.parts:
		combat.fx.ink(p, Vector2.UP, e.def.color, 3, 0.8)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	if not e.state.has("left"):
		return true
	var r: float = e.def.radius * fat(e.state.left) * (1.0 + 0.1 * e.tell * sin(t * 45.0))
	var hot: Color = FoeKit.blink(col, e.tell)
	if e.tell > 0.0:
		e.draw_arc(Vector2.ZERO, reach, 0.0, TAU, 40, Color(PlayerWebs.SILK, 0.25 + 0.4 * e.tell), 3.0)
	for i: int in range(e.parts.size() - 1, -1, -1):  # fat rolls, the last ones thinner
		var q: Vector2 = e.parts[i] - e.position
		var br: float = r * lerpf(0.98, 0.55, float(i) / maxf(1.0, SEGMENTS - 1)) * (1.0 + 0.09 * sin(e.clock * 9.0 - i * 1.3))
		for s: float in [-1.0, 1.0]:  # stubs of feet
			var side: Vector2 = Vector2.from_angle(float(e.state.heading)).orthogonal() * s
			FoeKit.disc(e, q + side * br * 0.85, br * 0.24, hot.darkened(0.35), 3.0)
		FoeKit.disc(e, q, br, hot if i % 2 == 1 else hot.darkened(0.14), 3.0)
		e.draw_circle(q, br * 0.3, Color(PlayerWebs.SILK, 0.35 + 0.6 * e.tell))  # the silk in it
	e.draw_set_transform(Vector2.ZERO, e.state.heading)
	FoeKit.disc(e, Vector2.ZERO, r, hot, 3.0)
	for s: float in [-1.0, 1.0]:
		FoeKit.eye(e, Vector2(r * 0.35, s * r * 0.45), r * 0.27, Vector2.RIGHT)
		FoeKit.poly(e, [Vector2(r * 0.8, s * r * 0.1), Vector2(r * 1.3, s * r * 0.3), Vector2(r * 0.7, s * r * 0.42)], Color("#7a3550"), 2.5)
	e.draw_set_transform(Vector2.ZERO)
	return true
