extends GdUnitTestSuite
## The kit's maths (T2): relic stacking (linear and diminishing), per-copy growth, the proc ratio,
## no proc chains (and Surge lifting it), stat relics adding up, bleed while moving.


func _relic(chance: float = 0.0, stack_chance: float = 0.0, stack_damage: float = 0.0,
		stack_count: int = 0, mode: RelicDef.StackMode = RelicDef.StackMode.LINEAR) -> RelicDef:
	var r: RelicDef = RelicDef.new()
	r.chance = chance
	r.stack_chance = stack_chance
	r.stack_damage = stack_damage
	r.stack_count = stack_count
	r.stack_mode = mode
	return r


func test_copies_linear() -> void:
	assert_float(RelicDef.copies(1, RelicDef.StackMode.LINEAR)).is_equal(1.0)
	assert_float(RelicDef.copies(3, RelicDef.StackMode.LINEAR)).is_equal(3.0)


func test_copies_diminishing() -> void:  # each extra copy worth a quarter less than the last
	assert_float(RelicDef.copies(1, RelicDef.StackMode.DIMINISHING)).is_equal_approx(1.0, 0.0001)
	assert_float(RelicDef.copies(2, RelicDef.StackMode.DIMINISHING)).is_equal_approx(1.75, 0.0001)
	assert_float(RelicDef.copies(3, RelicDef.StackMode.DIMINISHING)).is_equal_approx(2.3125, 0.0001)


func test_per_copy_growth() -> void:
	var r: RelicDef = _relic(0.0, 0.0, 0.5, 2)
	assert_float(r.damage_multiplier(1)).is_equal(1.0)  # one copy: as is
	assert_float(r.damage_multiplier(3)).is_equal(2.0)  # two extra × 0.5
	assert_int(r.count_bonus(1)).is_equal(0)
	assert_int(r.count_bonus(3)).is_equal(4)
	var d: RelicDef = _relic(0.0, 0.0, 0.5, 0, RelicDef.StackMode.DIMINISHING)
	assert_float(d.damage_multiplier(3)).is_equal_approx(1.875, 0.0001)  # 0.5 × copies(2) = 0.5 × 1.75


func test_trigger_chance_scales_with_proc() -> void:
	var bees: RelicDef = _relic(0.12, 0.06)
	assert_float(RelicRunner.trigger_chance(bees, 1, 1.0)).is_equal_approx(0.12, 0.0001)
	assert_float(RelicRunner.trigger_chance(bees, 1, 0.2)).is_equal_approx(0.024, 0.0001)  # a Spread hit
	assert_float(RelicRunner.trigger_chance(bees, 2, 1.0)).is_equal_approx(0.18, 0.0001)  # + a copy
	assert_float(RelicRunner.trigger_chance(bees, 1, 1.5 * 10.0)).is_equal(1.0)  # never past certain


func test_proc_ratio_seeded() -> void:
	# A Spread hit (proc 0.2) sets a relic off about a fifth as often as a proc-1 hit, same seed.
	var r: RelicDef = _relic(0.3)
	var rolls: int = 20000
	var counts: Array[int] = []
	for proc: float in [1.0, 0.2]:
		seed(12345)
		var n: int = 0
		for i: int in rolls:
			if randf() <= RelicRunner.trigger_chance(r, 1, proc):
				n += 1
		counts.append(n)
	assert_float(float(counts[1]) / counts[0]).is_equal_approx(0.2, 0.02)


func test_no_proc_chains() -> void:
	var weapon_hit: HitSource = HitSource.new()
	var relic_hit: HitSource = HitSource.new()
	relic_hit.from_relic = true
	assert_bool(RelicRunner.can_trigger(weapon_hit, {}, false)).is_true()
	assert_bool(RelicRunner.can_trigger(null, {}, false)).is_true()
	assert_bool(RelicRunner.can_trigger(relic_hit, {}, false)).is_false()  # no chains
	assert_bool(RelicRunner.can_trigger(relic_hit, {}, true)).is_true()  # Surge lifts it
	assert_bool(RelicRunner.can_trigger(weapon_hit, { "status": true }, true)).is_false()  # status damage never


func test_stat_relics_add_up() -> void:
	var carried: Dictionary = { &"mug": 1, &"plating": 2, &"gauge": 1, &"capacitor": 1, &"dice": 1 }
	assert_float(RelicDef.sum_stat(carried, &"fire_rate")).is_equal_approx(0.1, 0.0001)
	assert_float(RelicDef.sum_stat(carried, &"damage")).is_equal_approx(0.16, 0.0001)
	assert_float(RelicDef.sum_stat(carried, &"bullet_speed")).is_equal_approx(0.12, 0.0001)
	assert_float(RelicDef.sum_stat(carried, &"charge_speed")).is_equal_approx(0.15, 0.0001)
	assert_float(RelicDef.sum_stat(carried, &"move_speed")).is_equal_approx(0.06, 0.0001)
	assert_float(RelicDef.sum_stat({}, &"damage")).is_equal(0.0)


func test_bleed_while_moving() -> void:
	var bleed: StatusDef = StatusDef.find(&"bleed")
	assert_object(bleed).is_not_null()
	assert_float(bleed.tick_damage(1, 0.0)).is_equal_approx(0.15, 0.0001)  # 0.6/s, a quarter-second tick
	assert_float(bleed.tick_damage(1, 100.0)).is_equal_approx(0.45, 0.0001)  # ×3 while moving
	assert_float(bleed.tick_damage(3, 100.0)).is_equal_approx(1.35, 0.0001)  # stacks
	assert_float(bleed.tick_damage(1, 30.0)).is_equal_approx(0.15, 0.0001)  # slower than 40: still


func test_poison_does_not_care_about_moving() -> void:
	var poison: StatusDef = StatusDef.find(&"poison")
	assert_float(poison.tick_damage(2, 0.0)).is_equal(poison.tick_damage(2, 500.0))
