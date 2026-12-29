@tool
class_name WardedEyeBrain
extends BossBrain
## A second boss eye. Wards circle it, and while any is left nothing hurts it. Break them all and it's
## open for a while, throwing rings of shots about; then a new set grows out of it. Shielded, by turns
## it stares a beam that turns after you, fires rings with a way through, and flings its wards wide.

@export_group("Wards")
## Each one's health, as a share of the eye's.
@export_range(0, 1, 0.005) var ward_health: float = 0.035
@export_range(1, 200, 1, "suffix:px") var ward_radius: float = 36.0
@export var ward_color: Color = Color("#f2b632")
@export_range(1, 20, 1) var wards: int = 6
@export_range(0, 2000, 10, "suffix:px") var orbit: float = 270.0
@export_range(-10, 10, 0.05, "suffix:rad/s") var spin: float = 0.8
## Open this long before they grow back.
@export_range(0, 60, 0.5, "suffix:s") var open_time: float = 8.0
@export_group("Stare")
@export_range(0, 5, 0.05, "suffix:s") var stare_tell: float = 1.1
@export_range(0, 10, 0.05, "suffix:s") var stare_time: float = 1.8
## How fast the beam turns after you.
@export_range(0, 5, 0.01, "suffix:rad/s") var stare_turn: float = 0.32
@export_range(0, 200, 1, "suffix:px") var stare_width: float = 34.0
@export_group("Rings")
@export var shot: ProjectileDef
@export_range(1, 100, 1) var ring: int = 26
## Shots left out of each ring, near you.
@export_range(0, 40, 1) var gap: int = 4
@export_range(1, 10, 1) var rings: int = 3
@export_range(0.05, 5, 0.05, "suffix:s") var ring_every: float = 0.6
@export_range(0, 2000, 10, "suffix:px/s") var ring_speed: float = 250.0
@export_group("Fling")
@export_range(0, 3000, 10, "suffix:px") var fling_reach: float = 640.0
@export_range(0, 10, 0.05, "suffix:s") var fling_time: float = 3.0
const REACH: float = 3200.0


func attacks() -> Array[StringName]:
	return [&"rings", &"stare", &"fling"]


func draw_reach() -> float:
	return REACH


func left(e: Enemy) -> Array:
	return (e.state.get("wards", []) as Array).filter(func(o: Variant) -> bool: return is_instance_valid(o) and (o as Enemy).alive())


func shielded(e: Enemy) -> bool:
	return not e.state.has("wards") or not left(e).is_empty()


func guard(e: Enemy, dmg: float, n: Vector2, _source: HitSource, _status: bool) -> float:
	if not shielded(e):
		return dmg
	FoeKit.bounce_off(e, n)
	return 0.0


func start(e: Enemy, _combat: Combat) -> void:
	e.state.angle = 0.0
	e.state.reach = 0.0
	_grow(e)
	var over: Node2D = e.get_node_or_null("Over")  # (an enemy with an eye isn't drawn by its brain)
	if over == null:
		over = Node2D.new()
		over.name = "Over"
		over.z_index = 1
		over.draw.connect(_draw_over.bind(over, e))
		e.add_child(over)


func _grow(e: Enemy) -> void:
	var out: Array = []
	for i: int in wards:
		out.append(EnemyPart.make(e, ward_radius, e.max_hp * ward_health, Callable(), _ward_broken))
	e.state.wards = out
	e.state.reach = 0.0


func _ward_broken(o: EnemyPart) -> void:
	Combat.current.fx.sparks(o.position, ward_color, 12, 1.4)
	Combat.current.fx.ring(o.position, ward_radius * 2.0, ward_color)


func begin(e: Enemy, _combat: Combat, attack: StringName) -> void:
	if not shielded(e):
		attack = &"rings"
	match attack:
		&"rings":
			e.state.n = rings + (1 if angry(e) else 0)
			go(e, &"rings", 0.5)
		&"stare":
			go(e, &"tell", stare_tell)
		&"fling":
			go(e, &"fling", fling_time)


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	var away: Vector2 = e.position - combat.player.position
	var side: float = signf(away.x) if away.x != 0.0 else 1.0
	glide(e, combat.player.position + Vector2(side * 620.0, -90.0 + sin(e.clock * 0.9) * 140.0), delta)


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var t: float = e.state.t
	match mode:
		&"rings":
			glide(e, e.position, delta)
			e.tell = clampf(1.0 - t / 0.5, 0.001, 1.0)
			if t <= 0.0:
				_ring(e, combat)
				e.state.n -= 1
				e.state.t = ring_every
				if e.state.n <= 0:
					rest(e)
		&"tell":  # it finds you, then holds still
			glide(e, e.position, delta)
			e.tell = clampf(1.0 - t / stare_tell, 0.001, 1.0)
			if e.tell < 0.8 or not e.state.has("aim"):
				e.state.aim = (combat.player.position - e.position).angle()
			e.state.far = _far(e)
			if t <= 0.0:
				e.tell = 0.0
				go(e, &"stare", stare_time)
				Sfx.play(&"release_full", e.position)
		&"stare":
			glide(e, e.position, delta)
			var want: float = (combat.player.position - e.position).angle()
			e.state.aim = rotate_toward(e.state.aim, want, stare_turn * (1.4 if angry(e) else 1.0) * delta)
			e.state.far = _far(e)
			var dir: Vector2 = Vector2.from_angle(e.state.aim)
			FoeKit.hurt_line(combat, e.position + dir * e.def.radius * 0.6, e.position + dir * float(e.state.far), stare_width * 0.5)
			combat.add_shake(12.0 * delta)
			if t <= 0.0:
				rest(e)
		&"fling":  # (its wards do it: see _circle)
			glide(e, e.position, delta)
			if t <= 0.0 or not shielded(e):
				rest(e)


func _far(e: Enemy) -> float:
	return maxf(e.def.radius, FoeKit.beam_length(FoeKit.solids_of(e), e.position, Vector2.from_angle(e.state.aim), REACH))


## A ring, but for a gap a little to one side of you.
func _ring(e: Enemy, combat: Combat) -> void:
	var at: float = (combat.player.position - e.position).angle() + (0.45 if int(e.state.n) % 2 == 0 else -0.45)
	for i: int in ring - gap:
		var a: float = at + TAU * (i + gap * 0.5 + 0.5) / ring
		e.shoot(shot, Vector2.from_angle(a) * ring_speed, Vector2.from_angle(a) * e.def.radius)


func always(e: Enemy, combat: Combat, delta: float) -> void:
	e.state.block = maxf(0.0, float(e.state.get("block", 0.0)) - delta)
	if e.state.mode != &"stare" and e.state.mode != &"tell":
		e.state.erase("aim")
	if shielded(e):
		_circle(e, combat, delta)
		e.state.open = open_time
	else:
		if e.state.open == open_time:  # the last one just went
			combat.fx.ring(e.position, e.def.radius * 2.2, FoeKit.SHIELD)
			combat.fx.sparks(e.position, FoeKit.SHIELD, 20, 1.6)
			combat.add_shake(8.0)
			Sfx.play(&"ice_shatter", e.position)
			rest(e)
		e.state.open -= delta
		if e.state.open <= 0.0:
			_grow(e)
			combat.fx.ring(e.position, e.def.radius * 1.6, FoeKit.SHIELD)
			Sfx.play(&"enrage", e.position)
	Redraw.once(e.get_node("Over"))


## Moves the wards on round it: each keeps its own place in the circle, so gaps stay gaps.
func _circle(e: Enemy, combat: Combat, delta: float) -> void:
	var fling: float = 0.0
	if e.state.mode == &"fling":
		fling = sin(PI * clampf(1.0 - e.state.t / fling_time, 0.0, 1.0))
	e.state.angle += spin * (1.0 + 1.1 * fling) * delta
	e.state.reach = move_toward(e.state.reach, orbit, orbit * 1.4 * delta)  # (growing out of it)
	var reach: float = lerpf(float(e.state.reach), fling_reach, fling)
	var all: Array = e.state.wards
	for i: int in all.size():
		if not is_instance_valid(all[i]) or not (all[i] as Enemy).alive():
			continue
		var o: Enemy = all[i]
		o.position = e.position + Vector2.from_angle(float(e.state.angle) + TAU * i / all.size()) * reach
		if o.touches(combat.player.position, combat.player.radius()) and not e.confused():
			combat.hurt_player((combat.player.position - o.position).normalized(), e.def.touch_damage)


func died(e: Enemy, combat: Combat) -> void:
	for o: Enemy in left(e):
		combat.fx.sparks(o.position, ward_color, 8, 1.2)


func _draw_over(over: Node2D, e: Enemy) -> void:
	if not e.alive() or not e.state.has("wards"):
		return
	var r: float = e.def.radius
	if e.state.has("aim") and e.state.has("far"):
		var dir: Vector2 = Vector2.from_angle(e.state.aim)
		var end: Vector2 = dir * float(e.state.far)
		if e.state.mode == &"tell":
			over.draw_line(dir * r, end, Color(e.def.color, 0.2 + 0.5 * e.tell), lerpf(stare_width, 3.0, e.tell))
			over.draw_line(dir * r, end, Color(1, 1, 1, 0.5 * e.tell), 2.0)
		else:
			var k: float = clampf(minf((stare_time - e.state.t) / 0.12, e.state.t / 0.15), 0.0, 1.0)
			var w: float = stare_width * k * (1.0 + 0.08 * sin(e.clock * 50.0))
			over.draw_line(dir * r * 0.5, end, FoeKit.INK, w + 10.0)
			over.draw_line(dir * r * 0.5, end, e.def.color, w)
			over.draw_line(dir * r * 0.5, end, Color.WHITE, w * 0.4)
			for p: Vector2 in [dir * r * 0.5, end]:
				over.draw_circle(p, w * 0.8 + 5.0 * k, FoeKit.INK)
				over.draw_circle(p, w * 0.8, e.def.color)
				over.draw_circle(p, w * 0.4, Color.WHITE)
	if not shielded(e):
		return
	var hit: float = clampf(float(e.state.get("block", 0.0)) / 0.12, 0.0, 1.0)
	var line: Color = FoeKit.SHIELD.lerp(Color.WHITE, hit)
	for o: Enemy in left(e):  # what holds the shield up
		var to: Vector2 = o.position - e.position
		if to.length() > r * 1.2:
			over.draw_line(to.normalized() * r * 1.2, to, FoeKit.INK, 7.0)
			over.draw_line(to.normalized() * r * 1.2, to, line, 3.0)
	var pts: PackedVector2Array = []
	for i: int in 13:
		pts.append(Vector2.from_angle(e.clock * 0.4 + TAU * i / 12.0) * r * 1.2)
	over.draw_colored_polygon(pts.slice(0, 12), Color(FoeKit.SHIELD, 0.12 + 0.3 * hit))
	over.draw_polyline(pts, FoeKit.INK, 9.0)
	over.draw_polyline(pts, line, 4.0)
	for o: Enemy in left(e):
		_draw_ward(over, e, o)
	over.draw_set_transform(Vector2.ZERO)


## A ward: a plated little eye.
func _draw_ward(over: Node2D, e: Enemy, o: Enemy) -> void:
	var r: float = ward_radius
	var at: Vector2 = o.position - e.position
	var col: Color = Color.WHITE if o.flash > 0.0 else ward_color
	var plate: PackedVector2Array = [Vector2(r * 0.7, -r * 0.5), Vector2(r * 1.3, 0), Vector2(r * 0.7, r * 0.5), Vector2(r * 0.7, -r * 0.5)]
	for i: int in 4:  # four plates turning round it
		over.draw_set_transform(at, e.clock * 1.4 + TAU * i / 4.0)
		over.draw_colored_polygon(plate.slice(0, 3), col.darkened(0.3))
		over.draw_polyline(plate, FoeKit.INK, 4.0)
	over.draw_set_transform(at)
	over.draw_circle(Vector2.ZERO, r * 0.9, FoeKit.INK)
	over.draw_circle(Vector2.ZERO, r * 0.78, col)
	over.draw_circle(Vector2.ZERO, r * 0.52, FoeKit.INK)
	over.draw_circle(Vector2.ZERO, r * 0.42, FoeKit.CREAM)
	var look: Vector2 = Combat.current.player.position - o.position if Combat.current != null else Vector2.RIGHT
	over.draw_circle(look.normalized() * r * 0.16, r * 0.22, FoeKit.INK)
	if o.hp < o.max_hp:
		over.draw_rect(Rect2(-r - 2.0, -r - 18.0, r * 2.0 + 4.0, 9.0), FoeKit.INK)
		over.draw_rect(Rect2(-r, -r - 16.0, r * 2.0 * maxf(0.0, o.hp) / o.max_hp, 5.0), ward_color)
