@tool
class_name TutorialStep
extends Node2D
## One lesson of the tutorial (Tutorial runs them in tree order). It starts once the player is past its
## x. Its children, all movable in the editor:
## - enemies and TutorialProps: they appear when the lesson before it is done and wake when it starts;
## - Marker2Ds: the rings to fly through (RINGS), or where the offers go (TAKE);
## - an Entrance: dying from here on starts again at this lesson.

## RINGS: fly through each. BOOST: boost for `count` seconds in all. KILL: beat or break everything it
## holds. FULL_CHARGE: let go of `count` full charges. TAKE: take one of `offers`. SUPER: fire a super,
## and beat everything it holds.
enum Goal { RINGS, BOOST, KILL, FULL_CHARGE, TAKE, SUPER }

const RING: float = 62.0
const OFFER_GAP: float = 260.0
const CREAM: Color = Color("#ece4d0")
const TEAL: Color = Color("#35e0c0")

@export var goal: Goal = Goal.KILL
@export var title: String = ""
## Actions in braces become what to press: "{primary}", "{move}" (InputNames.all), "{turn}" (Tutorial.worded).
@export_multiline var text: String = ""
@export var count: int = 1
@export var offers: Array[WeaponDef] = []
## Opens when it's done.
@export var gate: TutorialGate
## Its enemies come for you wherever you are.
@export var hunts: bool = false

var started: bool = false
var _foes: Array[Enemy] = []
var _held_back: bool = false
var _marks: PackedVector2Array = []
var _hit: Dictionary = {}  ## rings flown through
var _done: float = 0.0  ## seconds boosted, charges let go, supers fired
var _taken: bool = false
var _laid_out: Array[DungeonOffer] = []
var _t: float = 0.0


## Its enemies wait outside the area until `prepare` (taken out before they get to start).
func _enter_tree() -> void:
	if Engine.is_editor_hint() or _held_back:
		return
	_held_back = true
	add_to_group(Area.GLOW)
	for n: Node in get_children():
		if n is Enemy:
			_foes.append(n)
		elif n is Marker2D:
			_marks.append((n as Marker2D).position)
	for e: Enemy in _foes:
		remove_child(e)


func _exit_tree() -> void:
	for e: Variant in _foes:
		if is_instance_valid(e) and (e as Enemy).get_parent() == null:  # (never put in the area)
			(e as Enemy).free()


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	z_index = 4
	Events.full_charge.connect(func(_slot: StringName) -> void: _count(Goal.FULL_CHARGE))
	Events.super_fired.connect(func(_r: SuperRecipe) -> void: _count(Goal.SUPER))


func entrance() -> Entrance:
	for n: Node in get_children():
		if n is Entrance:
			return n
	return null


## The lesson before it is done: what it holds is put in the area, asleep.
func prepare() -> void:
	var area: Area = Area.current(self)
	for e: Enemy in _foes:
		e.position = area.to_local(to_global(e.position))  # (combat works in the area's own space)
		area.add_child(e)
		e.respawns = goal == Goal.FULL_CHARGE
		e.set_physics_process(false)


func start() -> void:
	started = true
	for e: Variant in _foes:
		if is_instance_valid(e):
			(e as Enemy).hunts = hunts
			(e as Enemy).set_physics_process(true)
	if goal == Goal.SUPER:
		Run.surge = 1.0
	if goal == Goal.TAKE:
		_lay_out()


func _count(of: Goal, by: float = 1.0) -> void:
	if started and goal == of:
		_done += by


## How far along: { done, of }.
func progress() -> Vector2i:
	match goal:
		Goal.RINGS:
			return Vector2i(_hit.size(), _marks.size())
		Goal.KILL:
			return Vector2i(_foes.size() - _left(), _foes.size())
		Goal.TAKE:
			return Vector2i(int(_taken), 1)
	return Vector2i(mini(int(_done), count), count)


func met() -> bool:
	var p: Vector2i = progress()
	return started and p.x >= p.y and (goal != Goal.SUPER or _left() == 0)


func _left() -> int:
	return _foes.filter(func(e: Variant) -> bool: return is_instance_valid(e) and (e as Enemy).alive()).size()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not started or Combat.current == null:
		return
	_t += delta
	var p: Player = Combat.current.player
	if goal == Goal.BOOST and p.boosting and p.velocity.length() > 1.0:
		_count(Goal.BOOST, delta)
	if goal != Goal.RINGS:
		return
	for i: int in _marks.size():
		if not _hit.has(i) and p.global_position.distance_to(to_global(_marks[i])) < RING:
			_hit[i] = _t
			Sfx.play(&"ink")
			Combat.current.fx.sparks(to_global(_marks[i]), TEAL, 16, 1.0)
	Redraw.once(self)


# ---------------- the offers ----------------

func _lay_out() -> void:
	for i: int in offers.size():
		var o: DungeonOffer = DungeonOffer.new()
		o.weapon = offers[i]
		o.position = _marks[0] + Vector2((i - (offers.size() - 1) / 2.0) * OFFER_GAP, 0.0)
		o.taken.connect(_on_taken)
		_laid_out.append(o)
		add_child(o)


func _on_taken(_o: DungeonOffer, _dropped: WeaponDef, _n: int) -> void:
	_taken = true
	Sfx.play(&"ui_select")
	for o: DungeonOffer in _laid_out:
		Combat.current.fx.sparks(o.global_position, o.weapon.main_color(), 12, 0.7)
		o.queue_free()
	_laid_out.clear()


func _draw() -> void:
	if Engine.is_editor_hint():
		draw_dashed_line(Vector2(0, -400), Vector2(0, 400), TEAL, 3.0, 20.0)
		draw_string(ThemeDB.fallback_font, Vector2(8, -380), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, TEAL)
		return
	if goal != Goal.RINGS:
		return
	for i: int in _marks.size():
		var gone: float = clampf((_t - float(_hit[i])) / 0.35, 0.0, 1.0) if _hit.has(i) else 0.0
		if gone >= 1.0:
			continue
		var r: float = RING * (1.0 + gone * 0.6) + 3.0 * sin(_t * 3.0 + i)
		draw_circle(_marks[i], r, Color(CREAM, 0.08 * (1.0 - gone)))
		draw_arc(_marks[i], r, 0.0, TAU, 48, Color(Fx.INK, 1.0 - gone), 13.0, true)
		draw_arc(_marks[i], r, 0.0, TAU, 48, Color(TEAL if _hit.has(i) else CREAM, 1.0 - gone), 7.0, true)
