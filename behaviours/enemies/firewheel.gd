@tool
class_name FirewheelBrain
extends EnemyBrain
## A pinwheel that spins fire: its arms are burners. They glow, then breathe flames while it whips fast
## back and forth, coming at you. The flames never quite meet: there's a gap between each two.

@export_range(2, 8, 1) var arms: int = 3
@export_range(0, 5, 0.05) var arm_length: float = 1.8
## How fast it turns while it isn't firing.
@export_range(0, 10, 0.05, "suffix:rad/s") var turn: float = 1.1
@export_group("Fire")
@export_range(0, 20, 0.1, "suffix:s") var every: float = 2.2
@export_range(0, 5, 0.05, "suffix:s") var wind_up: float = 0.8
@export_range(0, 10, 0.1, "suffix:s") var burn: float = 3.0
## From the end of an arm.
@export_range(0, 1000, 10, "suffix:px") var reach: float = 270.0
## Half its thickness where it's widest.
@export_range(1, 100, 1, "suffix:px") var width: float = 22.0
## How far it swings each way, and how long there and back takes.
@export_range(0, 3.1, 0.05, "suffix:rad") var swing: float = 0.75
@export_range(0.1, 5, 0.05, "suffix:s") var beat: float = 0.85
## Starts within this.
@export_range(0, 2000, 10, "suffix:px") var near: float = 460.0
const POINTS: int = 8


func draw_reach() -> float:
	return reach + 80.0


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	var close: bool = to.length() < sight and not e.confused()
	var r: float = e.def.radius
	var burning: float = e.state.get("burning", 0.0)
	var a: float = e.state.get("a", 0.0)
	e.tell = 0.0
	if burning > 0.0:
		e.state.burning = burning - delta
		var t: float = burn - e.state.burning
		e.state.a = float(e.state.mid) + swing * sin(t * TAU / beat)
		e.state.rate = swing * TAU / beat * cos(t * TAU / beat)
		e.state.out = clampf(minf(t / 0.25, e.state.burning / 0.2), 0.0, 1.0)
		_burn(e, combat)
		if e.state.burning <= 0.0:
			e.fire = every
			e.state.out = 0.0
	else:
		e.state.a = a + turn * (1.0 - e.tell) * delta
		e.state.rate = 0.0
		if close or e.fire < wind_up:
			e.fire -= delta
		if e.fire < wind_up:
			if to.length() > near and not e.state.get("lit", false):
				e.fire = wind_up  # (waits, ready, till it's nearer)
			else:
				e.state.lit = true
				e.tell = clampf(1.0 - e.fire / wind_up, 0.001, 1.0)
				e.state.a = a + turn * (1.0 - e.tell) * delta
				if e.fire <= 0.0:
					e.tell = 0.0
					e.state.lit = false
					e.state.mid = e.state.a
					e.state.burning = burn
					Sfx.play(&"release", e.position)
	if close:
		Motions.keep_distance(e, to, 130.0 if burning > 0.0 or e.tell > 0.0 else 300.0, speed, 2.5, 0.6, delta)
	else:
		Motions.go_home(e, speed, 2.0, delta)
	Motions.separate(e, combat.enemies, r * 7.0, 600.0, delta)
	Motions.cap(e, speed, 0.7 if burning > 0.0 else 1.0)
	var tips: PackedVector2Array = []
	var radii: PackedFloat32Array = []
	for i: int in arms:
		tips.append(e.position + Vector2.from_angle(e.state.a + TAU * i / arms) * r * arm_length)
		radii.append(r * 0.45)
	e.parts = tips
	e.part_radius = radii


func _burn(e: Enemy, combat: Combat) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	var lens: PackedFloat32Array = []
	for i: int in arms:
		var d: Vector2 = Vector2.from_angle(e.state.a + TAU * i / arms)
		var from: Vector2 = e.position + d * e.def.radius * arm_length
		lens.append(FoeKit.beam_length(solids, from, d, reach * e.state.out))
		var line: PackedVector2Array = flame(e, i, lens[i])
		for k: int in line.size() - 1:
			if FoeKit.hurt_line(combat, e.position + line[k], e.position + line[k + 1], width * 0.6):
				break
	e.state.lens = lens


## The middle of an arm's flame, dragged back as it swings (in the enemy's own coordinates); or its first
## `share` of the way.
func flame(e: Enemy, i: int, length: float, share: float = 1.0) -> PackedVector2Array:
	var d: Vector2 = Vector2.from_angle(float(e.state.a) + TAU * i / arms)
	var lag: float = float(e.state.get("rate", 0.0)) * -9.0
	var line: PackedVector2Array = []
	for k: int in POINTS + 1:
		var u: float = share * k / POINTS
		line.append(d * (e.def.radius * arm_length + length * u) + d.orthogonal() * lag * -u * u)
	return line


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var a: float = e.state.get("a", 0.0)
	var hot: Color = Color("#ff7a2e").lerp(Color("#fff3c4"), e.tell)
	var lens: PackedFloat32Array = e.state.get("lens", PackedFloat32Array())
	if float(e.state.get("out", 0.0)) > 0.0 and lens.size() == arms:
		for i: int in arms:
			_draw_flame(e, i, lens[i], t)
	for i: int in arms:
		var d: Vector2 = Vector2.from_angle(a + TAU * i / arms)
		var side: Vector2 = d.orthogonal() * r
		if e.tell > 0.0:  # a lick at each burner, growing
			var lick: float = r * (0.4 + 1.6 * e.tell * absf(sin(t * 19.0 + i * 2.0)))
			FoeKit.poly(e, [d * r * arm_length + side * 0.25, d * (r * arm_length + lick), d * r * arm_length - side * 0.25], hot)
		FoeKit.poly(e, [d * r * 0.5 + side * 0.2, d * r * (arm_length - 0.35) + side * 0.2, d * r * (arm_length - 0.35) - side * 0.2, d * r * 0.5 - side * 0.2], col.darkened(0.45), 3.0)
		FoeKit.poly(e, [d * r * (arm_length - 0.5) + side * 0.28, d * r * (arm_length + 0.2) + side * 0.5,
			d * r * (arm_length + 0.2) - side * 0.5, d * r * (arm_length - 0.5) - side * 0.28], col, 3.0)
		e.draw_line(d * r * (arm_length + 0.08) + side * 0.34, d * r * (arm_length + 0.08) - side * 0.34, hot, 5.0)
	FoeKit.disc(e, Vector2.ZERO, r * 0.95, FoeKit.blink(col, e.tell), 4.0)
	for i: int in arms:  # flames cut into its hub
		var d: Vector2 = Vector2.from_angle(a + TAU * (i + 0.5) / arms)
		FoeKit.poly(e, [d.rotated(0.45) * r * 0.62, d * r * 0.88, d.rotated(-0.45) * r * 0.62], hot)
	var look: Vector2 = (Combat.current.player.position - e.position).normalized() if Combat.current != null else Vector2.RIGHT
	FoeKit.eye(e, Vector2.ZERO, r * 0.42, look)
	return true


## Flat tongues of fire, one inside the other, with a dark edge.
func _draw_flame(e: Enemy, i: int, length: float, t: float) -> void:
	if length < 20.0:
		return
	for layer: Array in [[1.0, 1.0, Color("#ff5a1f")], [0.82, 0.66, Color("#ffb03c")], [0.6, 0.34, Color("#fff3c4")]]:
		var mid: PackedVector2Array = flame(e, i, length, layer[0])
		var left: PackedVector2Array = []
		var right: PackedVector2Array = []
		for k: int in mid.size() - 1:
			var u: float = float(k) / POINTS
			var w: float = width * layer[1] * lerpf(0.4, 1.0, minf(1.0, u * 2.5)) * (1.0 - 0.45 * u * u)
			w *= 1.0 + 0.22 * sin(t * 31.0 - k * 1.9 + i)
			var side: Vector2 = (mid[k + 1] - mid[k]).normalized().orthogonal() * w
			left.append(mid[k] + side)
			right.append(mid[k] - side)
		right.reverse()
		var pts: PackedVector2Array = left
		pts.append(mid[mid.size() - 1])
		pts.append_array(right)
		if layer[0] == 1.0:
			var edge: PackedVector2Array = pts.duplicate()
			edge.append(pts[0])
			e.draw_polyline(edge, FoeKit.INK, 9.0)
		e.draw_colored_polygon(pts, layer[2])
