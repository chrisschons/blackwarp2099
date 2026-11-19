class_name PrimarySlot
extends Node
## The primary slot: holds up to Tune.primaries_max weapons, which all fire together while
## `primary` is held. Each keeps its own cooldown. (Port of the gun() helper in weapons/kit.js.)

@export var weapons: Array[WeaponDef] = []
## Fires as if `primary` were held (the playground).
@export var auto_fire: bool = false

var _cool: PackedFloat32Array = []

@onready var player: Player = get_parent()


func _physics_process(delta: float) -> void:
	if Combat.frozen():
		return
	_cool.resize(weapons.size())
	var held: bool = auto_fire or Input.is_action_pressed("primary")
	for i: int in mini(weapons.size(), Tune.primaries_max):
		var w: WeaponDef = weapons[i]
		if w == null:
			continue
		_cool[i] = maxf(0.0, _cool[i] - delta)
		if held and _cool[i] == 0.0:
			_cool[i] = w.cooldown / Tune.fire_rate
			fire(w)


## One shot of every projectile in on_fire, the way the player faces.
func fire(w: WeaponDef) -> void:
	var combat: Combat = Combat.current
	var face: float = player.face
	var at: Vector2 = player.position + Vector2(w.from.x * face, w.from.y)
	for p: ProjectileDef in w.on_fire:
		var a: float = (randf() - 0.5) * 2.0 * p.jitter
		var v: Vector2 = Vector2(cos(a) * face, sin(a)) * p.speed * Tune.bullet_speed
		v += player.velocity * w.inherit
		combat.bullets.add(p, at, v)
	combat.fx.sparks(player.position + Vector2(16.0 * face, 0.0), w.main_color(), 2, 0.3)
