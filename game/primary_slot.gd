class_name PrimarySlot
extends Node
## The primary slot: fires up to Tune.primaries_max weapons together while `primary` is held, each
## on its own cooldown. (Port of the gun() helper in weapons/kit.js.) Its weapons are the run's
## (`Run.primaries`); `weapons` here only seeds the first run. With `from_run` off (the
## playground) it fires `weapons` directly.

@export var weapons: Array[WeaponDef] = []
@export var from_run: bool = true
## Fires as if `primary` were held (the playground).
@export var auto_fire: bool = false

var _cool: PackedFloat32Array = []
var _sources: Dictionary = {}  ## WeaponDef → HitSource

@onready var player: Player = get_parent()


func _ready() -> void:
	if from_run:
		Run.ensure(&"primary", weapons)


## The weapons it fires now.
func list() -> Array[WeaponDef]:
	return Run.primaries if from_run else weapons


func _physics_process(delta: float) -> void:
	if Combat.frozen():
		return
	var ws: Array[WeaponDef] = list()
	_cool.resize(ws.size())
	var held: bool = auto_fire or Input.is_action_pressed("primary")
	for i: int in mini(ws.size(), Tune.primaries_max):
		var w: WeaponDef = ws[i]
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
	if not _sources.has(w):
		_sources[w] = HitSource.of_weapon(w)
	var source: HitSource = _sources[w]
	for p: ProjectileDef in w.on_fire:
		var a: float = (randf() - 0.5) * 2.0 * p.jitter
		var v: Vector2 = Vector2(cos(a) * face, sin(a)) * p.speed * Tune.bullet_speed
		v += player.velocity * w.inherit
		combat.bullets.add(p, at, v, null, source)
	combat.fx.sparks(player.position + Vector2(16.0 * face, 0.0), w.main_color(), 2, 0.3)
