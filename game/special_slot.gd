class_name SpecialSlot
extends Node2D
## The special slot owns ONE charge (0 to 1). Hold `special`: after a tap (Tune.charge_tap) it
## fills over Tune.charge_time. Let go: every special that's off cooldown fires, each with
## round(charge × charges_max) charges (at least 1), as a volley `volley_every` apart. At full
## charge each projectile carries the weapon's `full_charge`. (Port of abilities.js + bomb.js.)
## Draws the orb ring: the charge while charging (charge_limit() at full), otherwise one orb per ready special.

## The most charges any special takes, and so the most orbs in the ring.
const RING_ORBS: int = 7
## A full-charge release sets off relics this much more strongly (JS FULL_PROC).
const FULL_PROC: float = 1.5

## Seeds the first run (`Run.specials`); with `from_run` off (the playground) it fires these.
@export var weapons: Array[WeaponDef] = []
@export var from_run: bool = true
## 0 to 1: releases at this charge whenever a special is ready (the playground). Below 0: off.
@export_range(-1, 1, 0.05) var auto_charge: float = -1.0

## The shared charge, 0 to 1.
var charge: float = 0.0
## Releases (the Workshop's bench reads it).
var shots: int = 0
var _held_for: float = 0.0
var _was_held: bool = false
## How long `special` has been up, and whether the hold was the right mouse button's (a mouse
## hold gets Tune.mouse_release_grace).
var _mouse_up_for: float = 0.0
var _mouse_hold: bool = false
var _cool: Dictionary = {}  ## WeaponDef → seconds until it's ready
var _volleys: Array[Dictionary] = []  ## { w, n, i, t, split, source, charges }
var _states: Dictionary = {}  ## WeaponDef → a special behaviour's own state

@onready var player: Player = get_parent()


func _ready() -> void:
	if from_run:
		Run.ensure(&"special", weapons)


## The specials it fires now.
func list() -> Array[WeaponDef]:
	return Run.specials if from_run else weapons


# ---------------- the charge rules (static so tests can check them without a scene) ----------------

## The charge after one step: while held, past the tap window, with a special ready, it fills over
## `charge_time` (capped at 1). Otherwise it stays.
static func charge_step(c: float, held: bool, held_for: float, delta: float, any_ready: bool,
		tap: float, charge_time: float) -> float:
	if held and any_ready and held_for > tap:
		return minf(1.0, c + delta / maxf(0.05, charge_time))
	return c


## Whether a hold goes on: pressed, or a mouse hold (`mouse_hold`) up for under `grace` s (a bounce).
static func still_held(pressed: bool, mouse_hold: bool, up_for: float, grace: float) -> bool:
	return pressed or (mouse_hold and up_for < grace)


## Charges a release at charge `c` gives a special with `charges_max`: round(c × max), at least 1.
static func charges_for(c: float, charges_max: int) -> int:
	return maxi(1, roundi(c * charges_max))


## A release at this charge counts as full (the full-charge effects, ×1.5 proc, Events.full_charge).
static func is_full(c: float) -> bool:
	return c >= 1.0


## How many charges a full charge is: `base`, and one more for each of `steps` that the summons held
## (copies included: the summon level) have reached. At most 7.
static func limit_for(level: int, base: int, steps: Array[int]) -> int:
	return clampi(base + steps.filter(func(at: int) -> bool: return level >= at).size(), 1, RING_ORBS)


## The summon level the next charge comes at (0: there are no more).
static func next_step(level: int, steps: Array[int]) -> int:
	var next: int = 0
	for at: int in steps:
		if at > level and (next == 0 or at < next):
			next = at
	return next


## The strength a release at charge `c` has under that limit, as the share of 7 charges that the
## specials' own numbers work in.
static func strength(c: float, limit: int) -> float:
	return c * limit / RING_ORBS


## The limit now. The playground's and the Workshop's slots always go to 7.
func charge_limit() -> int:
	return limit_for(Run.summon_level(), Tune.charge_base, Tune.charge_steps) if from_run else RING_ORBS


## A special that's been swapped out: forget its cooldown and whatever it had going.
func _forget_gone(ws: Array[WeaponDef]) -> void:
	for w: WeaponDef in _cool.keys():
		if not ws.has(w):
			_cool.erase(w)
	for w: WeaponDef in _states.keys():
		if not ws.has(w):
			_states.erase(w)


func _physics_process(delta: float) -> void:
	Redraw.once(self)
	if Combat.frozen():
		return
	var ws: Array[WeaponDef] = list()
	_forget_gone(ws)
	var ready: Array[int] = []
	for i: int in mini(ws.size(), Tune.specials_max):
		if ws[i] == null:
			continue
		_cool[ws[i]] = maxf(0.0, float(_cool.get(ws[i], 0.0)) - delta)
		if _cool[ws[i]] == 0.0:
			ready.append(i)
	for w: WeaponDef in ws:  # behaviours with things still going (tentacles lashing)
		if w != null and w.behaviour is SpecialBehaviour:
			(w.behaviour as SpecialBehaviour).tick_special(self, w, _state(w), delta)

	if auto_charge >= 0.0:
		for i: int in ready:
			_release(ws[i], auto_charge, is_full(auto_charge))
			_cool[ws[i]] = Combat.cooldown_of(ws[i])
		if not ready.is_empty():
			_release_sound(ws, ready, auto_charge)
		_run_volleys(delta)
		return
	var calm: bool = Area.peaceful(player)  # a peaceful room: no charging, no release
	if calm:
		charge = 0.0
	var raw: bool = Input.is_action_pressed("special")
	_mouse_up_for = 0.0 if raw else _mouse_up_for + delta
	if raw:
		_mouse_hold = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var held: bool = still_held(raw, _was_held and _mouse_hold, _mouse_up_for, Tune.mouse_release_grace) \
		and not calm
	var released: bool = not calm and ((_was_held and not held) or (Input.is_action_just_pressed("special") and not held))
	_held_for = _held_for + delta if held else 0.0
	_was_held = held
	charge = charge_step(charge, held, _held_for, delta, not ready.is_empty(), Tune.charge_tap, Combat.charge_time())
	if Tune.music_weapons:  # one charge sound however many specials
		Sfx.weapons.special(get_instance_id(), held and charge > 0.0, held and is_full(charge))
	else:
		Sfx.hold("%d:charge" % get_instance_id(), &"charge", held and charge > 0.0, Vector2.INF, 0.7 + 0.6 * charge)
	if released:
		var c: float = 1.0 if Run.surging else charge  # Surge: every release is a full charge
		charge = 0.0
		for i: int in ready:
			_release(ws[i], strength(c, charge_limit()), is_full(c))
			_cool[ws[i]] = Combat.cooldown_of(ws[i])
		if is_full(c) and not ready.is_empty():
			Events.full_charge.emit(&"special")
		if not ready.is_empty():
			_release_sound(ws, ready, c)
	_run_volleys(delta)


## The release sound. Music weapons: one, as loud as the most charges any special let go (full at
## Tune.music_release_full_at). Old sounds: `release`, and a full charge's from Sfx (Events.full_charge).
func _release_sound(ws: Array[WeaponDef], ready: Array[int], c: float) -> void:
	if not Tune.music_weapons:
		if not is_full(c) or auto_charge >= 0.0:
			Sfx.play(&"release_full" if is_full(c) else &"release")
		return
	var n: int = 0
	for i: int in ready:
		n = maxi(n, charges_for(strength(c, charge_limit()), ws[i].charges_max))
	Sfx.weapons.release(is_full(c), n)


func _state(w: WeaponDef) -> Dictionary:
	if not _states.has(w):
		_states[w] = {}
	return _states[w]


## Let go at strength c (`full`: a full charge, whatever the limit): a special behaviour does its own thing; otherwise a volley of throws (one per
## charge) or one throw carrying the charges, with kick, shake and sparks growing per charge.
func _release(w: WeaponDef, c: float, full: bool) -> void:
	shots += 1
	var n: int = charges_for(c, w.charges_max)
	var source: HitSource = HitSource.of_weapon(w, FULL_PROC if full else 1.0)
	if w.behaviour is SpecialBehaviour:
		(w.behaviour as SpecialBehaviour).release(self, w, _state(w), c, n, source)
		return
	var split: FullChargeDef = w.full_charge if full else null
	var raw: int = roundi(c * w.charges_max)
	if w.charges_as == WeaponDef.ChargesAs.ONE_SHOT:
		_volleys.append({ "w": w, "n": 1, "i": 0, "t": 0.0, "split": split, "source": source, "charges": raw })
	else:
		_volleys.append({ "w": w, "n": n, "i": 0, "t": 0.0, "split": split, "source": source, "charges": 0 })
	var combat: Combat = Combat.current
	var face: float = player.face
	var kick: float = w.kick + w.kick_per_charge * raw
	if kick > 0.0:
		player.position.x -= face * kick
	var shake: float = w.fire_shake + w.shake_per_charge * raw
	if shake > 0.0 and Tune.blast_shake:
		combat.add_shake(shake)
	if w.muzzle_sparks > 0 and (kick > 0.0 or shake > 0.0):  # a back-blast behind the launcher
		combat.fx.sparks(player.position + Vector2(-10.0 * face, 0.0), w.main_color(), w.muzzle_sparks, 0.4)


## Each volley throws its next charge once its time comes; spread runs -0.5 to 0.5 across it.
func _run_volleys(delta: float) -> void:
	for v: Dictionary in _volleys:
		var w: WeaponDef = v.w
		while v.i < v.n and v.t >= v.i * w.volley_every:
			var spread: float = 0.0 if v.n == 1 else float(v.i) / (v.n - 1) - 0.5
			_throw(w, spread, v.split, v.source, v.charges)
			v.i += 1
		v.t += delta
	_volleys = _volleys.filter(func(v: Dictionary) -> bool: return v.i < v.n)


## One set of on_fire projectiles. Lobbed: later ones in a volley go farther and higher, the ones
## at either end softer. Forward: straight ahead.
func _throw(w: WeaponDef, spread: float, split: FullChargeDef, source: HitSource, charges: int = 0) -> void:
	var combat: Combat = Combat.current
	var face: float = player.face
	var at: Vector2 = player.position + Vector2(w.from.x * face, w.from.y)
	for p: ProjectileDef in w.on_fire:
		var v: Vector2
		if w.throw == WeaponDef.Throw.FORWARD:
			v = Vector2(face * p.speed * (Combat.bullet_speed() if w.uses_bullet_speed else 1.0), 0.0)
		else:
			var k: float = 1.0 + spread * w.volley_farther - absf(spread) * w.volley_flatter
			v = Vector2(face * p.speed * k, -p.lift - spread * w.volley_higher)
		v += player.velocity * w.inherit
		combat.bullets.add(p, at, v, split, source, false, 1.0, charges)


func ready_count() -> int:
	var ws: Array[WeaponDef] = list()
	var n: int = 0
	for i: int in mini(ws.size(), Tune.specials_max):
		if ws[i] != null and float(_cool.get(ws[i], 0.0)) == 0.0:
			n += 1
	return n


func _draw() -> void:
	var ws: Array[WeaponDef] = list()
	if ws.is_empty() or ws[0] == null:
		return
	for w: WeaponDef in ws:
		if w != null and w.behaviour is SpecialBehaviour:
			(w.behaviour as SpecialBehaviour).draw_special(self, w, _state(w))
	var n: int = maxi(1, roundi(charge * charge_limit())) if charge > 0.0 else ready_count()
	var t: float = Combat.current.t if Combat.current != null else 0.0
	for i: int in mini(n, RING_ORBS):
		var a: float = t * 2.2 + float(i) / maxf(n, 1) * TAU
		var p: Vector2 = Vector2(cos(a) * 26.0, sin(a) * 18.0)
		draw_circle(p, 3.5, ws[0].main_color())
		draw_circle(p, 3.5, Fx.INK, false, 1.5)
