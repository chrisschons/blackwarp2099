extends GdUnitTestSuite
## The special slot's charge rules (game/special_slot.gd), from the JS abilities.js + bomb.js:
## a tap gives one charge; holding fills the charge over charge_time after the tap window; a
## release gives round(charge × charges_max) charges; only a full charge counts as full.

const STEP: float = 1.0 / 120.0  ## the game's physics tick
const TAP: float = 0.15
const CHARGE_TIME: float = 1.0
const CHARGES_MAX: int = 7


## Hold for `seconds` (120 Hz steps) and return the charge at release.
func _hold(seconds: float, any_ready: bool = true, charge_time: float = CHARGE_TIME) -> float:
	var c: float = 0.0
	var held_for: float = 0.0
	for i: int in roundi(seconds / STEP):
		held_for += STEP
		c = SpecialSlot.charge_step(c, true, held_for, STEP, any_ready, TAP, charge_time)
	return c


func test_tap_gives_one_charge() -> void:
	var c: float = _hold(0.1)  # released inside the tap window
	assert_float(c).is_equal(0.0)
	assert_int(SpecialSlot.charges_for(c, CHARGES_MAX)).is_equal(1)
	assert_bool(SpecialSlot.is_full(c)).is_false()


func test_half_charge() -> void:
	var c: float = _hold(TAP + 0.5)
	assert_float(c).is_equal_approx(0.5, STEP * 1.5)
	assert_int(SpecialSlot.charges_for(c, CHARGES_MAX)).is_between(3, 4)  # round(3.5 ± a tick)
	assert_bool(SpecialSlot.is_full(c)).is_false()


func test_full_charge() -> void:
	var c: float = _hold(TAP + CHARGE_TIME + 0.05)
	assert_float(c).is_equal(1.0)
	assert_int(SpecialSlot.charges_for(c, CHARGES_MAX)).is_equal(CHARGES_MAX)
	assert_bool(SpecialSlot.is_full(c)).is_true()


func test_charge_never_passes_full() -> void:
	assert_float(_hold(5.0)).is_equal(1.0)


func test_just_short_of_full_is_not_full() -> void:
	var c: float = _hold(TAP + CHARGE_TIME - 0.05)
	assert_bool(SpecialSlot.is_full(c)).is_false()
	assert_int(SpecialSlot.charges_for(c, CHARGES_MAX)).is_equal(CHARGES_MAX)  # round(6.65) = 7, but no split


func test_no_charge_while_cooling() -> void:
	assert_float(_hold(2.0, false)).is_equal(0.0)


func test_charge_time_from_tune() -> void:
	assert_float(_hold(TAP + 1.0, true, 2.0)).is_equal_approx(0.5, STEP * 1.5)


func test_charges_for_is_at_least_one() -> void:
	assert_int(SpecialSlot.charges_for(0.0, 0)).is_equal(1)
	assert_int(SpecialSlot.charges_for(0.01, CHARGES_MAX)).is_equal(1)


func test_a_mouse_hold_rides_out_a_bounce() -> void:
	assert_bool(SpecialSlot.still_held(true, false, 0.0, 0.08)).is_true()
	assert_bool(SpecialSlot.still_held(false, true, 0.03, 0.08)).is_true()  # a bounce
	assert_bool(SpecialSlot.still_held(false, true, 0.1, 0.08)).is_false()  # let go
	assert_bool(SpecialSlot.still_held(false, false, 0.0, 0.08)).is_false()  # keys: at once
