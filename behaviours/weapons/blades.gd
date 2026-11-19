@tool
class_name BladesBehaviour
extends WeaponBehaviour
## Long blades thrown like a sword swing: mostly from under you swinging up, sometimes from above
## swinging down, flying forward and spinning. Each hits an enemy once and cuts enemy shots.
## Causes bleeding (`inflicts`). (Port of behaviours/melee.js blades.)

@export_range(0, 5, 0.05, "suffix:s") var life: float = 1.0
@export_range(0, 3000, 10, "suffix:px/s") var speed_x: float = 700.0
## Starts this far below (or above) you.
@export_range(0, 100, 1, "suffix:px") var under: float = 22.0
## Its centre starts this far behind you.
@export_range(0, 50, 1, "suffix:px") var back: float = 6.0
@export_range(0, 300, 1, "suffix:px") var length: float = 92.0
@export_range(0, 40, 0.1, "suffix:rad/s") var spin: float = 8.73
## Share of throws that come from above.
@export_range(0, 1, 0.05) var from_above: float = 0.35
@export_range(0, 50, 0.1) var damage: float = 2.5
@export_range(0, 1000, 10) var knock: float = 180.0
## Status ids it puts on what it hits.
@export var inflicts: Array[StringName] = []


func tick(slot: PrimarySlot, w: WeaponDef, st: Dictionary, held: bool, delta: float) -> void:
	var combat: Combat = Combat.current
	var p: Player = slot.player
	st.cool = maxf(0.0, st.get("cool", 0.0) - delta)
	if not st.has("list"):
		st.list = []
	st.list = (st.list as Array).filter(func(s: Dictionary) -> bool: return s.t < life)
	if held and st.cool == 0.0:
		st.cool = w.cooldown / Combat.fire_rate()
		var dir: float = -1.0 if randf() < from_above else 1.0
		var jit: float = (randf() - 0.5) * 12.0
		st.list.append({ "t": 0.0, "x": p.position.x + jit, "y": p.position.y + dir * under + jit,
			"dir": dir, "face": p.face, "a0": randf() * TAU, "hit": [] })
	for s: Dictionary in st.list:
		s.t += delta
		s.x += s.face * speed_x * delta
		var ends: PackedVector2Array = _ends(s)
		for e: Enemy in combat.enemies:
			if not e.alive() or (s.hit as Array).has(e):
				continue
			if _seg_dist(e.position, ends[0], ends[1]) > e.def.radius + 6.0:
				continue
			s.hit.append(e)
			for id: StringName in inflicts:
				combat.apply_status(e, id)
			combat.damage_enemy(e, damage * Combat.damage_scale(), Vector2(s.face * 0.6, -0.8 * s.dir), knock,
				1.5, 0.0, false, slot.source_of(w))
		combat.bullets.cut_enemy_shots(func(q: Vector2, r: float) -> bool:
			return _seg_dist(q, ends[0], ends[1]) < r + 4.0, color)


## The blade's two ends: a random starting angle, then a steady spin.
func _ends(s: Dictionary) -> PackedVector2Array:
	var k: float = minf(1.0, s.t / life)
	var ang: float = s.a0 - s.dir * spin * s.t
	var c: Vector2 = Vector2(s.x - s.face * back, s.y - s.dir * k * 10.0)
	var h: Vector2 = Vector2(cos(ang) * length / 2.0 * s.face, sin(ang) * length / 2.0)
	return [c - h, c + h]


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


func draw(canvas: Node2D, slot: PrimarySlot, _w: WeaponDef, st: Dictionary) -> void:
	var origin: Vector2 = slot.player.position
	for s: Dictionary in st.get("list", []):
		var k: float = s.t / life
		for g: int in range(3, -1, -1):  # a fading trail of where it swung from, then the blade
			var ghost: Dictionary = s.duplicate()
			ghost.t = maxf(0.0, s.t - g * 0.025)
			ghost.x = s.x - s.face * speed_x * g * 0.025
			var ends: PackedVector2Array = _ends(ghost)
			var a: Vector2 = ends[0] - origin
			var b: Vector2 = ends[1] - origin
			var n: Vector2 = (b - a).orthogonal().normalized()
			var c: Color = color
			c.a = 0.18 * (1.0 - g / 4.0) if g > 0 else 1.0 - maxf(0.0, k - 0.75) * 4.0
			canvas.draw_colored_polygon([a - n * 3.0, b, a + n * 5.0], c)
