@tool
class_name CannoneerBrain
extends SoldierBrain
## A soldier on a hoverboard with a beam cannon over its shoulder, bigger than it is. Two lines show where, then
## a very wide laser goes right across the screen (the Forge's), and as much energy again blows out of the back
## of the thing: don't stand behind it either.

@export_group("Beam")
@export_range(0, 5, 0.05, "suffix:s") var fires: float = 1.5
@export_range(0, 5000, 50, "suffix:px") var reach: float = 2600.0
@export_range(10, 600, 5, "suffix:px") var width: float = 130.0
## How fast it aims while it winds up, till this far through it, and while it fires.
@export_range(0, 10, 0.05, "suffix:rad/s") var wind_up_turn: float = 1.3
@export_range(0, 1, 0.05) var commits: float = 0.6
@export_range(0, 5, 0.01, "suffix:rad/s") var turn: float = 0.12
## The most it can aim up or down.
@export_range(0, 1.5, 0.05, "suffix:rad") var tilts: float = 1.0
@export_group("Back blast")
@export_range(0, 1000, 10, "suffix:px") var blast: float = 210.0

const FRONT: float = 2.3  ## the cannon's ends from where it rests on the shoulder, in radii
const BACK: float = 1.75


func draw_reach() -> float:
	return reach


func _shoulder(e: Enemy) -> Vector2:
	return FoeKit.carried(e, Vector2(-0.12, -0.62) * e.def.radius)


## Down of level, from the shoulder to you.
func _toward(e: Enemy, combat: Combat) -> float:
	var to: Vector2 = combat.player.position - e.position - _shoulder(e)
	return clampf(atan2(to.y, absf(to.x)), -tilts, tilts)


func think(e: Enemy, combat: Combat, delta: float) -> void:
	if not e.state.has("flames"):
		var f: FoeFlames = FoeFlames.new(FoeFlames.ENERGY)
		f.rise = 60.0
		f.drag = 4.5
		e.state.flames = f
		e.state.el = 0.0
	var flames: FoeFlames = e.state.flames
	flames.step(delta, FoeKit.solids_of(e))
	flames.hurt(combat)
	var left: float = e.state.get("left", 0.0)
	var committed: bool = left > 0.0 or e.tell >= commits
	ride(e, combat, committed, 0.0, 0.12 if left > 0.0 or e.tell > 0.0 else 1.0, delta)
	var el: float = e.state.el
	var want: float = _toward(e, combat)
	if left > 0.0:
		e.state.left = left - delta
		e.state.el = move_toward(el, want, turn * delta)
		_burn(e, combat, delta)
		if e.state.left <= 0.0:
			e.fire = every
		return
	if e.tell <= 0.0:
		e.state.el = move_toward(el, want, 2.2 * delta)
		if (combat.player.position - e.position).length() > sight or e.confused():
			return
	e.fire -= delta
	if e.fire > wind_up or not ready(e):
		if e.tell <= 0.0:
			e.fire = maxf(e.fire, wind_up)
		return
	e.tell = clampf(1.0 - e.fire / wind_up, 0.001, 1.0)
	if e.tell < commits:
		e.state.el = move_toward(el, want, wind_up_turn * delta)
	var back: Vector2 = -pointing(e, e.state.el)
	if randf() < e.tell * 30.0 * delta:  # it's leaking out already
		flames.puff(e.position + _shoulder(e) + back * e.def.radius * BACK, back * 160.0, 9.0, 0.35)
	if e.fire <= 0.0:
		e.tell = 0.0
		e.state.left = fires
		e.vel += back * 260.0
		combat.add_shake(7.0)
		Sfx.play(&"release_full", e.position)


func _burn(e: Enemy, combat: Combat, delta: float) -> void:
	var dir: Vector2 = pointing(e, e.state.el)
	var gone: float = fires - float(e.state.left)
	combat.add_shake(1.5)
	var far: PackedFloat32Array = [reach, reach]
	var to: Vector2 = combat.player.position - e.position - _shoulder(e) - dir * e.def.radius * FRONT * 0.8
	if ForgeBrain.in_beam(to, dir.angle(), width * 0.5 * clampf(gone / 0.15, 0.0, 1.0), far, combat.player.radius() * 0.6):
		var side: Vector2 = dir.orthogonal()
		combat.hurt_player(side * (1.0 if side.dot(to) >= 0.0 else -1.0), 2.0)
	var flames: FoeFlames = e.state.flames
	e.state.puffs = float(e.state.get("puffs", 0.0)) + delta * (90.0 if gone < 0.25 else 42.0)
	while e.state.puffs >= 1.0:
		e.state.puffs -= 1.0
		flames.puff(e.position + _shoulder(e) - dir * e.def.radius * BACK, -dir * blast * 5.0, 26.0, 0.5, 1, 0.42)


func _draw_pack(e: Enemy, _col: Color, _t: float) -> void:
	if e.state.has("flames"):
		(e.state.flames as FoeFlames).draw(e)


func _draw_weapon(e: Enemy, col: Color, t: float) -> void:
	var r: float = e.def.radius
	var at: Vector2 = _shoulder(e)
	var dir: Vector2 = pointing(e, e.state.get("el", 0.0))
	var over: float = -1.0 if FoeKit.trailing(e) < 0.0 else 1.0
	var left: float = e.state.get("left", 0.0)
	var kick: float = -r * 0.25 * clampf(left / fires, 0.0, 1.0)
	at += dir * kick
	e.draw_set_transform(at + dir * r * FRONT * 0.8, dir.angle())
	if e.tell > 0.0 and ready(e):
		for y: float in [-0.5, 0.5]:
			for line: Array in [[FoeKit.INK, 7.0], [ForgeBrain.BEAM, 3.0]]:
				e.draw_line(Vector2(0, y * r * 0.8), Vector2(r * 1.6, y * width), Color(line[0], e.tell), line[1])
				e.draw_line(Vector2(r * 1.6, y * width), Vector2(reach, y * width), Color(line[0], e.tell), line[1])
	elif left > 0.0:
		var thick: float = clampf(minf((fires - left) / 0.15, left * 10.0), 0.02, 1.0)
		ForgeBrain.draw_wide(e, PackedFloat32Array([reach, reach, reach]), width * thick * (1.0 + 0.03 * sin(t * 60.0)), r, ForgeBrain.BEAM)
	e.draw_set_transform(at, dir.angle(), Vector2(1.0, over))
	var steel: Color = Color("#5b6478") if e.flash <= 0.0 else Color.WHITE
	var hot: Color = Color("#ffd977").lerp(Color.WHITE, e.tell if left <= 0.0 else 1.0)
	FoeKit.poly(e, [Vector2(-1.75, -0.62) * r, Vector2(-1.35, -0.46) * r, Vector2(-1.35, 0.34) * r, Vector2(-1.75, 0.5) * r], steel.darkened(0.3), 4.0)  # where it blows out
	FoeKit.poly(e, [Vector2(-1.4, -0.52) * r, Vector2(0.7, -0.58) * r, Vector2(0.95, -0.42) * r, Vector2(0.95, 0.3) * r, Vector2(0.6, 0.42) * r, Vector2(-1.4, 0.38) * r], steel, 4.0)
	for i: int in 3:  # what's building up in it
		var x: float = -0.95 + i * 0.55
		var lit: bool = left > 0.0 or e.tell * 3.0 > i
		FoeKit.poly(e, [Vector2(x, -0.3) * r, Vector2(x + 0.36, -0.3) * r, Vector2(x + 0.36, 0.14) * r, Vector2(x, 0.14) * r], hot if lit else steel.darkened(0.5), 3.0)
	FoeKit.poly(e, [Vector2(0.9, -0.36) * r, Vector2(1.7, -0.36) * r, Vector2(2.3, -0.62) * r, Vector2(2.3, 0.54) * r, Vector2(1.7, 0.26) * r, Vector2(0.9, 0.26) * r], steel.lightened(0.12), 4.0)  # its muzzle
	e.draw_line(Vector2(2.22, -0.5) * r, Vector2(2.22, 0.42) * r, hot, 6.0)
	FoeKit.poly(e, [Vector2(-0.3, -0.56) * r, Vector2(-0.2, -0.86) * r, Vector2(0.35, -0.86) * r, Vector2(0.45, -0.57) * r], steel.darkened(0.3), 3.0)  # the sight
	e.draw_set_transform(Vector2.ZERO)
	var s: float = e.state.get("side", 1.0)
	var grip: Vector2 = at + Vector2(0.72, 0.44 * over).rotated(dir.angle()) * r
	FoeKit.limb(e, [Vector2(0.2 * s, -0.25) * r, Vector2(0.75 * s, 0.3) * r, grip], r * 0.2, r * 0.17, col.darkened(0.2))
	FoeKit.disc(e, grip, r * 0.2, col, 3.0)
