class_name HeavySlot
extends Node2D
## The heavy slot (the beast): tap `heavy` for the strike, keep holding past `block_after` to
## block. The slot does what every heavy shares: the input, the cooldown, the block (slows you and
## bounces back shots that reach you), `Events.heavy`, and helpers for the strikes (`hit`,
## `reflect`). The strike itself is the heavy's behaviour (HeavyBehaviour). L is both `heavy` and
## `use`: a press that has something to use (Rooms.can_use) interacts instead of striking. Use's
## pad button (LB) strikes too when there's nothing to use. Uses `Run.heavy`; `heavy` here seeds it.
## (Port of behaviours/heavies.js: block, reflect.)

@export var heavy: HeavyDef
@export var from_run: bool = true

var blocking: bool = false
var _cool: float = 0.0
var _held_for: float = 0.0
var _interacting: bool = false  ## the current press went to Use (an exit, NPC or thing), not the heavy
var _source: HitSource = HitSource.new()
var _st: Dictionary = {}  ## the behaviour's own state
var _st_for: HeavyDef  ## the heavy `_st` belongs to

@onready var player: Player = get_parent()


func _ready() -> void:
	if from_run and Run.heavy == null:
		Run.heavy = heavy


func def() -> HeavyDef:
	return Run.heavy if from_run else heavy


func _physics_process(delta: float) -> void:
	queue_redraw()
	var h: HeavyDef = def()
	if h != _st_for:  # a new heavy (the P screen) starts with fresh state
		_st = {}
		_st_for = h
	if h == null or Combat.frozen() or player.dead:
		blocking = false
		return
	_cool = maxf(0.0, _cool - delta)
	var pressed: bool = Input.is_action_just_pressed("heavy") or Input.is_action_just_pressed("use")
	var down: bool = Input.is_action_pressed("heavy") or Input.is_action_pressed("use")
	if pressed:
		_interacting = Input.is_action_just_pressed("use") and Rooms.can_use
	elif not down:
		_interacting = false
	var held: bool = down and not _interacting
	_held_for = _held_for + delta if held else 0.0
	if h.behaviour != null:
		h.behaviour.tick(self, h, _st, delta)
	if pressed and not _interacting and _cool == 0.0:
		strike()
	var was_blocking: bool = blocking
	blocking = h.block_after > 0.0 and held and _held_for > h.block_after
	if blocking and not was_blocking:
		Sfx.play(&"block")
	if blocking:
		reflect(h.block_reach, h.block_damage)


## The strike, as a press would do it (ignores the cooldown; sets it).
func strike() -> void:
	var h: HeavyDef = def()
	if h == null:
		return
	_cool = h.cooldown
	_source.proc = h.proc
	if h.behaviour != null:
		h.behaviour.strike(self, h, _st)
	Events.heavy.emit(StringName(h.name.to_snake_case()))


## A strike's hit on one enemy, with the heavy's damage, knock, shake and hitstop.
func hit(e: Enemy, dir: Vector2, h: HeavyDef) -> void:
	Combat.current.damage_enemy(e, h.damage * Combat.damage_scale(), dir, h.knock, h.shake, h.hitstop,
		false, _source)


## Enemy shots within `reach` in front fly back, hurting for `damage`. True if any did.
func reflect(reach: float, damage: float) -> bool:
	var any: bool = Combat.current.bullets.reflect(player.position, player.face, reach, damage, _source)
	if any:
		Sfx.play(&"reflect")
	return any


## Enemy shots for which `inside(at)` is true are cut (gone, with sparks in `color`).
func cut_shots(inside: Callable, color: Color) -> void:
	Combat.current.bullets.cut_enemy_shots(func(at: Vector2, _r: float) -> bool: return inside.call(at), color)


func _draw() -> void:
	var h: HeavyDef = def()
	if h == null:
		return
	if h.behaviour != null and h == _st_for:
		h.behaviour.draw(self, self, h, _st)
	if blocking:  # the guard arc
		var a0: float = -1.0 if player.face > 0.0 else PI - 1.0
		draw_arc(Vector2.ZERO, 40.0, a0, a0 + 2.0, 24, Bullets.REFLECT_COLOR, 6.0)
