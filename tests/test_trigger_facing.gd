extends GdUnitTestSuite
## The triggers setting the facing (game/trigger_facing.gd): turning, boosting, the switch.

const HOLD: float = 0.15
const DT: float = 0.05

var _was: bool
var _path: String


func before_test() -> void:
	_was = TriggerFacing.on
	_path = TriggerFacing.settings_path
	TriggerFacing.settings_path = "user://test_trigger_settings.cfg"
	TriggerFacing.apply(false)


func after_test() -> void:
	for a: StringName in [&"face_left", &"face_right", &"boost", &"flip"]:
		Input.action_release(a)
	DirAccess.remove_absolute(TriggerFacing.settings_path)
	TriggerFacing.settings_path = _path
	TriggerFacing.apply(_was)


func test_a_tap_turns_without_boosting() -> void:
	var t: TriggerFacing = TriggerFacing.new()
	assert_int(t.step(true, false, 1, DT, HOLD)).is_equal(-1)
	assert_bool(t.boosting).is_false()
	assert_int(t.step(true, false, -1, DT, HOLD)).is_equal(0)
	assert_bool(t.boosting).is_false()
	t.step(false, false, -1, DT, HOLD)
	assert_bool(t.boosting).is_false()


func test_a_hold_turns_then_boosts() -> void:
	var t: TriggerFacing = TriggerFacing.new()
	t.step(false, true, -1, DT, HOLD)
	for i: int in 4:
		t.step(false, true, 1, DT, HOLD)
	assert_bool(t.boosting).is_true()
	t.step(false, false, 1, DT, HOLD)
	assert_bool(t.boosting).is_false()


func test_already_facing_that_way_boosts_at_once() -> void:
	var t: TriggerFacing = TriggerFacing.new()
	t.step(false, true, 1, DT, HOLD)
	assert_bool(t.boosting).is_true()


func test_the_last_trigger_pressed_counts_and_the_boost_carries_over() -> void:
	var t: TriggerFacing = TriggerFacing.new()
	t.step(false, true, 1, DT, HOLD)
	assert_int(t.step(true, true, 1, DT, HOLD)).is_equal(-1)
	assert_bool(t.boosting).is_true()
	assert_int(t.step(false, true, -1, DT, HOLD)).is_equal(1)  # back to the one still held
	assert_bool(t.boosting).is_true()


func _pad(action: StringName) -> int:
	return InputMap.action_get_events(action).filter(func(e: InputEvent) -> bool: return e is InputEventJoypadMotion).size()


func test_the_switch_moves_only_the_triggers_and_is_kept() -> void:
	var keys: int = InputMap.action_get_events(&"boost").size() - 1
	TriggerFacing.choose(true)
	assert_int(_pad(&"boost") + _pad(&"flip")).is_equal(0)
	assert_int(InputMap.action_get_events(&"boost").size()).is_equal(keys)
	assert_str(InputNames.full(&"boost", true)).is_equal("LT or RT")
	assert_str(InputNames.full(&"boost", false)).is_equal("Space")
	TriggerFacing.apply(false)
	assert_str(InputNames.full(&"boost", true)).is_equal("LT")
	assert_str(InputNames.full(&"flip", true)).is_equal("RT")
	TriggerFacing.load_settings()
	assert_bool(TriggerFacing.on).is_true()


func test_its_on_unless_you_turned_it_off() -> void:
	TriggerFacing.load_settings()  # (nothing saved yet)
	assert_bool(TriggerFacing.on).is_true()
	TriggerFacing.choose(false)
	TriggerFacing.apply(true)
	TriggerFacing.load_settings()
	assert_bool(TriggerFacing.on).is_false()


func test_the_tutorial_says_how_to_turn() -> void:
	assert_str(Tutorial.worded("{turn}", true)).contains("RT").contains("turns you round")
	TriggerFacing.apply(true)
	assert_str(Tutorial.worded("{turn}", true)).contains("LT").contains("faces left").contains("faces right")
	assert_str(Tutorial.worded("{turn}", false)).contains("F").contains("turns you round")


func test_super_is_on_either_bumper() -> void:
	assert_str(InputNames.full(&"surge", true)).is_equal("LB or RB")


## The player: held left while flying right backs away, boosted, still facing left.
func test_the_player_backs_away_facing_the_enemy() -> void:
	TriggerFacing.apply(true)
	var area: Node = auto_free((load("res://tests/scenes/test_area.tscn") as PackedScene).instantiate())
	add_child(area)
	await get_tree().process_frame
	var p: Player = Combat.current.player
	p.face = 1
	Input.action_press(&"move_right")
	Input.action_press(&"face_left")
	p._physics_process(0.01)
	assert_int(p.face).is_equal(-1)
	assert_bool(p.boosting).is_true()  # (at once: it's moving)
	for i: int in 20:
		p._physics_process(0.01)
	Input.action_release(&"move_right")
	assert_int(p.face).is_equal(-1)
	assert_bool(p.boosting).is_true()
	assert_float(p.velocity.x).is_greater(Tune.speed)


func test_the_pause_screen_has_the_switch() -> void:
	Pause._trigger_facing.button_pressed = false
	Pause._trigger_facing.button_pressed = true
	assert_bool(TriggerFacing.on).is_true()
	Pause._trigger_facing.button_pressed = false
	assert_bool(TriggerFacing.on).is_false()
