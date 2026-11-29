extends GdUnitTestSuite
## Tendril hp and the break (TendrilTarget, CoreField.break_offset).

const EPS: float = 0.001


func _square() -> PackedVector2Array:
	return PackedVector2Array([Vector2(-10, -10), Vector2(10, -10), Vector2(10, 10), Vector2(-10, 10)])


func test_reaches_inside_and_near_edge() -> void:
	assert_bool(TendrilTarget.reaches(_square(), Vector2.ZERO, 0.0)).is_true()
	assert_bool(TendrilTarget.reaches(_square(), Vector2(14, 0), 5.0)).is_true()
	assert_bool(TendrilTarget.reaches(_square(), Vector2(16, 0), 5.0)).is_false()


func test_def_has_hp_and_no_touch_damage() -> void:
	var d: EnemyDef = TendrilTarget.def_for(60.0, 120.0)
	assert_float(d.hp).is_equal(60.0)
	assert_float(d.radius).is_equal(120.0)
	assert_float(d.touch_damage).is_equal(0.0)


func test_break_offset_points_away_from_middle() -> void:
	var def: InkTendrilDef = InkTendrilDef.new()
	var o: Vector2 = CoreField.break_offset(Vector2(100, 50), Vector2(0, 50), 0.5, def)
	assert_float(o.y).is_equal_approx(0.0, EPS)
	assert_float(o.x).is_greater(0.0)
	var left: Vector2 = CoreField.break_offset(Vector2(-100, 50), Vector2(0, 50), 0.5, def)
	assert_float(left.x).is_less(0.0)


func test_break_offset_starts_at_zero_and_stops_at_break_time() -> void:
	var def: InkTendrilDef = InkTendrilDef.new()
	var p: Vector2 = Vector2(300, 0)
	assert_float(CoreField.break_offset(p, Vector2.ZERO, 0.0, def).length()).is_equal_approx(0.0, EPS)
	var end: Vector2 = CoreField.break_offset(p, Vector2.ZERO, def.break_time, def)
	var later: Vector2 = CoreField.break_offset(p, Vector2.ZERO, def.break_time * 3.0, def)
	assert_float(later.distance_to(end)).is_equal_approx(0.0, EPS)
	assert_float(end.length()).is_equal_approx(def.break_speed * def.break_time * 0.7, 0.01)


func test_waves_grow_as_hp_drops() -> void:
	assert_float(TendrilBrain.mult_for(1.0, 2.0)).is_equal_approx(1.0, EPS)
	assert_float(TendrilBrain.mult_for(0.5, 2.0)).is_equal_approx(1.5, EPS)
	assert_float(TendrilBrain.mult_for(0.0, 2.0)).is_equal_approx(2.0, EPS)
	assert_float(TendrilBrain.mult_for(-1.0, 3.0)).is_equal_approx(3.0, EPS)


func test_tendril_def_carries_the_waves() -> void:
	var def: InkTendrilDef = InkTendrilDef.new()
	assert_object(def.waves).is_not_null()
	assert_object(def.waves.pack_of).is_not_null()
	assert_object(def.waves.swarm_of).is_not_null()
	assert_object(TendrilTarget.def_for(60.0, 100.0, def.waves).brain).is_same(def.waves)
