extends GdUnitTestSuite
## The tutorial (areas/pieces/tutorial.gd): its lessons in order, starting again after dying, the way
## in from the title screen, and what to press in words (ui/input_names.gd). Saves go to a file of
## their own, not yours.

const SAVE: String = "user://test_tutorial_progress.json"

var _path: String
var _dungeon: Dictionary


func before_test() -> void:
	_path = Progress.path
	_dungeon = Progress.dungeon
	Progress.path = SAVE
	Progress.dungeon = {}
	Tutorial._from = 0
	Tutorial._kit = {}


func after_test() -> void:
	Run.end()
	Progress.path = _path
	Progress.dungeon = _dungeon
	Tutorial._from = 0
	Tutorial._kit = {}
	InputNames.pad = false
	DirAccess.remove_absolute(SAVE)


func _open() -> Tutorial:
	var area: Node = auto_free((load(Tutorial.SCENE) as PackedScene).instantiate())
	add_child(area)
	await get_tree().process_frame
	return area.get_node("Tutorial")


func _index(t: Tutorial, goal: TutorialStep.Goal) -> int:
	return t.steps.find(t.steps.filter(func(s: TutorialStep) -> bool: return s.goal == goal)[0])


func test_it_isnt_a_world_area() -> void:
	assert_bool(Areas.world.has_room(&"tutorial")).is_false()


func test_every_lesson_can_be_done() -> void:
	var t: Tutorial = await _open()
	for s: TutorialStep in t.steps:
		assert_str(s.title).is_not_empty()
		assert_int(s.progress().y).override_failure_message(s.title).is_greater(0)
		for pad: bool in [false, true]:  # (nothing left in braces, nothing without a button)
			assert_str(Tutorial.worded(s.text, pad)).not_contains("{").not_contains("?")
	assert_object(t.steps[0].entrance()).is_not_null()


## Every place things go is in the open, enemies and offers alike.
func test_nothing_is_inside_the_terrain() -> void:
	var t: Tutorial = await _open()
	var area: Area = Area.current(t)
	for s: TutorialStep in t.steps:
		for m: Vector2 in s._marks:
			assert_bool(area.solids.has_point(s.to_global(m))).is_false()
		if s != t.steps[0]:
			s.prepare()
		for e: Enemy in s._foes:
			assert_bool(area.solids.has_point(e.position)).override_failure_message("%s: %s" % [s.title, e.name]).is_false()


func test_a_lesson_done_opens_its_gate_and_readies_the_next() -> void:
	var t: Tutorial = await _open()
	var p: Player = Combat.current.player
	t.at = _index(t, TutorialStep.Goal.BOOST)
	var s: TutorialStep = t.steps[t.at]
	assert_bool(s.gate.blocked()).is_true()
	assert_bool(Area.current(t).solids.has_point(s.gate.global_position - Vector2(40, 0))).is_true()
	t._start(s)
	assert_bool(s.met()).is_false()
	s._count(TutorialStep.Goal.BOOST, 1.0)
	assert_bool(s.met()).is_true()
	p.hp = 1
	t._complete(p)
	assert_int(p.hp).is_equal(p.max_hp)
	assert_bool(s.gate.blocked()).is_false()
	assert_bool(Area.current(t).solids.has_point(s.gate.global_position - Vector2(40, 0))).is_false()
	for e: Enemy in t.steps[t.at]._foes:
		assert_bool(Combat.current.enemies.has(e)).is_true()


func test_the_super_lesson_fills_the_meter_and_needs_a_super() -> void:
	var t: Tutorial = await _open()
	var s: TutorialStep = t.steps[_index(t, TutorialStep.Goal.SUPER)]
	s.prepare()
	s.start()
	assert_float(Run.surge).is_equal(1.0)
	for e: Enemy in s._foes:
		e.die()
	assert_bool(s.met()).is_false()
	Combat.current.surge.fire()
	assert_bool(s.met()).is_true()


func test_dying_starts_again_at_the_last_entrance_with_what_you_had() -> void:
	var t: Tutorial = await _open()
	var last: int = t.steps.size() - 1
	Run.take(load("res://content/weapons/bomb.tres"))
	t.at = last
	t._start(t.steps[last])
	Run.end()  # (the death screen does)
	t = await _open()
	assert_int(t.at).is_equal(last)
	assert_int(Run.copies(load("res://content/weapons/bomb.tres"))).is_equal(1)
	assert_vector(Combat.current.player.position).is_equal_approx(t.steps[last].entrance().global_position, Vector2.ONE)
	for s: TutorialStep in t.steps:
		assert_bool(s.gate != null and s.gate.blocked()).is_false()


func test_what_to_press() -> void:
	var scheme: bool = TriggerFacing.on
	TriggerFacing.apply(false)
	assert_str(InputNames.full(&"primary", false)).is_equal("J or left mouse")
	assert_str(InputNames.full(&"primary", true)).is_equal("X")
	assert_str(InputNames.short(&"use", false)).is_equal("O")
	assert_str(InputNames.short(&"use", true)).is_equal("Y")
	assert_str(InputNames.full(&"boost", true)).is_equal("LT")
	TriggerFacing.apply(scheme)
	assert_str(InputNames.all(false)["move"]).is_equal("W A S D or the arrows")
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	InputNames.note(e)
	assert_bool(InputNames.pad).is_true()
	InputNames.note(InputEventKey.new())
	assert_bool(InputNames.pad).is_false()
