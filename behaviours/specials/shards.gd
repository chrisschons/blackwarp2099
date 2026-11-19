@tool
class_name ShardsBehaviour
extends SpecialBehaviour
## Charge shards: a ring of shards bursts out round you, leaning the way you face, then each darts
## at the nearest enemy (its projectile's Dart settings). More charges: more, bigger, harder shards.
## (Port of the shards.json launch: leanRing pattern, perOrb sizes.)

## The ring starts this far out…
@export_range(0, 200, 1, "suffix:px") var radius: float = 24.0
## …bursting out at this much, leaning forward by this much…
@export_range(0, 1000, 5) var out: float = 260.0
@export_range(0, 1000, 5) var lean: float = 200.0
## …at this speed. The ring turns with time.
@export_range(0, 2000, 5, "suffix:px/s") var shot_speed: float = 380.0
@export_range(0, 20, 0.1, "suffix:rad/s") var spin: float = 3.0
## Per charge, each shard grows by these.
@export_range(0, 5, 0.05, "suffix:px") var radius_per_charge: float = 0.75
@export_range(0, 5, 0.05) var damage_per_charge: float = 0.35
@export_range(0, 100, 1) var knock_per_charge: float = 10.0


func release(slot: SpecialSlot, w: WeaponDef, _st: Dictionary, c: float, n: int, source: HitSource) -> void:
	var combat: Combat = Combat.current
	var p: Player = slot.player
	var raw: int = roundi(c * w.charges_max)
	for shot: ProjectileDef in w.on_fire:
		var over: Dictionary = { "radius": shot.radius + radius_per_charge * raw,
			"damage": shot.damage + damage_per_charge * raw, "knock": shot.knock + knock_per_charge * raw }
		for i: int in n:
			var a: float = float(i) / n * TAU + combat.t * spin
			var d: Vector2 = Vector2(cos(a) * out + p.face * lean, sin(a) * out).normalized()
			combat.bullets.add(shot, p.position + Vector2.from_angle(a) * radius, d * shot_speed, null, source,
				false, 1.0, raw, over)
