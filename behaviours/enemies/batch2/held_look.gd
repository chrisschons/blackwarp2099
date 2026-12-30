class_name HeldLook
extends Node2D
## What you look like while one of the second batch has hold of you (PlayerGrip does the holding and counts the
## presses): a block of ice, vines, a bubble, or a claw. It cracks as you mash, and goes when you're loose.

enum Kind { ICE, VINES, BUBBLE, CLAW }

const ICE: Color = Color("#bfeaff")
const VINE: Color = Color("#4f9a3c")

var kind: Kind = Kind.ICE
var color: Color = ICE
var _by: Enemy
var _t: float = 0.0


## Grabs the player if they can be grabbed, and shows it. False: they've only just got loose, or are held.
static func grab(by: Enemy, kind_: Kind, presses: int, most: float, color_: Color = ICE) -> bool:
	var p: Player = Combat.current.player
	if p.dead or p.fixed or not p.grip.grab(by, presses, most):
		return false
	var h: HeldLook = HeldLook.new()
	h.kind = kind_
	h.color = color_
	h._by = by
	h.z_index = 1
	p.add_child(h)
	Combat.current.add_shake(5.0)
	Sfx.play(&"ice_shatter" if kind_ == Kind.ICE else &"enemy_tell", p.position)
	return true


func _physics_process(delta: float) -> void:
	_t += delta
	var p: Player = get_parent() as Player
	if p == null or not is_instance_valid(_by) or not p.grip.held_by(_by):
		if p != null and Combat.current != null:
			Combat.current.fx.sparks(p.global_position, color, 14, 1.3)
			Sfx.play(&"ice_shatter", p.global_position)
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var p: Player = get_parent() as Player
	if p == null:
		return
	var hit: float = p.grip._pulse
	var gone: float = float(p.grip._done) / maxi(1, p.grip._needs)
	var at: Vector2 = Vector2(sin(_t * 90.0), cos(_t * 70.0)) * 3.0 * hit
	match kind:
		Kind.ICE:
			var block: PackedVector2Array = [Vector2(-38, -30), Vector2(-20, -44), Vector2(24, -42), Vector2(42, -22), Vector2(39, 28), Vector2(18, 43), Vector2(-26, 40), Vector2(-43, 20)]
			for i: int in block.size():
				block[i] += at
			draw_colored_polygon(block, Color(color, 0.55 + 0.2 * hit))
			var edge: PackedVector2Array = block.duplicate()
			edge.append(block[0])
			draw_polyline(edge, FoeKit.INK, 7.0)
			draw_polyline(edge, Color.WHITE, 3.0)
			draw_line(at + Vector2(-26, -18), at + Vector2(-8, -30), Color.WHITE, 4.0)
			draw_line(at + Vector2(-26, -6), at + Vector2(-16, -13), Color.WHITE, 3.0)
			for i: int in ceili(gone * 6.0):  # cracks, more as you mash
				var a: float = i * 2.4 + 0.5
				var c: Vector2 = at + Vector2.from_angle(a) * 8.0
				draw_polyline([c, c + Vector2.from_angle(a + 0.5) * 14.0, c + Vector2.from_angle(a - 0.15) * 30.0], FoeKit.INK, 3.0)
		Kind.VINES:
			for i: int in 5 - floori(gone * 4.0):
				var y: float = (i - 2) * 13.0
				var band: PackedVector2Array = []
				for j: int in 7:
					var u: float = j / 6.0 * 2.0 - 1.0
					band.append(at + Vector2(u * 34.0, y + 9.0 * (1.0 - u * u) * (1.0 if i % 2 == 0 else -1.0) + u * 7.0))
				draw_polyline(band, FoeKit.INK, 12.0)
				draw_polyline(band, color, 7.0)
				draw_circle(band[2], 3.0, FoeKit.CREAM)
		Kind.BUBBLE:
			var pts: PackedVector2Array = []
			for i: int in 25:
				var a: float = TAU * i / 24.0
				pts.append(at + Vector2.from_angle(a) * (46.0 + sin(a * 3.0 + _t * 9.0) * (2.0 + 5.0 * gone)))
			draw_colored_polygon(pts.slice(0, 24), Color(color, 0.22 + 0.3 * hit))
			draw_polyline(pts, FoeKit.INK, 6.0)
			draw_polyline(pts, color, 3.0)
			draw_arc(at, 34.0, -2.4, -1.5, 8, Color.WHITE, 5.0)
		Kind.CLAW:
			for s: float in [-1.0, 1.0]:
				var arm: PackedVector2Array = [at + Vector2(s * 10, -58), at + Vector2(s * 44, -20), at + Vector2(s * (34 + 10 * gone), 22), at + Vector2(s * 8, 36)]
				draw_polyline(arm, FoeKit.INK, 15.0)
				draw_polyline(arm, color, 9.0)
