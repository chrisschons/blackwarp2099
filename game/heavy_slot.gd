class_name HeavySlot
extends Node2D
## The heavy slot (the beast): tap `heavy` for the strike, keep holding past `block_after` to
## block. The strike lunges, hits enemies in a box in front, and reflects enemy shots; the block
## slows you and bounces back shots that reach you. L is both `heavy` and `use`: a press that has
## something to use (Rooms.can_use) interacts instead of striking. Use's pad button (LB) strikes
## too when there's nothing to use. Uses `Run.heavy`; `heavy` here seeds it.
## (Port of behaviours/heavies.js: punch, block, reflect.)

@export var heavy: HeavyDef
@export var from_run: bool = true

var blocking: bool = false
var _cool: float = 0.0
var _anim: float = 0.0
var _held_for: float = 0.0
var _interacting: bool = false  ## the current press went to Use (an exit, NPC or thing), not the heavy
var _source: HitSource = HitSource.new()

@onready var player: Player = get_parent()


func _ready() -> void:
	if from_run and Run.heavy == null:
		Run.heavy = heavy


func def() -> HeavyDef:
	return Run.heavy if from_run else heavy


func _physics_process(delta: float) -> void:
	queue_redraw()
	var h: HeavyDef = def()
	if h == null or Combat.frozen() or player.dead:
		blocking = false
		return
	_cool = maxf(0.0, _cool - delta)
	_anim = maxf(0.0, _anim - delta)
	var pressed: bool = Input.is_action_just_pressed("heavy") or Input.is_action_just_pressed("use")
	var down: bool = Input.is_action_pressed("heavy") or Input.is_action_pressed("use")
	if pressed:
		_interacting = Input.is_action_just_pressed("use") and Rooms.can_use
	elif not down:
		_interacting = false
	var held: bool = down and not _interacting
	_held_for = _held_for + delta if held else 0.0
	if pressed and not _interacting and _cool == 0.0:
		_strike(h)
	blocking = h.block_after > 0.0 and held and _held_for > h.block_after
	if blocking:
		Combat.current.bullets.reflect(player.position, player.face, h.block_reach, h.block_damage, _source)


func _strike(h: HeavyDef) -> void:
	var combat: Combat = Combat.current
	var face: float = player.face
	_cool = h.cooldown
	_anim = h.anim
	player.position.x += face * h.lunge
	for e: Enemy in combat.enemies:
		if not e.alive():
			continue
		var dx: float = (e.position.x - player.position.x) * face
		var dy: float = e.position.y - player.position.y
		if dx < -10.0 or dx > h.reach + e.def.radius or absf(dy) > h.half_height + e.def.radius:
			continue
		combat.damage_enemy(e, h.damage * Combat.damage_scale(), Vector2(face, dy / 100.0), h.knock, h.shake,
			h.hitstop, false, _source)
	if combat.bullets.reflect(player.position, face, h.reflect_reach, h.reflect_damage, _source):
		combat.add_shake(2.0)
	Events.heavy.emit(StringName(h.name.to_snake_case()))


func _draw() -> void:
	var h: HeavyDef = def()
	if h == null:
		return
	var face: float = player.face
	if _anim > 0.0 and h.anim > 0.0:  # the fist, swinging out and back
		var k: float = 1.0 - _anim / h.anim
		draw_circle(Vector2(face * (30.0 + 60.0 * sin(k * PI)), 0.0), 14.0, Color(0.925, 0.894, 0.816, 0.9 - k * 0.6))
	if blocking:  # the guard arc
		var a0: float = -1.0 if face > 0.0 else PI - 1.0
		draw_arc(Vector2.ZERO, 40.0, a0, a0 + 2.0, 24, Bullets.REFLECT_COLOR, 6.0)
