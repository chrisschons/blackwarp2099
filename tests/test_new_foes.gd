extends GdUnitTestSuite
## The regular enemies added 2026-12-29: each attack lands, and the rules of each. Their looks and how hard
## they are, are Chris's to judge.

const DIR: String = "res://content/enemies/"


## One of them in a real room, with the player `off` from it.
func _face(id: String, off: Vector2) -> Enemy:
	var room: Area = (load("res://areas/dungeon/arena.tscn") as PackedScene).instantiate()
	auto_free(room)
	add_child(room)
	var e: Enemy = _add(id, room.size * Vector2(0.5, 0.35), room)
	Combat.current.player.set_physics_process(false)
	Combat.current.player.position = e.position + off
	return e


func _add(id: String, at: Vector2, room: Node) -> Enemy:
	var e: Enemy = Enemy.new()
	e.def = load(DIR + id + ".tres")
	e.respawns = false
	e.position = at
	room.add_child(e)
	e.set_physics_process(false)
	return e


## Runs it until `done` (at most 12 s of its time), its shots too. True if that came.
func _until(e: Enemy, done: Callable) -> bool:
	for i: int in 1440:
		if done.call():
			return true
		if not is_instance_valid(e) or not e.alive():
			return false
		e._physics_process(1.0 / 120.0)
	return false


func test_each_attack_lands_on_someone_who_stays_put() -> void:
	for id: String in ["lasher", "delver", "firewheel", "forge", "reaper", "calliope", "tumbler"]:
		var e: Enemy = _face(id, Vector2(-220, 0))
		var p: Player = Combat.current.player
		assert_bool(_until(e, func() -> bool: return p.hurt > 0.0)).override_failure_message(id).is_true()
		e.get_parent().free()


func test_a_tumbler_leaps_to_where_you_are() -> void:
	var at: Vector2 = Vector2.ZERO
	var v: Vector2 = TumblerBrain.leap(Vector2(300, -200), 0.6, 1300.0)
	for i: int in 600:
		v.y += 1300.0 * 0.001
		at += v * 0.001
	assert_vector(at).is_equal_approx(Vector2(300, -200), Vector2.ONE * 2.0)
	var e: Enemy = _face("tumbler", Vector2(0, -60))
	assert_bool(_until(e, func() -> bool: return e.state.has("at") and not e.state.air)).is_true()
	assert_bool(_until(e, func() -> bool: return e.state.air)).is_true()
	assert_bool(_until(e, func() -> bool: return not e.state.air)).is_true()  # lands and rolls on
	assert_float(e.state.rush).is_greater(0.0)


func test_a_squib_goes_off_on_you_and_dies() -> void:
	var e: Enemy = _face("squib", Vector2(-300, 0))
	var room: Node = e.get_parent()
	assert_bool(_until(e, func() -> bool: return not e.alive())).is_true()
	await get_tree().process_frame
	for b: Node in room.get_children():
		if b is FoeBlast:
			b._physics_process(1.0 / 120.0)
	assert_float(Combat.current.player.hurt).is_greater(0.0)


func test_a_squib_shot_down_hurts_the_others_not_you() -> void:
	var e: Enemy = _face("squib", Vector2(-60, 0))
	var near: Enemy = _add("lasher", e.position + Vector2(60, 0), e.get_parent())
	var far: Enemy = _add("lasher", e.position + Vector2(600, 0), e.get_parent())
	Combat.current.damage_enemy(e, 999.0, Vector2.RIGHT, 0.0)
	await get_tree().process_frame
	for b: Node in near.get_parent().get_children():
		if b is FoeBlast:
			b._physics_process(1.0 / 120.0)
	assert_float(near.hp).is_less(near.max_hp)
	assert_float(far.hp).is_equal(far.max_hp)
	assert_float(Combat.current.player.hurt).is_equal(0.0)


func test_a_delver_comes_up_out_of_the_ground_near_you() -> void:
	var e: Enemy = _face("delver", Vector2(-220, 0))
	assert_bool(_until(e, func() -> bool: return e.state.has("spots"))).is_true()
	var b: DelverBrain = e.def.brain
	for s: Dictionary in e.state.spots:
		assert_float(absf((s.n as Vector2).angle_to(s.dir))).is_less_equal(b.lean + 0.01)
		assert_float((s.at as Vector2).distance_to(Combat.current.player.position)).is_less(b.reach + b.gap * b.arms)
	assert_float(b.shown(b.out)).is_equal(1.0)
	assert_float(b.shown(b.out + b.hold + b.back)).is_equal(0.0)


func test_a_firewheel_turns_two_full_times() -> void:
	var b: FirewheelBrain = (load(DIR + "firewheel.tres") as EnemyDef).brain
	assert_float(b.turns).is_equal(2.0)
	assert_float(FirewheelBrain.spun(0.0)).is_equal(0.0)
	assert_float(FirewheelBrain.spun(1.0)).is_equal_approx(1.0, 0.001)


func test_a_forges_beam_is_wide_and_stops_at_terrain() -> void:
	var far: PackedFloat32Array = [900.0, 900.0, 200.0]
	assert_bool(ForgeBrain.in_beam(Vector2(500, 0), 0.0, 85.0, far, 5.0)).is_true()
	assert_bool(ForgeBrain.in_beam(Vector2(500, -80), 0.0, 85.0, far, 5.0)).is_true()
	assert_bool(ForgeBrain.in_beam(Vector2(500, 80), 0.0, 85.0, far, 5.0)).is_false()  # behind terrain
	assert_bool(ForgeBrain.in_beam(Vector2(500, 120), 0.0, 85.0, far, 5.0)).is_false()
	assert_bool(ForgeBrain.in_beam(Vector2(-50, 0), 0.0, 85.0, far, 5.0)).is_false()


func test_a_calliopes_next_volley_fills_the_gaps() -> void:
	var b: CalliopeBrain = (load(DIR + "calliope.tres") as EnemyDef).brain
	assert_float(b.beam_angle(2, 0, 0.0)).is_equal_approx(0.0, 0.001)
	assert_float(b.beam_angle(2, 1, 0.0)).is_equal_approx(b.apart * 0.5, 0.001)
	assert_float(b.beam_angle(2, 2, 0.0)).is_equal_approx(0.0, 0.001)


func test_the_new_walkers_fall_when_their_joints_are_hit() -> void:
	for id: String in ["reaper", "calliope"]:
		var e: Enemy = _face(id, Vector2(-300, 0))
		assert_bool(_until(e, func() -> bool: return e.tell > 0.5)).override_failure_message(id).is_true()
		await get_tree().process_frame
		var joints: Array = e.state.joints
		assert_int(joints.size()).is_equal((e.def.brain as StriderBrain).leg_x.size())
		Combat.current.damage_enemy(joints[0], e.max_hp * 0.2, Vector2.RIGHT, 0.0)
		assert_float(e.state.stun).is_greater(0.0)
		e._physics_process(1.0 / 120.0)
		assert_float(e.tell).override_failure_message(id).is_equal(0.0)  # and it stops what it was doing
		assert_bool(e.state.has("volley")).is_false()
		e.get_parent().free()


func test_the_test_scene_steps_through_the_newest() -> void:
	var t: EnemyTest = auto_free((load("res://tools/enemy_test/enemy_test.tscn") as PackedScene).instantiate())
	add_child(t)
	var seen: Array[String] = []
	var i: int = 0
	for k: int in EnemyTest.NEWEST.size():
		i = t.newest_after(i)
		seen.append(t._id(i))
	assert_array(seen).is_equal(EnemyTest.NEWEST)
	assert_str(t._id(t.newest_after(i))).is_equal(EnemyTest.NEWEST[0])
	EnemyTest._last = 0
	Run.end()
