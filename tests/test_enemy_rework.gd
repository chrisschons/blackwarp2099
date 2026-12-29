extends GdUnitTestSuite
## The enemies changed after Chris's notes of 2026-12-29 (NOTES.md): the rules of each. How they look and
## feel is Chris's to judge.

const DIR: String = "res://content/enemies/"


## One of them in a real room, with the player `off` from it, standing still.
func _face(id: String, off: Vector2, y: float = 0.35) -> Enemy:
	var room: Area = (load("res://areas/dungeon/arena.tscn") as PackedScene).instantiate()
	auto_free(room)
	add_child(room)
	Combat.current.player.set_physics_process(false)
	var e: Enemy = _add(load(DIR + id + ".tres"), room.size * Vector2(0.5, y), room)
	Combat.current.player.position = e.position + off
	return e


func _add(def: EnemyDef, at: Vector2, room: Node) -> Enemy:
	var e: Enemy = Enemy.new()
	e.def = def
	e.respawns = false
	e.position = at
	room.add_child(e)
	e.set_physics_process(false)
	return e


func _run(e: Enemy, secs: float) -> void:
	for i: int in int(secs * 120.0):
		if is_instance_valid(e) and e.alive():
			e._physics_process(1.0 / 120.0)


## Runs it until `done` (at most `most` s of its time). True if that came.
func _until(e: Enemy, done: Callable, most: float = 12.0) -> bool:
	for i: int in int(most * 120.0):
		if done.call():
			return true
		if not is_instance_valid(e) or not e.alive():
			return false
		e._physics_process(1.0 / 120.0)
	return false


# ---------------- shared ----------------

func test_webs_stack_and_wear_off() -> void:
	var w: PlayerWebs = auto_free(PlayerWebs.new())
	w.add(1.0)
	var one: float = w.speed()
	w.add(2.0)
	assert_float(one).is_less(1.0)
	assert_float(w.speed()).is_less(one)
	w.hold("a", 0.5)
	w.hold("a", 0.5)  # the same web again isn't another
	assert_int(w.count()).is_equal(3)
	w.step(1.5)
	assert_int(w.count()).is_equal(1)
	assert_float(PlayerWebs.speed_under(50)).is_equal(PlayerWebs.LEAST)


func test_a_cocoon_holds_you_and_not_twice_in_a_row() -> void:
	var w: PlayerWebs = auto_free(PlayerWebs.new())
	assert_bool(w.cocoon(1.0)).is_true()
	assert_float(w.speed()).is_equal(0.0)
	w.step(1.1)
	assert_float(w.speed()).is_equal(1.0)
	assert_bool(w.cocoon(1.0)).is_false()
	w.step(PlayerWebs.LOOSE + 0.1)
	assert_bool(w.cocoon(1.0)).is_true()


func test_turning_is_instant_and_what_it_carries_follows() -> void:
	var e: Enemy = auto_free(Enemy.new())
	FoeKit.turn_to(e, 1.0, 0.01)
	FoeKit.turn_to(e, -1.0, 0.01)
	assert_float(e.state.side).is_equal(-1.0)
	assert_float(FoeKit.trailing(e)).is_greater(0.8)
	for i: int in 240:
		FoeKit.turn_to(e, -1.0, 1.0 / 120.0)
	assert_float(FoeKit.trailing(e)).is_equal_approx(-1.0, 0.02)
	assert_float(FoeKit.trailing(e, 1.0)).is_equal_approx(-1.0, 0.03)


func test_a_whip_goes_past_its_end_and_comes_back() -> void:
	assert_float(FoeArm.whip_curve(0.0)).is_equal(0.0)
	assert_float(FoeArm.whip_curve(1.0)).is_greater(1.1)
	assert_float(FoeArm.whip_curve(2.0)).is_less(1.0)
	assert_float(FoeArm.whip_curve(0.05)).is_less(0.02)  # (it eases in)


# ---------------- regular ones ----------------

func test_a_weavers_web_slows_you() -> void:
	var e: Enemy = _face("weaver", Vector2(-220, 0))
	var p: Player = Combat.current.player
	assert_bool(_until(e, func() -> bool: return p.webs.speed() < 1.0)).is_true()


func test_a_splitters_last_pieces_come_after_you() -> void:
	var e: Enemy = _face("splitter-small", Vector2(-300, 0))
	assert_bool(e.def.brain is SplitterShardBrain).is_true()
	_run(e, 0.4)
	assert_bool(e.alive()).is_true()
	assert_bool(_until(e, func() -> bool: return not e.alive())).is_true()
	assert_float(e.position.distance_to(Combat.current.player.position)).is_less(120.0)


func test_geminis_spread_far_apart_on_a_big_spin() -> void:
	var e: Enemy = _face("gemini", Vector2(-220, 0))
	assert_bool(_until(e, func() -> bool: return e.parts.size() > 0 and e.parts[0].distance_to(e.position) > 450.0, 30.0)).is_true()


func test_a_mortar_stays_where_it_stands() -> void:
	var e: Enemy = _face("mortar", Vector2(-300, 0))
	_run(e, 3.0)
	var at: Vector2 = e.position
	_run(e, 4.0)
	assert_vector(e.position).is_equal_approx(at, Vector2.ONE * 3.0)


func test_a_hive_lets_out_a_swarm() -> void:
	var e: Enemy = _face("hive", Vector2(-300, 0))
	_run(e, 9.0)
	await get_tree().process_frame  # (they join after the step)
	assert_int(Combat.current.enemies.size()).is_greater_equal(12)


func test_walkers_lift_one_leg_a_side_at_a_time() -> void:
	for id: String in ["strider", "calliope"]:
		var e: Enemy = _face(id, Vector2(-1100, 0))
		var b: StriderBrain = e.def.brain
		var most: int = 0
		var steps: int = 0
		for i: int in 1200:
			e._physics_process(1.0 / 120.0)
			var up: Dictionary = {}
			var n: int = 0
			for k: int in (e.state.get("feet", []) as Array).size():
				if e.state.feet[k].t < 1.0:
					n += 1
					up[b._group(k)] = int(up.get(b._group(k), 0)) + 1
			steps += n
			for g: int in up:
				most = maxi(most, up[g])
			assert_int(n).is_less_equal(b.step_groups)
		assert_int(most).override_failure_message(id).is_equal(1)
		assert_int(steps).is_greater(100)
		e.get_parent().free()


func test_the_new_turrets_fire_bursts() -> void:
	for id: String in ["turret-gun", "turret-heavy"]:
		var b: TurretBrain = (load(DIR + id + ".tres") as EnemyDef).brain
		assert_int(b.burst).is_greater(2)
	assert_int(((load(DIR + "turret-gun.tres") as EnemyDef).brain as TurretBrain).burst).is_greater(
		((load(DIR + "turret-heavy.tres") as EnemyDef).brain as TurretBrain).burst * 2)
