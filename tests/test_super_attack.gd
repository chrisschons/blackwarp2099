extends GdUnitTestSuite
## Super attacks (plans/super-attacks.md): which super a loadout makes, the charge limit that follows
## the copies held, where bombs drop from, and the two attacks in a room.

const F: Dictionary = WeaponDef.Family


func _w(id: String) -> WeaponDef:
	return load("res://content/weapons/%s.tres" % id)


func _make(ids: Array[String], copies: Array[int]) -> SuperRecipe:
	var ws: Array[WeaponDef] = []
	for id: String in ids:
		ws.append(_w(id))
	return SuperRecipe.of(ws, copies)


func after_test() -> void:
	Run.end()


# ---------------- the recipe ----------------

func test_every_special_has_a_family() -> void:
	for f: String in DirAccess.get_files_at("res://content/weapons"):
		if not f.ends_with(".tres"):
			continue
		var w: WeaponDef = load("res://content/weapons/" + f)
		assert_bool(w.family != F.NONE).override_failure_message(f).is_equal(w.slot == WeaponDef.Slot.SPECIAL)


func test_two_bombs_and_a_drill() -> void:
	var r: SuperRecipe = _make(["bomb", "bomb_ink", "drill_launcher"], [1, 1, 1])
	assert_int(r.base).is_equal(F.BOMB)
	assert_int(r.size).is_equal(2)
	assert_bool(r.has_layer(F.DRILL)).is_true()
	assert_int(r.level).is_equal(3)
	assert_str(r.title()).is_equal("Carpet bombing + drills")


func test_two_drills_and_a_bomb() -> void:
	var r: SuperRecipe = _make(["bomb", "drill_launcher"], [1, 2])  # copies count, not slots
	assert_int(r.base).is_equal(F.DRILL)
	assert_int(r.size).is_equal(2)
	assert_str(r.title()).is_equal("Twin drills + bombs")


func test_a_tie_goes_to_the_first_picked_up() -> void:
	assert_int(_make(["bomb", "drillspears"], [1, 1]).base).is_equal(F.BOMB)
	assert_int(_make(["drillspears", "bomb"], [1, 1]).base).is_equal(F.DRILL)


func test_chris_example_counts_as_four_bombs() -> void:
	var r: SuperRecipe = _make(["bomb", "bomb_ink", "drill_launcher"], [2, 2, 1])
	assert_int(r.level).is_equal(5)
	assert_int(SuperRecipe.size_for((r.kinds[F.BOMB] as Array).size())).is_equal(3)
	assert_int(r.size).is_equal(SuperRecipe.SIZE_BUILT)
	assert_array(r.kinds[F.BOMB]).is_equal([_w("bomb"), _w("bomb_ink"), _w("bomb"), _w("bomb_ink")])


func test_bigger_stacks_take_more_turns() -> void:
	var r: SuperRecipe = _make(["bomb", "bomb_ink"], [3, 1])
	assert_array(r.kinds[F.BOMB]).is_equal([_w("bomb"), _w("bomb_ink"), _w("bomb"), _w("bomb")])


func test_sizes() -> void:
	assert_array([1, 2, 3, 4, 9].map(func(n: int) -> int: return SuperRecipe.size_for(n))).is_equal([1, 2, 2, 3, 3])


func test_with_no_bomb_or_drill_its_the_crystal_barrage() -> void:
	for held: Array in [[["shards"], [1], 1], [["shards", "tentacles"], [2, 1], 3], [[], [], 0]]:
		var ids: Array[String] = []
		var copies: Array[int] = []
		ids.assign(held[0])
		copies.assign(held[1])
		var r: SuperRecipe = _make(ids, copies)
		assert_str(r.title()).is_equal("Crystal barrage")
		assert_int(r.level).is_equal(held[2])
		assert_float(r.power()).is_greater_equal(Tune.super_damage)


func test_crystals_grow_and_last_longer_with_the_level_up_to_a_limit() -> void:
	var one: ProjectileDef = SuperAttack.crystal_def(1, 1.0)
	var five: ProjectileDef = SuperAttack.crystal_def(5, 1.0)
	assert_float(one.radius).is_equal(Tune.super_crystal_radius)
	assert_float(five.radius).is_greater(one.radius)
	assert_float(five.life).is_greater(one.life)
	assert_float(one.speed * one.life).is_less(260.0)  # short: only what's near you
	assert_float(SuperAttack.crystal_def(50, 1.0).radius).is_equal(SuperAttack.crystal_def(Tune.super_crystal_level_max, 1.0).radius)


func test_other_types_count_for_power() -> void:
	var r: SuperRecipe = _make(["shards", "bomb"], [3, 1])
	assert_int(r.base).is_equal(F.BOMB)
	assert_int(r.level).is_equal(4)
	assert_float(r.power()).is_equal_approx(Tune.super_damage * (1.0 + 3.0 * Tune.super_damage_per_level), 0.0001)


# ---------------- the charge limit ----------------

func test_charge_starts_at_three_and_grows_at_3_6_and_9_summons() -> void:
	var steps: Array[int] = [3, 6, 9]
	assert_int(Tune.charge_base).is_equal(3)
	assert_array(Tune.charge_steps).is_equal(steps)
	assert_array([0, 1, 2, 3, 5, 6, 8, 9, 20].map(func(n: int) -> int: return SpecialSlot.limit_for(n, 3, steps))) \
		.is_equal([3, 3, 3, 4, 4, 5, 5, 6, 6])
	assert_int(SpecialSlot.limit_for(20, 6, steps)).is_equal(SpecialSlot.RING_ORBS)
	assert_array([1, 3, 8, 9].map(func(n: int) -> int: return SpecialSlot.next_step(n, steps))).is_equal([3, 6, 9, 0])
	for level: int in range(1, 8):  # a full charge at level n is n charges
		assert_int(SpecialSlot.charges_for(SpecialSlot.strength(1.0, level), 7)).is_equal(level)


# ---------------- where bombs drop from ----------------

func test_drop_point_open_sky_and_under_a_ceiling() -> void:
	var open: Callable = func(_p: Vector2) -> bool: return false
	assert_vector(SuperAttack.drop_point(Vector2(0, 300), Vector2.DOWN, 160.0, open)).is_equal(Vector2(0, 140))
	var ceiling: Callable = func(p: Vector2) -> bool: return p.y < 200.0
	var at: Vector2 = SuperAttack.drop_point(Vector2(0, 300), Vector2.DOWN, 280.0, ceiling)
	assert_bool(ceiling.call(at)).is_false()
	assert_float(at.y).is_between(200.0, 216.0)


func test_drop_point_with_the_row_in_the_ground() -> void:
	var hill: Callable = func(p: Vector2) -> bool: return p.y > 250.0
	assert_vector(SuperAttack.drop_point(Vector2(0, 300), Vector2.DOWN, 280.0, hill)).is_equal(Vector2(0, 20))
	var wall: Callable = func(_p: Vector2) -> bool: return true
	assert_vector(SuperAttack.drop_point(Vector2(0, 300), Vector2.DOWN, 280.0, wall)).is_equal(Vector2.INF)


func test_bomb_def_drills_in_and_leaves_the_file_alone() -> void:
	var w: WeaponDef = _w("bomb_hole")
	var before: float = w.on_fire[0].blast_damage
	var pop: float = w.on_fire[0].on_blow.pop_damage
	var d: ProjectileDef = SuperAttack.bomb_def(w, 2.0, true)
	assert_float(d.blast_damage).is_equal(before * 2.0)
	assert_float(d.on_blow.pop_damage).is_equal(pop * 2.0)
	assert_float(d.stick_time).is_greater(0.0)
	assert_float(w.on_fire[0].blast_damage).is_equal(before)
	assert_float(w.on_fire[0].on_blow.pop_damage).is_equal(pop)
	assert_float(w.on_fire[0].stick_time).is_equal(0.0)


# ---------------- in a room ----------------

func _room(ids: Array[String]) -> GdUnitSceneRunner:
	var specials: Array[WeaponDef] = []
	for id: String in ids:
		specials.append(_w(id))
	Run.begin([_w("crystals")] as Array[WeaponDef], specials)
	var runner: GdUnitSceneRunner = scene_runner("res://tests/scenes/test_area.tscn")
	await runner.simulate_frames(5, 16)
	return runner


func test_firing_hurts_empties_the_meter_and_ends() -> void:
	for ids: Array in [["bomb", "bomb_ink", "drill_launcher"], ["drill_launcher", "drillspears", "bomb"]]:
		var typed: Array[String] = []
		typed.assign(ids)
		var runner: GdUnitSceneRunner = await _room(typed)
		var combat: Combat = Combat.current
		for x: float in [-150.0, 0.0, 150.0]:  # something at your height to hit, not left to who wanders by
			var dummy: Enemy = Enemy.new()
			dummy.def = load("res://content/enemies/dummy.tres")
			dummy.position = combat.player.position + Vector2(x, 0)
			combat.get_parent().add_child(dummy)
		var total: Array[float] = [0.0]
		var supers: Array[int] = [0]
		var on_hit: Callable = func(s: HitSource, _e: Enemy, info: Dictionary) -> void:
			if s != null and s.from_super:
				total[0] += info.damage
				supers[0] += 1
		Events.hit.connect(on_hit)
		Run.surge = 1.0
		combat.surge.fire()
		assert_float(Run.surge).is_equal(0.0)
		assert_bool(Run.surging).is_false()
		assert_bool(combat.surge._super.busy()).is_true()
		await runner.simulate_frames(420, 16)
		Events.hit.disconnect(on_hit)
		assert_float(total[0]).override_failure_message("%s did nothing" % [ids]).is_greater(0.0)
		assert_bool(combat.surge._super.busy()).is_false()
		print("%s: %.0f damage in %d hits" % [ids, total[0], supers[0]])


func test_a_supers_own_hits_dont_fill_the_meter() -> void:
	await _room(["bomb"])
	var combat: Combat = Combat.current
	var e: Enemy = combat.enemies[0]
	e.position = combat.player.position + Vector2(30, 0)
	var s: HitSource = HitSource.of_weapon(_w("bomb"))
	s.from_super = true
	Run.surge = 0.0
	Events.hit.emit(s, e, { "damage": 1.0, "status": false })
	Events.kill.emit(s, e)
	assert_float(Run.surge).is_equal(0.0)
	Events.kill.emit(HitSource.of_weapon(_w("bomb")), e)
	assert_float(Run.surge).is_equal_approx(Tune.surge_fill_kill, 0.0001)


func test_the_barrage_hits_near_you_breaks_shields_and_is_never_surge() -> void:
	var runner: GdUnitSceneRunner = await _room(["shards"])
	var combat: Combat = Combat.current
	for e: Enemy in combat.enemies.duplicate():
		e.queue_free()
	await runner.simulate_frames(2, 16)
	var made: Array[Enemy] = []
	for at: Vector2 in [Vector2(90, -60), Vector2(600, 0)]:
		var e: Enemy = Enemy.new()
		e.def = load("res://content/enemies/husk.tres")
		e.position = combat.player.position + at
		combat.get_parent().add_child(e)
		e.set_physics_process(false)
		made.append(e)
	Run.surge = 1.0
	combat.surge.fire()
	assert_bool(Run.surging).is_false()
	await runner.simulate_frames(60, 16)
	assert_bool(made[0].state.get("broken", false)).is_true()
	assert_bool(made[1].state.get("broken", false)).is_false()
	assert_bool(combat.surge._super.busy()).is_false()


func test_surge_comes_back_as_a_pickup_with_its_switch() -> void:
	await _room(["shards"])
	Tune.surge_pickup = true
	Combat.current.surge.collect()
	Tune.surge_pickup = false
	assert_bool(Run.surging).is_true()


func test_the_star_pickup_fills_the_meter() -> void:
	await _room(["bomb"])
	Run.surge = 0.0
	Combat.current.surge.collect()
	assert_float(Run.surge).is_equal(1.0)
	assert_bool(Run.surging).is_false()


func test_swapping_forgets_the_old_specials_state() -> void:
	var runner: GdUnitSceneRunner = await _room(["drill_launcher", "bomb"])
	var slot: SpecialSlot = Combat.current.player.special
	slot._release(_w("drill_launcher"), 1.0, true)
	assert_bool(slot._states.has(_w("drill_launcher"))).is_true()
	Run.replace(_w("drill_launcher"), _w("bomb_ink"), 1)
	await runner.simulate_frames(3, 16)
	assert_bool(slot._states.has(_w("drill_launcher"))).is_false()
	assert_bool(slot._cool.has(_w("drill_launcher"))).is_false()


func test_only_some_ink_bombs_leave_a_cloud() -> void:
	var ink: ProjectileDef = SuperAttack.bomb_def(_w("bomb_ink"), 1.0, false)
	assert_bool(SuperAttack.leaves_cloud(ink)).is_true()
	assert_bool(SuperAttack.leaves_cloud(SuperAttack.bomb_def(_w("bomb"), 1.0, false))).is_false()
	var plain: ProjectileDef = ink.duplicate()
	var clouds: int = 0
	for i: int in 14:
		if SuperAttack.nth_def(ink, plain, i) == ink:
			clouds += 1
	assert_int(clouds).is_equal(3)


func test_an_ink_run_stays_readable() -> void:
	var runner: GdUnitSceneRunner = await _room(["bomb_ink"])
	Run.surge = 1.0
	Combat.current.surge.fire()
	var most: int = 0
	for i: int in 30:
		await runner.simulate_frames(5, 16)
		most = maxi(most, Combat.current.zones._list.filter(
			func(z: Dictionary) -> bool: return z.kind == &"ink").size())
	assert_int(most).is_between(1, 2)


func test_the_replace_screen_names_the_super_you_would_have() -> void:
	Run.begin([_w("crystals")] as Array[WeaponDef],
		[_w("bomb"), _w("drill_launcher"), _w("shards")] as Array[WeaponDef])
	assert_str(SwapScreen.super_after(_w("shards"), _w("bomb_ink"), 1)).is_equal("Carpet bombing + drills")
	assert_str(SwapScreen.super_after(_w("bomb"), _w("drillspears"), 1)).is_equal("Twin drills")
	Run.begin([_w("crystals")] as Array[WeaponDef], [_w("bomb"), _w("shards"), _w("quake")] as Array[WeaponDef])
	assert_str(SwapScreen.super_after(_w("bomb"), _w("tentacles"), 1)).is_equal("Crystal barrage")
