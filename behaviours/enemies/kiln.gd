@tool
class_name KilnBrain
extends EnemyBrain
## An armoured shell with a fire in it. Shut, no shot, blast, status or super gets in. It comes close, opens
## its jaws and breathes a wide cone of fire that slowly follows you, then hangs open to cool: that's when
## anything hurts it. Punches crack the shell, open or shut; `shell` of them break it for good.

@export_range(0, 5, 0.1, "suffix:s") var stun: float = 1.8
## Punches (any Beast attack) its shell takes.
@export_range(1, 20, 1) var shell: int = 3
@export_range(0, 1000, 10, "suffix:px") var keep: float = 230.0
@export_group("Fire")
@export_range(0, 20, 0.1, "suffix:s") var every: float = 2.6
@export_range(0, 5, 0.05, "suffix:s") var wind_up: float = 0.95
@export_range(0, 5, 0.05, "suffix:s") var breath: float = 1.3
## Hangs open this long after.
@export_range(0, 5, 0.05, "suffix:s") var cool: float = 1.5
@export_range(0, 1000, 10, "suffix:px") var reach: float = 400.0
## Half the cone's width.
@export_range(0, 1.5, 0.05, "suffix:rad") var arc: float = 0.42
@export_range(0, 5, 0.05, "suffix:rad/s") var turn: float = 0.45
## Starts within this.
@export_range(0, 1000, 10, "suffix:px") var near: float = 390.0
@export_group("Aiming")
## How fast it turns after you before it opens, and as it winds up; it stops this far through that.
@export_range(0, 10, 0.05, "suffix:rad/s") var follows: float = 3.0
@export_range(0, 10, 0.05, "suffix:rad/s") var wind_up_turn: float = 4.0
@export_range(0, 1, 0.05) var commits: float = 0.7
const RAYS: int = 7


func guard(e: Enemy, dmg: float, n: Vector2, source: HitSource, _status: bool) -> float:
	if e.state.get("broken", false):
		return dmg
	if source != null and source.breaks_shields and not source.from_super:
		e.state.cracks = int(e.state.get("cracks", 0)) + 1
		if e.state.cracks >= shell:
			return FoeKit.shielded(e, dmg, n, source, stun)  # (breaks it)
		FoeKit.bounce_off(e, n)
		return dmg
	if float(e.state.get("open", 0.0)) > 0.5:
		return dmg
	FoeKit.bounce_off(e, n)
	return 0.0


func draw_reach() -> float:
	return reach


## Is `to` (from the mouth) in the cone about `face`?
static func in_cone(to: Vector2, face: float, half: float, far: float, margin: float) -> bool:
	var d: float = to.length()
	return d < far + margin and (d < margin or absf(angle_difference(face, to.angle())) < half + asin(minf(1.0, margin / d)))


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	if not e.state.has("face"):
		e.state.face = to.angle()
	var fire_left: float = e.state.get("fire_left", 0.0)
	var cooling: float = e.state.get("cooling", 0.0)
	var wide: bool = fire_left > 0.0 or cooling > 0.0 or e.tell > 0.35
	e.state.open = move_toward(float(e.state.get("open", 0.0)), 1.0 if wide else 0.0, delta * 5.0)
	if FoeKit.stunned(e, delta):
		Motions.brake(e, 6.0, delta)
		e.tell = 0.0
		e.state.fire_left = 0.0
		e.state.cooling = 0.0
		e.fire = wind_up + 0.6
		return
	if fire_left > 0.0:
		e.state.fire_left = fire_left - delta
		e.state.face = rotate_toward(e.state.face, to.angle(), turn * delta)
		e.vel -= Vector2.from_angle(e.state.face) * 160.0 * delta  # pushed back by it
		Motions.brake(e, 2.0, delta)
		_burn(e, combat, clampf((breath - e.state.fire_left) / 0.2, 0.0, 1.0))
		if e.state.fire_left <= 0.0:
			e.state.cooling = cool
		return
	if cooling > 0.0:
		e.state.cooling = cooling - delta
		Motions.brake(e, 3.0, delta)
		return
	if (to.length() > sight or e.confused()) and e.tell <= 0.0:
		Motions.go_home(e, speed, 2.0, delta)
		Motions.cap(e, speed, 1.0)
		e.fire = maxf(e.fire, wind_up)
		return
	e.fire -= delta
	if e.fire < wind_up and (e.tell > 0.0 or to.length() < near):
		if e.tell <= 0.0:
			e.fire = wind_up
		e.tell = clampf(1.0 - e.fire / wind_up, 0.001, 1.0)
		if e.tell < commits:  # (then it's committed)
			e.state.face = rotate_toward(e.state.face, to.angle(), wind_up_turn * delta)
		Motions.brake(e, 5.0, delta)
		if e.fire <= 0.0:
			e.tell = 0.0
			e.fire = every
			e.state.fire_left = breath
			e.state.fresh = true
			Sfx.play(&"release", e.position)
		return
	e.fire = maxf(e.fire, wind_up * 0.5)
	e.state.face = rotate_toward(e.state.face, to.angle(), follows * delta)
	Motions.keep_distance(e, to, keep, speed, 3.0, 0.5, delta)
	Motions.separate(e, combat.enemies, e.def.radius * 4.0, 700.0, delta)
	Motions.cap(e, speed, 1.0)


## The fire: k is how far out it has got (0 → 1).
func _burn(e: Enemy, combat: Combat, k: float) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	var step: int = int(e.state.get("ray", 0)) % RAYS  # one ray a tick is plenty for terrain
	var lens: PackedFloat32Array = e.state.get("lens", PackedFloat32Array())
	if lens.size() != RAYS or e.state.get("fresh", true):
		lens = []
		for i: int in RAYS:
			lens.append(FoeKit.beam_length(solids, e.position, _ray(e, i), reach))
	else:
		lens[step] = FoeKit.beam_length(solids, e.position, _ray(e, step), reach)
	e.state.fresh = false
	e.state.lens = lens
	e.state.ray = step + 1
	e.state.out = k
	var to: Vector2 = combat.player.position - e.position
	var off: float = angle_difference(e.state.face, to.angle())
	var ray: int = clampi(roundi((off / arc + 1.0) * 0.5 * (RAYS - 1)), 0, RAYS - 1)
	if in_cone(to, e.state.face, arc, minf(lens[ray], reach * k), combat.player.radius() * 0.6):
		combat.hurt_player(to.normalized())


func _ray(e: Enemy, i: int) -> Vector2:
	return Vector2.from_angle(float(e.state.face) + arc * (2.0 * i / (RAYS - 1) - 1.0))


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var face: float = e.state.get("face", 0.0)
	var lens: PackedFloat32Array = e.state.get("lens", PackedFloat32Array())
	if float(e.state.get("fire_left", 0.0)) > 0.0 and lens.size() == RAYS:
		for layer: Array in [[1.0, Color("#ff5a1f"), 1.0], [0.8, Color("#ffb03c"), 0.72], [0.55, Color("#fff3c4"), 0.42]]:
			var pts: PackedVector2Array = [Vector2.from_angle(face - PI / 2.0) * r * 0.3 * layer[2], ]
			for i: int in RAYS * 2 - 1:  # tongues, licking in and out
				var u: float = float(i) / (RAYS * 2 - 2)
				var far: float = lerpf(lens[i / 2], lens[mini(RAYS - 1, (i + 1) / 2)], 0.5) * float(e.state.get("out", 1.0)) * layer[0]
				far *= (1.0 if i % 2 == 0 else 0.84) - 0.07 * absf(sin(t * 23.0 + i * 1.7))
				pts.append(Vector2.from_angle(face + arc * layer[2] * (2.0 * u - 1.0)) * maxf(r, far))
			pts.append(Vector2.from_angle(face + PI / 2.0) * r * 0.3 * layer[2])
			if layer[0] == 1.0:
				e.draw_polyline(pts, FoeKit.INK, 8.0)
			e.draw_colored_polygon(pts, layer[1])
	var open: float = e.state.get("open", 0.0)
	var broken: bool = e.state.get("broken", false)
	var hit: float = clampf(float(e.state.get("block", 0.0)) / 0.12, 0.0, 1.0)
	var hot: Color = Color("#ff7a2e").lerp(Color("#fff3c4"), e.tell)
	e.draw_set_transform(Vector2.ZERO, face)
	FoeKit.disc(e, Vector2.ZERO, r * 0.8, hot if e.flash <= 0.0 else Color.WHITE, 4.0)
	FoeKit.eye(e, Vector2(r * 0.2, 0), r * 0.3, Vector2.RIGHT)
	if e.tell > 0.0:  # licks at the lips, growing
		for i: int in 3:
			var y: float = (i - 1) * r * 0.35
			e.draw_colored_polygon([Vector2(r * 0.6, y - 7.0), Vector2(r * (0.9 + 1.5 * e.tell * absf(sin(t * 19.0 + i * 2.0))), y * 1.3), Vector2(r * 0.6, y + 7.0)], hot)
	for s: float in [-1.0, 1.0]:  # the two halves of its shell, hinged at the back
		e.draw_set_transform(Vector2(-r * 0.7, 0).rotated(face), face + s * open * 0.6)
		var pts: PackedVector2Array = [Vector2(-r * 0.35, 0)]
		for i: int in 8:
			var p: Vector2 = Vector2.from_angle(PI - PI * i / 7.0) * r * 1.12 + Vector2(r * 0.72, 0)
			pts.append(Vector2(p.x, p.y * s))
		if not broken:
			for i: int in 4:  # teeth
				pts.append(Vector2(r * (1.6 - i * 0.3), s * r * (0.02 if i % 2 == 0 else 0.24)))
			FoeKit.poly(e, pts, col.lerp(Color.WHITE, hit), 4.0)
			e.draw_arc(Vector2(r * 0.72, 0), r * 0.8, s * 0.7, s * 2.4, 10, FoeKit.INK, 3.0)
			for i: int in int(e.state.get("cracks", 0)) * 2:  # a couple more for each punch
				var d: Vector2 = Vector2.from_angle(s * (0.55 + fmod(i * 0.83, 2.1)))
				var mid: Vector2 = Vector2(r * 0.72, 0)
				e.draw_polyline([mid + d * r * 1.1, mid + d.rotated(0.16) * r * 0.86, mid + d.rotated(-0.1) * r * 0.66, mid + d.rotated(0.08) * r * 0.42], FoeKit.INK, 5.0)
		else:  # what's left of it
			FoeKit.poly(e, [pts[0], pts[2], pts[3], Vector2(r * 0.35, s * r * 0.7), Vector2(r * 0.1, s * r * 0.3)], col, 4.0)
	e.draw_set_transform(Vector2.ZERO)
	if broken:
		FoeKit.draw_bubble(e, r * 1.3, t)  # (only the dizzy stars)
	return true
