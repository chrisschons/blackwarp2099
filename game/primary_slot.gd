class_name PrimarySlot
extends Node
## The primary slot: fires up to Tune.primaries_max weapons together while `primary` is held, each
## on its own cooldown. (Port of weapons/kit.js gun() and actions/launch.js forward/scatter.) Its
## weapons are the run's (`Run.primaries`); `weapons` here only seeds the first run. With
## `from_run` off (the playground) it fires `weapons` directly. A weapon with a `behaviour` runs
## that instead of the plain cooldown loop; behaviours draw on the slot's canvas.

@export var weapons: Array[WeaponDef] = []
@export var from_run: bool = true
## Fires as if `primary` were held (the playground).
@export var auto_fire: bool = false

## Shots fired (the Workshop's bench reads it).
var shots: int = 0
var _states: Dictionary = {}  ## WeaponDef → its state (cooldown, a behaviour's own things)
var _sources: Dictionary = {}  ## WeaponDef → HitSource
var _canvas: Node2D

@onready var player: Player = get_parent()


func _ready() -> void:
	if from_run:
		Run.ensure(&"primary", weapons)
	_canvas = Node2D.new()
	_canvas.draw.connect(_draw_behaviours)
	player.add_child.call_deferred(_canvas)


## The weapons it fires now.
func list() -> Array[WeaponDef]:
	return Run.primaries if from_run else weapons


func source_of(w: WeaponDef) -> HitSource:
	if not _sources.has(w):
		_sources[w] = HitSource.of_weapon(w)
	return _sources[w]


func _physics_process(delta: float) -> void:
	if _canvas != null:
		Redraw.once(_canvas)
	if Combat.frozen() or player.dead:
		return
	var calm: bool = Area.peaceful(player)  # a peaceful room: weapons stowed
	var held: bool = (auto_fire or Input.is_action_pressed("primary")) and not calm
	var ws: Array[WeaponDef] = list()
	if Tune.music_weapons and Tune.music_primary:  # one loop however many primaries (legendaries keep their own sounds)
		Sfx.weapons.primary(get_instance_id(), held and uses_loop(ws, Tune.primaries_max), Combat.fire_rate(),
			Run.surging)
	for i: int in mini(ws.size(), Tune.primaries_max):
		var w: WeaponDef = ws[i]
		if w == null:
			continue
		if not _states.has(w):
			_states[w] = {}
		var st: Dictionary = _states[w]
		if w.behaviour != null:
			w.behaviour.tick(self, w, st, held, delta)
			continue
		plain_tick(w, st, held, delta)


## Does this loadout play the primary loop? Any weapon in it that isn't a legendary.
static func uses_loop(ws: Array[WeaponDef], n: int) -> bool:
	for i: int in mini(ws.size(), n):
		if ws[i] != null and not ws[i].legendary:
			return true
	return false


## The plain loop: fire on_fire every cooldown while held. True if it fired this step. (Behaviours
## that only add a look, like the Staff, call it too.)
func plain_tick(w: WeaponDef, st: Dictionary, held: bool, delta: float) -> bool:
	st.cool = maxf(0.0, st.get("cool", 0.0) - delta)
	if held and st.cool == 0.0:
		st.cool = Combat.cooldown_of(w)
		fire(w)
		return true
	return false


## One shot: every on_fire projectile `count` times, as a fan or a scatter over `arc`, the way the
## player faces. extra_jitter: more aim error on top of each projectile's (the Gatling's spin).
## pitch: the fire sound's (the Gatling rises with its spin).
func fire(w: WeaponDef, extra_jitter: float = 0.0, pitch: float = 1.0) -> void:
	var combat: Combat = Combat.current
	var source: HitSource = source_of(w)
	if w.limit > 0 and combat.bullets.count_from(source) >= w.limit + maxi(0, Run.copies(w) - 1):
		return
	shots += 1
	if not (Tune.music_weapons and Tune.music_primary) or w.legendary:  # with music weapons, the loop is the sound
		Sfx.play(Sfx.id_for("fire", w, &"fire"), player.position, pitch)
	var face: float = player.face
	var at: Vector2 = player.position + Vector2(w.from.x * face, w.from.y)
	var n: int = maxi(1, w.surge_count if Run.surging and w.surge_count > 0 else w.count)
	var arc: float = w.surge_arc if Run.surging and w.surge_arc > 0.0 else w.arc
	var speed_scale: float = Combat.bullet_speed() if w.uses_bullet_speed else 1.0
	for p: ProjectileDef in w.on_fire:
		for k: int in n:
			var a: float
			if w.pattern == WeaponDef.Pattern.SCATTER:
				a = (randf() - 0.5) * arc
			else:
				a = (float(k) / (n - 1) - 0.5) * arc if n > 1 else 0.0
			a += (randf() - 0.5) * 2.0 * (p.jitter + extra_jitter)
			var speed: float = (p.speed + randf() * p.speed_random) * speed_scale
			var v: Vector2 = Vector2(cos(a) * face, sin(a)) * speed + player.velocity * w.inherit
			var side: float = 1.0 - 2.0 * k / (n - 1) if n > 1 else 1.0  # the weave flips across the group
			combat.bullets.add(p, at, v, null, source, false, side)
	if w.kick > 0.0:
		player.position.x -= face * w.kick
	if w.fire_shake > 0.0:
		combat.add_shake(w.fire_shake)
	if w.muzzle_sparks > 0:
		combat.fx.sparks(player.position + Vector2(16.0 * face, 0.0), w.main_color(), w.muzzle_sparks, 0.3)


## The player's speed factor from what the primaries are doing (the Gatling spinning up, the
## Chainsaw out). 1 = full speed.
func speed() -> float:
	var s: float = 1.0
	for w: WeaponDef in _states:
		if w.behaviour != null and list().has(w):
			s = minf(s, w.behaviour.speed(_states[w]))
	return s


func _draw_behaviours() -> void:
	for w: WeaponDef in _states:
		if w.behaviour != null and list().has(w):
			w.behaviour.draw(_canvas, self, w, _states[w])
