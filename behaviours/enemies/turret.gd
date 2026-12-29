@tool
class_name TurretBrain
extends EnemyBrain
## Stands still, aims at you, and fires every `every` with a warning `tell` while you're in range: one shot, or
## a burst. (game/enemies/enemies.js turret; confused turrets just hold fire here.)

@export_range(0, 3000, 10, "suffix:px") var range_: float = 720.0
@export_range(0, 10, 0.05, "suffix:s") var every: float = 1.7
@export_range(0, 2, 0.05, "suffix:s") var tell: float = 0.35
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 300.0
@export var shot: ProjectileDef
@export_group("Burst")
@export_range(1, 60, 1) var burst: int = 1
@export_range(0, 2, 0.01, "suffix:s") var gap: float = 0.1
## Random aim error each way.
@export_range(0, 1, 0.01, "suffix:rad") var spread: float = 0.0
## How fast its barrel follows you: always, and in a burst. 0: at once.
@export_range(0, 20, 0.1, "suffix:rad/s") var turn: float = 0.0
@export_range(0, 20, 0.1, "suffix:rad/s") var turn_firing: float = 0.0
## Barrels, side by side, firing in turn. 0: it has the plain turret's look.
@export_range(0, 6, 1) var barrels: int = 0


func moves_itself() -> bool:
	return true


func draw_reach() -> float:
	return 60.0


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	var left: int = e.state.get("left", 0)
	var rate: float = turn_firing if left > 0 else turn
	e.aim = to.normalized() if rate <= 0.0 else Vector2.from_angle(rotate_toward(e.aim.angle(), to.angle(), rate * delta))
	e.state.kick = float(e.state.get("kick", 0.0)) * exp(-14.0 * delta)
	if e.confused():
		left = 0
		e.state.left = 0
	if left > 0:
		e.fire -= delta
		while e.fire <= 0.0 and left > 0:
			left -= 1
			e.fire += gap if left > 0 else every
			_shoot(e)
		e.state.left = left
	elif to.length() < range_ and not e.confused():
		e.fire -= delta
		e.tell = 1.0 - e.fire / tell if e.fire < tell else 0.0
		if e.fire <= 0.0:
			e.tell = 0.0
			_shoot(e)
			e.state.left = burst - 1
			e.fire = gap if burst > 1 else every
	else:
		e.fire = maxf(e.fire, tell + 0.2)  # a moment's notice when you come into range
		e.tell = 0.0


func _shoot(e: Enemy) -> void:
	var n: int = e.state.get("shots", 0)
	e.state.shots = n + 1
	e.state.kick = 1.0
	var side: float = (n % barrels - (barrels - 1) * 0.5) * _between(e) if barrels > 1 else 0.0
	e.shoot(shot, e.aim.rotated(randf_range(-spread, spread)) * shot_speed, e.aim * e.def.radius * (1.0 if barrels == 0 else 1.7) + e.aim.orthogonal() * side)


func _between(e: Enemy) -> float:
	return e.def.radius * 0.42


## The barrels on a dome, bolted to whatever it stands on.
func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	if barrels == 0:
		return false
	var r: float = e.def.radius
	if not e.state.has("up"):
		var solids: Solids = FoeKit.solids_of(e)
		e.state.up = solids.normal_at(e.position, r * 3.0, Vector2.UP) if solids != null else Vector2.UP
	var kick: float = e.state.get("kick", 0.0)
	var n: int = e.state.get("shots", 0)
	e.draw_set_transform(Vector2.ZERO, (e.state.up as Vector2).angle() + PI / 2.0)
	FoeKit.poly(e, [Vector2(-r * 0.7, 0), Vector2(r * 0.7, 0), Vector2(r * 1.25, r * 1.0), Vector2(-r * 1.25, r * 1.0)], col.darkened(0.45), 3.0)
	for s: float in [-1.0, 1.0]:
		e.draw_circle(Vector2(s * r * 0.85, r * 0.78), r * 0.1, FoeKit.CREAM)
	e.draw_set_transform(Vector2.ZERO, e.aim.angle())
	for i: int in barrels:
		var y: float = (i - (barrels - 1) * 0.5) * _between(e)
		var back: float = -r * 0.4 * kick if i == posmod(n - 1, barrels) else 0.0
		var w: float = r * (0.17 if barrels > 1 else 0.3)
		FoeKit.poly(e, [Vector2(0, y - w), Vector2(r * 1.7 + back, y - w), Vector2(r * 1.7 + back, y + w), Vector2(0, y + w)], Color("#8d98a8") if e.flash <= 0.0 else Color.WHITE, 3.0)
		FoeKit.poly(e, [Vector2(r * 1.4 + back, y - w * 1.35), Vector2(r * 1.75 + back, y - w * 1.35), Vector2(r * 1.75 + back, y + w * 1.35), Vector2(r * 1.4 + back, y + w * 1.35)], col.darkened(0.3), 3.0)
		if kick > 0.45 and i == posmod(n - 1, barrels):  # its flash
			FoeKit.poly(e, [Vector2(r * 1.8, y - w), Vector2(r * (2.2 + 0.7 * kick), y), Vector2(r * 1.8, y + w)], Color("#fff3c4"), 2.0)
	FoeKit.disc(e, Vector2.ZERO, r, FoeKit.blink(col, e.tell), 3.0)
	FoeKit.eye(e, Vector2(r * 0.25, 0), r * (0.36 + 0.1 * e.tell), Vector2.RIGHT, col.darkened(0.45))
	e.draw_set_transform(Vector2.ZERO)
	return true
