@tool
class_name PitcherBrain
extends CycleBrain
## The Overgrowth. A pitcher plant full of acid. It tips back and lobs three gobs in an arc at where you'll be; each leaves a stinking
## puddle of air where it lands.

@export_range(1, 12, 1) var gobs: int = 3
@export_range(0.1, 5, 0.05, "suffix:s") var flight: float = 1.0


func begin(e: Enemy, combat: Combat, _to: Vector2) -> float:
	var mouth: Vector2 = FoeArt.up_of(e) * e.def.radius * 1.6
	for i: int in gobs:
		var at: Vector2 = combat.player.position + combat.player.velocity * 0.45 + Vector2((i - (gobs - 1) * 0.5) * 120.0, 0)
		var d: Vector2 = at - (e.position + mouth)
		e.shoot(shot, Vector2(d.x / flight, d.y / flight - 0.5 * shot.gravity * flight), mouth)
		var spot: Vector2 = at
		combat.after(flight, func() -> void:
			if is_instance_valid(e) and e.is_inside_tree():
				FoeHazard.leave(e, FoeHazard.Kind.CLOUD, spot, 58.0, 2.6, shot.color, { "arm": 0.35 }))
	e.state.spat = 1.0
	return 0.0


func always(e: Enemy, _combat: Combat, _to: Vector2, delta: float) -> void:
	e.state.spat = move_toward(float(e.state.get("spat", 0.0)), 0.0, delta * 2.5)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var up: Vector2 = FoeArt.up_of(e)
	var squash: float = 1.0 - 0.18 * e.tell + 0.25 * float(e.state.get("spat", 0.0))
	e.draw_set_transform(Vector2.ZERO, up.angle() + PI / 2.0 + 0.1 * sin(t * 1.6) , Vector2(2.0 - squash, squash))
	for i: int in 4:
		FoeArt.leaf(e, Vector2(0, r), -PI / 2.0 + (i - 1.5) * 0.95, r * 1.9, r * 0.8, FoeArt.LEAF.darkened(0.15 * (i % 2)))
	FoeKit.poly(e, [Vector2(-0.45, 1.0) * r, Vector2(-0.95, 0.2) * r, Vector2(-0.75, -0.8) * r, Vector2(-0.9, -1.5) * r, Vector2(0.9, -1.5) * r, Vector2(0.75, -0.8) * r, Vector2(0.95, 0.2) * r, Vector2(0.45, 1.0) * r], FoeKit.blink(col, e.tell), 4.0)
	for i: int in 3:
		e.draw_line(Vector2((i - 1) * 0.35, 0.7) * r, Vector2((i - 1) * 0.5, -1.2) * r, FoeArt.FLESH, 4.0)
	e.draw_set_transform(up * r * 1.5, up.angle() + PI / 2.0, Vector2(1.0, 0.35))
	FoeKit.disc(e, Vector2.ZERO, r * 0.95, FoeArt.FLESH, 6.0)
	FoeKit.disc(e, Vector2.ZERO, r * 0.7, Color("#c8f04a"), 5.0)
	e.draw_set_transform(Vector2.ZERO)
	FoeArt.leaf(e, up * r * 1.5 - up.orthogonal() * r * 0.8, up.angle() - 0.2 + 0.9 * e.tell, r * 1.7, r * 1.3, col.darkened(0.2))  # its lid
	return true
