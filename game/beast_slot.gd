class_name BeastSlot
extends Node2D
## The Beast slot (the beast): tap `beast` for the strike, keep holding past `block_after` to
## block. The slot does what every Beast attack shares: the input, the cooldown, the block (slows you and
## bounces back shots that reach you), `Events.beast`, and helpers for the strikes (`hit`,
## `reflect`). The strike itself is the Beast attack's behaviour (BeastBehaviour). Only `beast` strikes;
## `use` is separate (Areas). Uses `Run.beast`; `beast` here seeds it.
## Tapping again soon carries on a combo: the Beast attack's own strikes, then the moves found so far
## (BeastDef.moves). Any press counts, whether the strike before it hit or not; too long a gap starts over.
## (Port of behaviours/heavies.js: block, reflect.)

## A press this long before the strike is ready isn't lost (nor is one during hitstop).
const PRESS_KEPT: float = 0.16

@export var beast: BeastDef
@export var from_run: bool = true

var blocking: bool = false
## Where in the combo the next strike is (an index into `moves`).
var step: int = 0
var _combo_left: float = 0.0  ## seconds left to carry the combo on
var _pressed: float = 0.0  ## seconds left of a press kept until the strike is ready
var _cool: float = 0.0
var _held_for: float = 0.0
var _states: Dictionary[BeastDef, Dictionary] = {}  ## each move's own state: one can outlast the next press
var _sources: Dictionary[BeastDef, HitSource] = {}
var _for: BeastDef  ## the Beast attack all this belongs to

@onready var player: Player = get_parent()


func _ready() -> void:
	if from_run and Run.beast == null:
		Run.beast = beast


func def() -> BeastDef:
	return Run.beast if from_run else beast


## The combo as it stands: the Beast attack's own strikes, then the moves found so far.
func moves() -> Array[BeastDef]:
	var h: BeastDef = def()
	return h.moves(Progress.unlocked_combos) if h != null else []


func _physics_process(delta: float) -> void:
	Redraw.once(self)
	var h: BeastDef = def()
	if h != _for:  # a new Beast attack (the P screen) starts fresh
		_reset(h)
	if h == null or player.dead:
		blocking = false
		return
	if Input.is_action_just_pressed("beast"):  # (before the hitstop check, or quick taps get lost in it)
		_pressed = PRESS_KEPT
	if Combat.frozen():
		blocking = false
		return
	_cool = maxf(0.0, _cool - delta)
	var held: bool = Input.is_action_pressed("beast")
	_held_for = _held_for + delta if held else 0.0
	for m: BeastDef in _states:
		if m.behaviour != null:
			m.behaviour.tick(self, m, _states[m], delta)
	_combo_left = maxf(0.0, _combo_left - delta)
	if _combo_left == 0.0:
		step = 0
	if _pressed > 0.0 and _cool == 0.0:
		strike()
	_pressed = maxf(0.0, _pressed - delta)
	var was_blocking: bool = blocking
	blocking = h.block_after > 0.0 and held and _held_for > h.block_after
	if blocking and not was_blocking:
		Sfx.play(&"block")
	if blocking:
		reflect(h.block_reach, h.block_damage)


func _reset(h: BeastDef) -> void:
	_for = h
	_states = {}
	_sources = {}
	step = 0
	_combo_left = 0.0


## The next strike of the combo, as a press would do it (ignores the cooldown; sets it).
func strike() -> void:
	var h: BeastDef = def()
	if h == null:
		return
	if h != _for:
		_reset(h)
	var all: Array[BeastDef] = moves()
	var m: BeastDef = all[step % all.size()]
	step = (step + 1) % all.size()
	_pressed = 0.0
	_cool = m.cooldown
	_combo_left = m.cooldown + h.chain_window
	if not _states.has(m):
		_states[m] = {}  # (not get_or_add: it hands back a different Dictionary from the one it stores)
	if m.behaviour != null:
		m.behaviour.strike(self, m, _states[m])
	Events.beast.emit(StringName(m.name.to_snake_case()))


func _source_of(h: BeastDef) -> HitSource:
	if not _sources.has(h):
		var s: HitSource = HitSource.new()
		s.proc = h.proc
		s.breaks_shields = true
		_sources[h] = s
	return _sources[h]


## A strike's hit on one enemy, with the Beast attack's damage, knock, shake and hitstop.
func hit(e: Enemy, dir: Vector2, h: BeastDef) -> void:
	Combat.current.damage_enemy(e, h.damage * Combat.damage_scale(), dir, h.knock, h.shake, h.hitstop,
		false, _source_of(h))


## Enemy shots within `reach` in front fly back, hurting for `damage`. True if any did.
func reflect(reach: float, damage: float) -> bool:
	var any: bool = Combat.current.bullets.reflect(player.position, player.face, reach, damage, _source_of(def()))
	if any:
		Sfx.play(&"reflect")
	return any


## Enemy shots for which `inside(at)` is true are cut (gone, with sparks in `color`).
func cut_shots(inside: Callable, color: Color) -> void:
	Combat.current.bullets.cut_enemy_shots(func(at: Vector2, _r: float) -> bool: return inside.call(at), color)


func _draw() -> void:
	var h: BeastDef = def()
	if h == null:
		return
	if h == _for:
		for m: BeastDef in _states:
			if m.behaviour != null:
				m.behaviour.draw(self, self, m, _states[m])
	if blocking:  # the guard arc
		var a0: float = -1.0 if player.face > 0.0 else PI - 1.0
		draw_arc(Vector2.ZERO, 40.0, a0, a0 + 2.0, 24, Bullets.REFLECT_COLOR, 6.0)
