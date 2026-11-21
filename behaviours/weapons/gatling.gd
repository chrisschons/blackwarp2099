@tool
class_name GatlingBehaviour
extends WeaponBehaviour
## Spins up while held: starts slow, ends in a hail of shots. Slows you while it spins up; full
## fire pushes you back. Fires its weapon's on_fire. (Port of behaviours/guns.js gatling.)

## Seconds to spin up / down.
@export_range(0, 5, 0.05, "suffix:s") var spin_up: float = 0.9
@export_range(0, 5, 0.05, "suffix:s") var spin_down: float = 0.5
## At full spin the gap between shots is this much shorter than the weapon's cooldown.
@export_range(0, 1, 0.005, "suffix:s") var faster: float = 0.155
## Extra aim error at full spin (on top of the projectile's jitter).
@export_range(0, 1, 0.005, "suffix:rad") var wild: float = 0.07
## Recoil at full spin.
@export_range(0, 500, 5, "suffix:px/s") var push: float = 90.0


func tick(slot: PrimarySlot, w: WeaponDef, st: Dictionary, held: bool, delta: float) -> void:
	var spin: float = st.get("spin", 0.0)
	spin = minf(1.0, spin + delta / maxf(0.01, spin_up)) if held else maxf(0.0, spin - delta / maxf(0.01, spin_down))
	if Run.surging and held:
		spin = 1.0  # Surge: full spin at once
	st.spin = spin
	st.turn = st.get("turn", 0.0) + spin * delta * 40.0
	st.cool = maxf(0.0, st.get("cool", 0.0) - delta)
	st.winding = held and spin < 1.0
	if held and st.cool == 0.0:
		st.cool = Combat.cooldown_of(w, w.cooldown - faster * spin)
		slot.fire(w, wild * spin, 0.75 + 0.5 * spin)
	if held:
		slot.player.position.x -= slot.player.face * push * spin * spin * delta


func speed(st: Dictionary) -> float:
	return Tune.charge_slow if st.get("winding", false) else 1.0


func draw(canvas: Node2D, slot: PrimarySlot, w: WeaponDef, st: Dictionary) -> void:
	if st.get("spin", 0.0) <= 0.0:
		return
	var face: float = slot.player.face
	for i: int in 3:  # spinning barrels
		var y: float = sin(st.turn + i * TAU / 3.0) * 4.0
		canvas.draw_rect(Rect2(Vector2(face * 10.0 if face > 0.0 else -20.0, y - 1.0), Vector2(10, 2)), w.main_color())
