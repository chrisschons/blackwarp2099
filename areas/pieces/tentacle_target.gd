class_name TentacleTarget
extends Enemy
## What shots hit on a TentacleArm (the arm makes it and moves its `parts` along the joints each
## frame): an Enemy, so every weapon, blast and status works on it. It doesn't think, move or draw.
## Killed, it tells the arm, which brings it back (revive) once it has regrown.

signal broke


static func def_for(t: TentacleDef) -> EnemyDef:
	var d: EnemyDef = EnemyDef.new()
	d.name = "Tentacle"
	d.color = t.fill if t.look != TentacleDef.Look.RINGS else Fx.INK
	d.hp = t.hp
	d.radius = maxf(t.radius_tip * 1.5, 10.0)
	d.touch_damage = 0.0
	return d


func is_foe() -> bool:
	return false


func _ready() -> void:
	respawns = false
	drops = false
	super._ready()


func _physics_process(delta: float) -> void:
	if Combat.frozen() or def == null or not alive():
		return
	flash = maxf(0.0, flash - delta)
	_tick_statuses(delta, Combat.current)


func die() -> void:
	statuses.clear()
	dead = INF
	broke.emit()


func revive() -> void:
	hp = def.hp
	dead = 0.0
	flash = 0.0
	vel = Vector2.ZERO


func _draw() -> void:
	pass
