@tool
class_name MissilesBehaviour
extends SpecialBehaviour
## Homing missiles: a volley fanning out upward, out to either side by turns and wider each time,
## then homing in (their projectile's Homing). More charges: more missiles.
## (Port of the missiles.json volley + launch.js zigzagUp; without the JS's "open direction" off
## nearby terrain: they always fan round straight up.)

@export_range(1, 50, 1) var count: int = 3
@export_range(0, 10, 1) var count_per_charge: int = 2
@export_range(0, 1, 0.005, "suffix:s") var every: float = 0.045
@export_range(0, 2000, 5, "suffix:px/s") var shot_speed: float = 320.0
## The first pair leaves this far off straight up; they widen by `widen` over `over` missiles.
@export_range(0, 3.1416, 0.01, "suffix:rad") var start: float = 0.4
@export_range(0, 3.1416, 0.01, "suffix:rad") var widen: float = 1.2
@export_range(1, 50, 1) var over: int = 8
@export_range(0, 10, 0.1) var shake: float = 1.0
@export_range(0, 5, 0.05) var shake_per_charge: float = 0.3


func release(slot: SpecialSlot, w: WeaponDef, st: Dictionary, c: float, _n: int, source: HitSource) -> void:
	var raw: int = roundi(c * w.charges_max)
	if not st.has("queue"):
		st.queue = []
	st.queue.append({ "n": count + count_per_charge * raw, "i": 0, "t": 0.0, "source": source })
	if Tune.blast_shake:
		Combat.current.add_shake(shake + shake_per_charge * raw)


func tick_special(slot: SpecialSlot, w: WeaponDef, st: Dictionary, delta: float) -> void:
	if not st.has("queue"):
		return
	var combat: Combat = Combat.current
	for v: Dictionary in st.queue:
		while v.i < v.n and v.t >= v.i * every:
			var i: int = v.i
			var a: float = -PI / 2.0 + (1.0 if i % 2 == 1 else -1.0) * (start + float(i) / over * widen)
			for shot: ProjectileDef in w.on_fire:
				combat.bullets.add(shot, slot.player.position, Vector2.from_angle(a) * shot_speed, null, v.source)
			v.i += 1
		v.t += delta
	st.queue = (st.queue as Array).filter(func(v: Dictionary) -> bool: return v.i < v.n)
