@tool
class_name StackBrain
extends BossBrain
## The Loud. Three cabinets high, with an amp on top that has a face. Each cabinet plays its own part: the bottom thumps (wide and slow), the middle sings
## (narrow, at you), the top hisses (all round, with quiet parts). Blow a cabinet and that part stops and the rest drop down. The amp only hurts
## properly once they're all gone; then it panics.

@export_range(0, 2000, 10, "suffix:px") var keep: float = 480.0
@export_range(10, 200, 1, "suffix:px") var cab: float = 58.0
@export_range(0.001, 1, 0.005) var cab_health: float = 0.24
const COLORS: Array[Color] = [Color("#7a5cff"), Color("#ff3f6e"), Color("#ffd447")]


func attacks() -> Array[StringName]:
	return [&"bar"]


func draw_reach() -> float:
	return cab * 7.0


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, status: bool) -> float:
	return dmg if status or cabs_left(e).is_empty() else dmg * 0.2


static func cabs_left(e: Enemy) -> Array:
	return (e.state.get("cabs", []) as Array).filter(func(c: Dictionary) -> bool: return piece_whole(c.piece))


func start(e: Enemy, _combat: Combat) -> void:
	var list: Array = []
	for i: int in 3:
		list.append({ "kind": i, "y": cab * (5.6 - i * 2.0) , "beat": 0.0, "piece": EnemyPart.make(e, cab * 1.05, e.max_hp * cab_health, feel, _blown) })
	e.state.cabs = list


func _blown(part: EnemyPart) -> void:
	burst_piece(part)
	FoeBlast.burst(part.whole, part.position, 120.0, part.whole.def.color, false, 0.0)


func begin(e: Enemy, _combat: Combat, _attack: StringName) -> void:
	e.state.beat = 0
	e.state.next = 0.4
	go(e, &"bar", 4.6)


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	var p: Vector2 = combat.player.position
	var s: float = signf(e.position.x - p.x)
	glide(e, Vector2(p.x + (s if s != 0.0 else 1.0) * keep, p.y - cab * 1.2 * cabs_left(e).size()), delta)


func act(e: Enemy, combat: Combat, delta: float, _mode: StringName) -> void:
	idle(e, combat, delta * 0.4)
	e.state.next -= delta
	e.tell = clampf(1.0 - float(e.state.next) / 0.4, 0.001, 0.99)
	var left: Array = cabs_left(e)
	if e.state.next <= 0.0:
		e.state.next = 0.42 if not left.is_empty() else 0.3
		var beat: int = e.state.beat
		e.state.beat = beat + 1
		if left.is_empty():
			SonicWave.sing(e, e.position, (combat.player.position - e.position).angle() + sin(beat * 1.9) * 0.7, 0.35, 480.0, 700.0, e.def.color, { "wobble": 12.0, "r": e.def.radius })
			Sfx.play(&"enemy_shot", e.position)
		for c: Dictionary in left:
			var at: Vector2 = e.position + Vector2(0, c.y)
			var to: Vector2 = combat.player.position - at
			match int(c.kind):
				0:
					if beat % 4 == 0:
						c.beat = 1.0
						SonicWave.sing(e, at, 0.0 if to.x > 0.0 else PI, 0.75, 330.0, 900.0, COLORS[0], { "r": cab, "lines": 5, "thick": 11.0, "pitch": 6.0, "wobble": 9.0, "push": 600.0 })
						combat.add_shake(3.0)
						Sfx.play(&"beast_shockwave", at)
				1:
					if beat % 2 == 1:
						c.beat = 1.0
						SonicWave.sing(e, at, to.angle(), 0.16, 560.0, 1000.0, COLORS[1], { "r": cab, "thick": 6.0, "pitch": 40.0 })
						Sfx.play(&"enemy_shot", at)
				2:
					if beat % 4 == 2:
						c.beat = 1.0
						var h: float = to.angle() + 0.45 * (1.0 if beat % 8 == 2 else -1.0)
						SonicWave.sing(e, at, 0.0, PI, 300.0, 800.0, COLORS[2], { "r": cab, "lines": 2, "thick": 5.0, "holes": PackedFloat32Array([h, h + TAU / 3.0, h - TAU / 3.0]), "hole": 0.7 })
						Sfx.play(&"block", at)
	if e.state.t <= 0.0:
		rest(e)


func always(e: Enemy, _combat: Combat, delta: float) -> void:
	var y: float = e.def.radius * 0.75 + cab
	var left: Array = cabs_left(e)
	left.reverse()  # (the top one hangs right under the amp)
	for c: Dictionary in left:
		c.y = lerpf(c.y, y, 1.0 - exp(-delta * 9.0))
		c.beat = move_toward(c.beat, 0.0, delta * 3.5)
		(c.piece as EnemyPart).position = e.position + Vector2(0, c.y)
		piece_touch(e, Combat.current, c.piece)
		y += cab * 2.0


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var left: Array = cabs_left(e)
	for c: Dictionary in left:
		var at: Vector2 = Vector2(2.0 * sin(t * 9.0 + c.kind), c.y)
		var lit: bool = (c.piece as EnemyPart).flash > 0.0
		FoeArt.cabinet(e, at, Vector2(cab * 1.12, cab * 0.97), COLORS[c.kind], c.beat, 0.0, Color.WHITE if lit else FoeArt.AMP)
		if int(c.kind) == 2:
			for s: float in [-0.8, 0.8]:
				FoeArt.cone(e, at + Vector2(s * cab, -cab * 0.55), cab * 0.2, COLORS[2], c.beat)
	var foot: float = (left[0].y + cab if not left.is_empty() else r * 0.8)
	for s: float in [-1.0, 1.0]:  # it floats on two jets
		e.draw_colored_polygon([Vector2(s * cab * 0.6 - 14, foot), Vector2(s * cab * 0.6 + 14, foot), Vector2(s * cab * 0.6, foot + 44.0 + 14.0 * sin(t * 41.0 + s))], FoeArt.HOT)
	var shake: Vector2 = Vector2(sin(t * 60.0), cos(t * 47.0)) * (5.0 if left.is_empty() else 0.0)
	FoeArt.box(e, shake, Vector2(cab * 1.12, r * 0.72), FoeKit.blink(col, e.tell), 0.0, 5.0)
	e.draw_rect(Rect2(shake + Vector2(-cab, r * 0.22), Vector2(cab * 2.0, r * 0.32)), FoeKit.INK)
	for i: int in 6:
		var k: Vector2 = shake + Vector2(-cab * 0.8 + i * cab * 0.32, r * 0.38)
		FoeKit.disc(e, k, 6.5, FoeKit.CREAM, 2.0)
		e.draw_line(k, k + Vector2.from_angle(t * 3.0 + i * 1.4) * 6.0, FoeKit.INK, 2.5)
	var look: Vector2 = Combat.current.player.position - e.position
	for s: float in [-1.0, 1.0]:
		FoeKit.eye(e, shake + Vector2(s * cab * 0.45, -r * 0.2), r * 0.3, look)
		e.draw_line(shake + Vector2(s * cab * 0.8, -r * 0.62), shake + Vector2(s * cab * 0.15, -r * (0.42 if not left.is_empty() else 0.8)), FoeKit.INK, 6.0)
	return true
