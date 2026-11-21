@tool
class_name DrillLauncherBehaviour
extends SpecialBehaviour
## Drill launcher: one drill per charge, launched straight ahead one after another, each from
## wherever you are at that moment (moving while they launch spreads them out). The longer the
## charge, the bigger they are, the harder and longer they grind. Each grinds through an enemy for a
## moment, then carries on out the other side; they bore slowly through terrain (their projectile's
## Drill settings). (Port of the JS drill.json, the old primary.)

## The drills come out this far apart.
@export_range(0, 1, 0.005, "suffix:s") var every: float = 0.1
## Their size, from no charge to full.
@export_range(0, 50, 0.5, "suffix:px") var radius_min: float = 5.0
@export_range(0, 50, 0.5, "suffix:px") var radius_max: float = 11.0
## Their grind (every 0.1 s while boring), from no charge to full.
@export_range(0, 20, 0.1) var grind_min: float = 1.0
@export_range(0, 20, 0.1) var grind_max: float = 2.5
## Each grinds through an enemy for its projectile's `bore_time` plus this much at full charge.
@export_range(0, 5, 0.01, "suffix:s") var bore_time_full: float = 0.2


func release(_slot: SpecialSlot, _w: WeaponDef, st: Dictionary, c: float, n: int, source: HitSource) -> void:
	if not st.has("volleys"):
		st.volleys = []
	(st.volleys as Array).append({ "n": n, "i": 0, "t": 0.0, "c": c, "source": source })


func tick_special(slot: SpecialSlot, w: WeaponDef, st: Dictionary, delta: float) -> void:
	if not st.has("volleys") or (st.volleys as Array).is_empty():
		return
	for v: Dictionary in st.volleys:
		while v.i < v.n and v.t >= v.i * every:
			_launch(slot, w, v.c, v.source)
			v.i += 1
		v.t += delta
	st.volleys = (st.volleys as Array).filter(func(v: Dictionary) -> bool: return v.i < v.n)


func _launch(slot: SpecialSlot, w: WeaponDef, c: float, source: HitSource) -> void:
	var p: Player = slot.player
	var face: float = p.face
	var at: Vector2 = p.position + Vector2(w.from.x * face, w.from.y)
	for shot: ProjectileDef in w.on_fire:
		var over: Dictionary = { "radius": lerpf(radius_min, radius_max, c),
			"bore_grind": lerpf(grind_min, grind_max, c), "bore_time": shot.bore_time + bore_time_full * c }
		var vel: Vector2 = Vector2(face * shot.speed, 0.0) + p.velocity * w.inherit
		Combat.current.bullets.add(shot, at, vel, null, source, false, 1.0, 0, over)
