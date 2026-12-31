extends GdUnitTestSuite
## The burst a boost opens with (game/player.gd, Tune.boost_burst).

const STEP: float = 0.01
const ACTIONS: Array[StringName] = [&"boost", &"move_right", &"face_left", &"face_right"]

var _was_on: bool
var _p: Player


func before_test() -> void:
	_was_on = TriggerFacing.on
	var area: Node = auto_free((load("res://tests/scenes/test_area.tscn") as PackedScene).instantiate())
	add_child(area)
	await get_tree().process_frame
	_p = Combat.current.player
	_p.set_physics_process(false)  # only the steps below
	_p.face = 1


func after_test() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	TriggerFacing.apply(_was_on)


func _steps(seconds: float) -> void:
	for i: int in roundi(seconds / STEP):
		_p._physics_process(STEP)


## Its speed after one more step, in times normal speed.
func _speed() -> float:
	_p._physics_process(STEP)
	return _p.velocity.x / (Tune.speed * (1.0 + Run.stat(&"move_speed")))


func test_the_speed_eases_from_the_peak_to_the_base() -> void:
	assert_float(Player.burst_speed(1.5, 3.0, 0.3, 0.3)).is_equal_approx(3.0, 0.001)
	assert_float(Player.burst_speed(1.5, 3.0, 0.15, 0.3)).is_equal_approx(2.25, 0.001)
	assert_float(Player.burst_speed(1.5, 3.0, 0.0, 0.3)).is_equal_approx(1.5, 0.001)
	assert_float(Player.burst_speed(1.5, 1.0, 0.3, 0.3)).is_equal_approx(1.5, 0.001)  # never slower
	assert_float(Player.burst_speed(1.5, 3.0, 0.3, 0.0)).is_equal_approx(1.5, 0.001)


func test_holding_bursts_then_settles_at_the_boost() -> void:
	Input.action_press(&"move_right")
	Input.action_press(&"boost")
	assert_float(_speed()).is_equal_approx(Tune.boost_burst, 0.01)
	_steps(Tune.boost_burst_time + 0.02)
	assert_float(_speed()).is_equal_approx(Tune.boost, 0.01)
	_steps(Tune.boost_burst_cooldown)
	assert_float(_speed()).is_equal_approx(Tune.boost, 0.01)  # (once per press)


func test_a_tap_gives_the_whole_burst() -> void:
	Input.action_press(&"move_right")
	Input.action_press(&"boost")
	_steps(0.05)
	Input.action_release(&"boost")
	assert_float(_speed()).is_greater(Tune.boost)
	_steps(Tune.boost_burst_time)
	assert_float(_speed()).is_equal_approx(1.0, 0.01)


func test_boosting_again_too_soon_is_a_plain_boost() -> void:
	Input.action_press(&"move_right")
	Input.action_press(&"boost")
	_steps(Tune.boost_burst_time + 0.02)
	Input.action_release(&"boost")
	_steps(0.02)
	Input.action_press(&"boost")
	assert_float(_speed()).is_equal_approx(Tune.boost, 0.01)
	Input.action_release(&"boost")
	_steps(Tune.boost_burst_cooldown)
	Input.action_press(&"boost")
	assert_float(_speed()).is_equal_approx(Tune.boost_burst, 0.01)


func test_boosting_while_still_saves_it_for_moving() -> void:
	Input.action_press(&"boost")
	_steps(0.5)
	Input.action_press(&"move_right")
	assert_float(_speed()).is_equal_approx(Tune.boost_burst, 0.01)


func test_triggers_burst_at_once_even_when_they_turn_you() -> void:
	TriggerFacing.apply(true)
	Input.action_press(&"move_right")
	Input.action_press(&"face_right")
	assert_float(_speed()).is_equal_approx(Tune.boost_burst, 0.01)
	Input.action_release(&"face_right")
	_steps(Tune.boost_burst_cooldown + 0.02)
	Input.action_press(&"face_left")
	assert_float(_speed()).is_equal_approx(Tune.boost_burst, 0.01)  # no pause for the turn
	assert_int(_p.face).is_equal(-1)
	_steps(Tune.trigger_boost_hold + 0.02)
	Input.action_release(&"face_left")  # held past a tap: the burst runs its course
	assert_float(_speed()).is_greater(1.2)


func test_a_tap_that_turns_you_cuts_the_burst() -> void:
	TriggerFacing.apply(true)
	Input.action_press(&"move_right")
	Input.action_press(&"face_left")
	_steps(0.05)
	Input.action_release(&"face_left")
	assert_float(_speed()).is_equal_approx(1.0, 0.01)
	assert_int(_p.face).is_equal(-1)
	_steps(Tune.boost_burst_cooldown * 0.3)  # most of the cooldown was given back
	Input.action_press(&"face_right")
	assert_float(_speed()).is_equal_approx(Tune.boost_burst, 0.01)


func test_turning_while_still_waits_until_you_move() -> void:
	TriggerFacing.apply(true)
	Input.action_press(&"face_left")
	_steps(0.05)
	assert_bool(_p.boosting).is_false()
	Input.action_press(&"move_right")
	assert_float(_speed()).is_equal_approx(Tune.boost_burst, 0.01)
