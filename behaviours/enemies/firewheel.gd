@tool
class_name FirewheelBrain
extends EnemyBrain
## A pinwheel that spins fire: its arms are burners. They glow, then pour out flames while it goes twice right
## round, coming at you. The flames trail behind the arms in a spiral; go round with a gap between two.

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
## Half a flame's width at its biggest.
@export_range(1, 100, 1, "suffix:px") var width: float = 30.0
## Whole turns it makes while it burns, gathering speed and slowing down again.
@export_range(0.25, 10, 0.25) var turns: float = 2.0
## Starts within this.
@export_range(0, 2000, 10, "suffix:px") var near: float = 460.0
const PUFFS: float = 26.0  ## flames a second, from each arm


## How far through its turning it is, k (0 → 1) through the burn.
static func spun(k: float) -> float:
	return k - sin(TAU * k) / TAU * 0.7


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
		e.state.a = float(e.state.mid) + float(e.state.way) * turns * TAU * spun(t / burn)
		e.state.out = clampf(minf(t / 0.25, e.state.burning / 0.2), 0.0, 1.0)
		_burn(e, delta)
		if e.state.burning <= 0.0:
			e.fire = every
			e.state.out = 0.0
	else:
		e.state.a = a + turn * (1.0 - e.tell) * delta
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
					e.state.way = 1.0 if randf() < 0.5 else -1.0
					e.state.burning = burn
					Sfx.play(&"release", e.position)
	if close:
		Motions.keep_distance(e, to, 130.0 if burning > 0.0 or e.tell > 0.0 else 300.0, speed, 2.5, 0.6, delta)
	else:
		Motions.go_home(e, speed, 2.0, delta)
	Motions.separate(e, combat.enemies, r * 7.0, 600.0, delta)
	Motions.cap(e, speed, 0.7 if burning > 0.0 else 1.0)
	if e.state.has("flames"):
		(e.state.flames as FoeFlames).step(delta, FoeKit.solids_of(e))
		(e.state.flames as FoeFlames).hurt(combat)
	var tips: PackedVector2Array = []
	var radii: PackedFloat32Array = []
	for i: int in arms:
		tips.append(e.position + Vector2.from_angle(e.state.a + TAU * i / arms) * r * arm_length)
		radii.append(r * 0.45)
	e.parts = tips
	e.part_radius = radii


## Flames out of the end of each arm.
func _burn(e: Enemy, delta: float) -> void:
	if not e.state.has("flames"):
		var made: FoeFlames = FoeFlames.new()
		made.drag = 1.6
		made.rise = 200.0
		e.state.flames = made
	e.state.next = float(e.state.get("next", 0.0)) - delta
	while e.state.next <= 0.0:
		e.state.next += 1.0 / PUFFS
		for i: int in arms:
			var d: Vector2 = Vector2.from_angle(e.state.a + TAU * i / arms)
			# (slowing as they go, they get `reach` far)
			(e.state.flames as FoeFlames).puff(e.position + d * e.def.radius * (arm_length + 0.15), d * reach * 2.1 * float(e.state.out) + e.vel, width, 0.75, 1, 0.1)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var a: float = e.state.get("a", 0.0)
	var hot: Color = Color("#ff7a2e").lerp(Color("#fff3c4"), e.tell)
	if e.state.has("flames"):
		(e.state.flames as FoeFlames).draw(e)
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
