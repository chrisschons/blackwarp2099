@tool
class_name HailstoneBrain
extends CycleBrain
## The Cold. A boulder of ice with a grumpy face. It rises until it's over you, hangs, and drops; where it lands it throws up shards. It's stuck
## there a moment.

@export_range(1, 20, 1) var shards: int = 7
@export_range(0, 5, 0.05, "suffix:s") var stuck: float = 1.1


func cruise(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	e.vel += (to + Vector2(0, -keep)).limit_length(300.0) * 7.0 * delta
	Motions.separate(e, combat.enemies, e.def.radius * 4.0, 900.0, delta)
	Motions.cap(e, speed, 1.0)


func can(_e: Enemy, _combat: Combat, to: Vector2) -> bool:
	return absf(to.x) < 60.0 and to.y > 80.0


func begin(e: Enemy, _combat: Combat, _to: Vector2) -> float:
	e.state.down = false
	return 2.0 + stuck


func act(e: Enemy, combat: Combat, _to: Vector2, delta: float) -> void:
	if e.state.down:
		e.vel = Vector2.ZERO
		return
	e.vel = Vector2(0, minf(e.vel.y + 5200.0 * delta, 1250.0))
	var solids: Solids = FoeKit.solids_of(e)
	var room: Area = Area.current(e)
	var under: Vector2 = e.position + Vector2(0, e.def.radius + 10.0)
	if since(e) > 1.9 or (solids != null and solids.has_point_fast(under)) or (room != null and under.y > room.size.y):
		e.state.down = true
		e.state.act = stuck
		FoeKit.fan(e, shot, shards, 2.5, shot_speed, Vector2.UP)
		combat.add_shake(6.0)
		combat.fx.sparks(under, FoeArt.ICE, 12, 1.3)
		Sfx.play(&"ice_shatter", e.position)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var falling: bool = busy(e) and not e.state.get("down", false)
	if e.tell > 0.0:
		e.draw_line(Vector2(0, r), Vector2(0, r + 900.0), Color(FoeArt.ICE, 0.1 + 0.2 * e.tell), r * 1.6)
	if falling:
		for x: float in [-0.7, 0.0, 0.7]:
			e.draw_line(Vector2(x * r, -r * 1.2), Vector2(x * r, -r * 3.2), Color(1, 1, 1, 0.7), 5.0)
	var shake: Vector2 = Vector2(sin(t * 60.0) * 3.0 * e.tell, 0)
	for i: int in 5:
		FoeArt.shard(e, shake + Vector2((i - 2) * 0.35, 0.6) * r, PI / 2.0 - (i - 2) * 0.16, r * (1.0 - 0.13 * absi(i - 2)), r * 0.42)
	FoeKit.poly(e, FoeArt.put([Vector2(-1, -0.2), Vector2(-0.6, -0.9), Vector2(0.15, -1.05), Vector2(0.85, -0.65), Vector2(1.05, 0.1), Vector2(0.7, 0.75), Vector2(-0.65, 0.78)], shake, 0.0, r), FoeKit.blink(col, e.tell), 4.0)
	e.draw_polyline(FoeArt.put([Vector2(-0.6, -0.9), Vector2(-0.3, -0.45), Vector2(0.15, -1.05)], shake, 0.0, r), Color.WHITE, 3.0)
	for s: float in [-1.0, 1.0]:
		FoeKit.eye(e, shake + Vector2(s * 0.38, 0.05) * r, r * 0.22, Vector2(0, 1))
		e.draw_line(shake + Vector2(s * 0.68, -0.32) * r, shake + Vector2(s * 0.12, -0.12) * r, FoeKit.INK, 6.0)
	return true
