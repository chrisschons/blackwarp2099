@tool
class_name SplitterShardBrain
extends SquibBrain
## The last pieces of a Splitter: they tumble apart, then come after you like Squibs and shatter on you. Shot
## down, they only break.

## Tumbles this long before it notices you.
@export_range(0, 5, 0.05, "suffix:s") var loose: float = 0.5


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var t: float = e.state.get("loose", loose)
	e.state.a = float(e.state.get("a", 0.0)) + (4.0 + 14.0 * e.tell) * delta
	if t > 0.0:
		e.state.loose = t - delta
		Motions.brake(e, 2.0, delta)
		return
	super(e, combat, delta)


func died(e: Enemy, combat: Combat) -> void:
	Sfx.play(&"ice_shatter", e.position)
	if not e.state.get("gone_off", false):
		combat.fx.sparks(e.position, e.def.color, 6, 0.9)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius * (1.0 + 0.3 * e.tell * absf(sin(t * 30.0)))
	if e.state.get("mode", &"") == &"aim":
		FoeKit.aim_line(e, e.aim * r, e.aim * dart_speed * dart_time, e.tell, e.def.color)
	e.draw_set_transform(Vector2.ZERO, e.aim.angle() if e.state.get("mode", &"seek") == &"dart" else float(e.state.get("a", 0.0)))
	var tips: PackedVector2Array = [Vector2(r * 1.5, 0), Vector2(r * 0.2, r * 0.85), Vector2(-r * 1.0, r * 0.45), Vector2(-r * 0.8, -r * 0.6), Vector2(r * 0.3, -r * 0.8)]
	FoeKit.poly(e, tips, FoeKit.blink(col, e.tell), 3.0)
	e.draw_colored_polygon([Vector2.ZERO, tips[0] * 0.9, tips[1] * 0.9], Color(0, 0, 0, 0.25))
	e.draw_circle(Vector2.ZERO, r * (0.25 + 0.3 * e.tell), Color.WHITE)
	e.draw_set_transform(Vector2.ZERO)
	return true
