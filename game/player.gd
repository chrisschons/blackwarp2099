class_name Player
extends CharacterBody2D
## Free flight in X and Y, no gravity (port of theblackwarp game/player.js).

## Which device is in use. Mouse buttons switch to MOUSE; flip/primary/special/beast keys and any
## gamepad button or stick switch to KEYS (facing by flip). Moving the mouse or pressing WASD
## doesn't change it (both hands rest there either way).
enum Device { KEYS, MOUSE }

const FLIP_QUEUE: float = 0.25
## How fast you get your speed back out of something sticky (all of it per second).
const MIRE_EASE: float = 2.5

## Stays where it is (the playground): no flying, and facing only flips with F.
@export var fixed: bool = false
## The beast and the rider who sits on its saddle (the JS player entity: two rigs, linked). Empty:
## the old sprite.
@export var beast_rig: PackedScene = load("res://rigs/player_beast.tscn")
@export var rider_rig: PackedScene = load("res://rigs/player_rider.tscn")
@export var rider_color: Color = Color("#35e0c0")
@export var rider_on: StringName = &"saddle"

var mount: Rig
var rider: Rig

## 1 = facing right, -1 = facing left.
var face: int = 1
var boosting: bool = false
var _burst: float = 0.0  ## seconds left of the burst a boost opens with (Tune.boost_burst)
var _burst_ready: bool = false  ## boosting, but not moving yet: the burst waits for the stick
var _burst_wait: float = 0.0  ## seconds till the next boost can open with one
## Seconds of invulnerability left after a hit (blinks meanwhile).
var hurt: float = 0.0
var hp: int = 5
var max_hp: int = 5
var dead: bool = false
var _fixed_at: Vector2
var device: Device = Device.KEYS
var _flip_timer: float = 0.0
var _flip_queued: float = 0.0
var _triggers: TriggerFacing = TriggerFacing.new()
var _dash: float = 0.0  ## seconds left of a dash (a Beast attack's: the ram, the uppercut's hop)
var _dash_velocity: Vector2
var _room: Area
var _wet: float = 0.0  ## how far under water it is (0..1), last step
var _bubbles: Dictionary = {}  ## the bubble trail's effect while under water
## Bubbles trail it from this far under (0..1).
const BUBBLES_FROM: float = 0.75
## Dash ghosts while boosting or dashing (game/afterimage.gd).
var afterimage: Afterimage
## Webs on it, slowing it (game/player_webs.gd).
var webs: PlayerWebs = PlayerWebs.new()
## What has hold of it, till it mashes out (game/player_grip.gd).
var grip: PlayerGrip = PlayerGrip.new()
## Your speed (a share) in something sticky you're passing through (mire): it eases off once you're out.
var _mired: float = 1.0

@onready var visual: Node2D = $Visual
@onready var flame: Polygon2D = $Visual/Flame
@onready var primary: PrimarySlot = get_node_or_null("PrimarySlot")
@onready var special: SpecialSlot = get_node_or_null("SpecialSlot")
@onready var beast: BeastSlot = get_node_or_null("BeastSlot")


func _ready() -> void:
	_fixed_at = position
	add_child(Occludable.make(Occludable.Kind.PLAYER))
	afterimage = Afterimage.new()
	afterimage.flat = Tune.afterimage_flat  # before add_child: _ready builds the shader from it
	add_child(afterimage)
	move_child(afterimage, 0)  # first child: ghosts draw behind the rigs
	if beast_rig != null:
		mount = beast_rig.instantiate()
		add_child(mount)
		visual.get_node("Sprite").visible = false
		flame.visible = false
		var seat: RigSocket = mount.socket(rider_on)
		if rider_rig != null and seat != null:
			rider = rider_rig.instantiate()
			rider.rig_color = rider_color
			seat.add_child(rider)
	add_child(webs)
	add_child(grip)
	max_hp = Progress.max_hp_for(Progress.level)
	hp = max_hp
	Progress.leveled.connect(_on_leveled)


## A level raises max health and heals you fully.
func _on_leveled(level: int) -> void:
	max_hp = Progress.max_hp_for(level)
	if not dead:
		hp = max_hp


func _update_rigs() -> void:
	if mount == null:
		return
	mount.flip = face
	mount.heading = velocity
	mount.visible = visual.visible  # (the hurt blink)
	mount.set_option(&"boost", &"on" if boosting else &"off")
	if rider != null:
		rider.flip = face


func radius() -> float:
	return ($Shape.shape as CircleShape2D).radius


## Lose health; at 0 the player dies (Events.player_died). Returns true if that killed them.
func take_damage(amount: int) -> bool:
	if dead or Tune.god:
		return false
	hp = maxi(0, hp - amount)
	if hp == 0:
		dead = true
		visual.visible = false
		webs.clear()
		grip.let_go()
		afterimage.emitting = false
		_water_look(0.0)
		Events.player_died.emit()
		return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		device = Device.MOUSE
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.is_action("flip") or event.is_action("primary") or event.is_action("special") \
				or event.is_action("beast") or event.is_action("use"):
			device = Device.KEYS
	elif event is InputEventJoypadButton and event.pressed:
		device = Device.KEYS
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		device = Device.KEYS


func _physics_process(delta: float) -> void:
	if Combat.frozen() or dead:
		return
	hurt = maxf(0.0, hurt - delta)
	webs.step(delta)
	grip.step(delta)
	visual.visible = hurt <= 0.0 or int(hurt * 20.0) % 2 == 0
	var move: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var was_boosting: bool = boosting
	var turn: int = _step_triggers(delta, move != Vector2.ZERO)
	boosting = Input.is_action_pressed("boost") or _triggers.boosting
	if boosting and not was_boosting:
		Events.boost_start.emit()
	if fixed:  # stays put, even against kick and recoil
		velocity = Vector2.ZERO
		position = _fixed_at
		_update_facing(delta, turn)
		visual.scale.x = face
		_update_rigs()
		return
	var slow: float = Tune.charge_slow if special != null and special.charge > 0.0 else 1.0
	if beast != null and beast.blocking:
		slow = minf(slow, beast.def().block_slow)
	if primary != null:
		slow = minf(slow, primary.speed())
	var wet: float = Water.submerged_in(_area(), position, Tune.water_blend)
	_step_burst(delta, boosting and not was_boosting, move != Vector2.ZERO)
	var boost_k: float = Water.water_boost(burst_speed(Tune.boost if boosting else 1.0, Tune.boost_burst,
			_burst, Tune.boost_burst_time), Tune.water_boost, wet)
	var target: Vector2 = move * Tune.speed * (1.0 + Run.stat(&"move_speed")) * boost_k * slow * webs.speed() * _mired
	_mired = move_toward(_mired, 1.0, delta * MIRE_EASE)
	if wet > 0.0:  # in water: slower, lifted toward the surface, floatier
		target = Water.water_target(target, wet, Tune.water_drag, Tune.water_lift)

	var was: Vector2 = velocity
	if Tune.accel <= 0.0:
		velocity = target
	else:
		velocity += (target - velocity) * (1.0 - exp(-Tune.accel * delta))
	if wet > 0.0:
		velocity = was.lerp(velocity, lerpf(1.0, 1.0 - exp(-Tune.water_accel * delta), wet))
	_water_look(wet)
	if _dash > 0.0:  # a dash overrides movement while it lasts
		_dash -= delta
		velocity = _dash_velocity
	if webs.stuck() or grip.held():
		velocity = Vector2.ZERO
		_dash = 0.0

	_update_facing(delta, turn)
	move_and_slide()
	_clamp_to_room()

	visual.scale.x = face
	if mount == null:
		flame.visible = boosting
	_update_rigs()
	afterimage.emitting = Tune.afterimage and (boosting or _burst > 0.0 or _dash > 0.0)


func _exit_tree() -> void:
	if _wet > 0.0:  # (leaving the area under water: the sound opens up again)
		Sfx.muffle(0.0)


## The area it's in (cached), for its water.
func _area() -> Area:
	if _room == null or not is_instance_valid(_room):
		_room = Area.current(self)
	return _room


## Under water (`wet` 0..1): tinted toward the water's under_tint, bubbles while well under, and
## the sound muffled.
func _water_look(wet: float) -> void:
	if wet == _wet:
		return
	_wet = wet
	var w: Water = _area().water_at(position.x) if wet > 0.0 and _area() != null else null
	visual.modulate = Color.WHITE.lerp(w.under_tint, wet) if w != null else Color.WHITE
	Sfx.muffle(wet)
	if wet >= BUBBLES_FROM and _bubbles.is_empty() and Combat.current != null:
		_bubbles = Combat.current.fx.play(EffectDef.find(&"bubbles"), { "host": self })
	elif wet < BUBBLES_FROM * 0.7 and not _bubbles.is_empty():
		_bubbles.stopped = true
		_bubbles = {}


## Moves the player at `vel` for `time` seconds, overriding movement (Beast attacks: the ram, the
## uppercut's hop). Nothing while `fixed`; walls and the room's bounds still stop it.
func dash(time: float, vel: Vector2) -> void:
	if fixed or webs.stuck() or grip.held():
		return
	_dash = time
	_dash_velocity = vel


## The burst a boost opens with. It starts once you're boosting and moving, and runs its course even if
## the boost was only tapped.
func _step_burst(delta: float, started: bool, moving: bool) -> void:
	_burst = maxf(0.0, _burst - delta)
	_burst_wait = maxf(0.0, _burst_wait - delta)
	if _triggers.tapped and _burst > 0.0:  # only a turn: the rest of the burst, and of its cooldown, is given back
		_burst_wait = maxf(0.0, _burst_wait - Tune.boost_burst_cooldown * _burst / Tune.boost_burst_time)
		_burst = 0.0
	if started:
		_burst_ready = _burst_wait == 0.0
	_burst_ready = _burst_ready and boosting
	if _burst_ready and moving:
		_burst_ready = false
		_burst = Tune.boost_burst_time
		_burst_wait = Tune.boost_burst_cooldown


## The speed factor with `left` of the burst's `time` seconds to go: from `peak` down to `base`.
static func burst_speed(base: float, peak: float, left: float, time: float) -> float:
	if left <= 0.0 or time <= 0.0:
		return base
	return lerpf(base, maxf(base, peak), minf(1.0, left / time))


## You're in something sticky (goop) this frame: no faster than this share of your speed.
func mire(share: float) -> void:
	_mired = minf(_mired, clampf(share, 0.05, 1.0))


func dashing() -> bool:
	return _dash > 0.0


## The triggers, while they set the facing (TriggerFacing.on): the way to turn now, or 0.
func _step_triggers(delta: float, moving: bool) -> int:
	var left: bool = TriggerFacing.on and Input.is_action_pressed("face_left")
	var right: bool = TriggerFacing.on and Input.is_action_pressed("face_right")
	if left or right:
		device = Device.KEYS
	return _triggers.step(left, right, face, delta, 0.0 if moving else Tune.trigger_boost_hold,
			Tune.trigger_boost_hold)


## `turn`: the way a trigger just turned you (-1 or 1; no cooldown, as with the mouse), or 0.
func _update_facing(delta: float, turn: int = 0) -> void:
	_flip_timer = maxf(0.0, _flip_timer - delta)
	if not fixed and (Tune.always_face_mouse or device == Device.MOUSE):
		face = 1 if get_global_mouse_position().x >= global_position.x else -1
		return
	if turn != 0:
		_flip_queued = 0.0
		if turn != face:
			face = turn
			Sfx.play(&"flip")
	# A press during the cooldown isn't lost: it's held for a moment and flips as soon as it can.
	if Input.is_action_just_pressed("flip"):
		_flip_queued = FLIP_QUEUE
	_flip_queued = maxf(0.0, _flip_queued - delta)
	if _flip_queued > 0.0 and _flip_timer == 0.0:
		face = -face
		_flip_timer = Tune.flip_cooldown
		Sfx.play(&"flip")
		_flip_queued = 0.0


func _clamp_to_room() -> void:
	var room: Area = Area.current(self)
	if room == null:
		return
	var r: float = ($Shape.shape as CircleShape2D).radius
	if room.loop:  # (plans/planet-core.md: round to the other side; the camera follows in the same frame)
		var was: Vector2 = position
		position = room.wrap_player(position)
		if position != was:
			reset_physics_interpolation()
	else:
		position.x = clampf(position.x, r, room.size.x - r)
		position.y = clampf(position.y, r, room.size.y - r)
	if room.solids != null:  # shoved into terrain somehow (a hit, a push): climb back out
		position = room.solids.push_out(position, r)
