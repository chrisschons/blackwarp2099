extends GdUnitTestSuite
## plans/eyeballs.md EY3–EY5 (eye enemies, the death, the boss's retinas).

const EPS: float = 0.0001


func _eye_enemy_def() -> EnemyDef:
	var d: EnemyDef = EnemyDef.new()
	d.eye = EyeDef.new()
	d.rig = PackedScene.new()
	d.hp = 10.0
	d.radius = 20.0
	return d


# EY3

func test_an_enemy_with_an_eye_gets_an_eye_child_and_no_rig() -> void:
	var e: Enemy = auto_free(Enemy.new())
	e.def = _eye_enemy_def()
	add_child(e)
	e.set_physics_process(false)  # (no Combat here: it would look for the player)
	assert_object(e.eye).is_not_null()
	assert_object(e.eye.get_parent()).is_same(e)
	assert_object(e.rig).is_null()
	assert_bool(e.eye.fed).is_true()
	assert_float(e.eye.scale.x).is_equal_approx(20.0 / e.def.eye.radius, EPS)


func test_the_watchers_stare_resets_when_you_leave_its_sight() -> void:
	var s: float = 0.0
	for i: int in 10:
		s = WatcherBrain.stare_step(s, true, 0.1)
	assert_float(s).is_equal_approx(1.0, EPS)
	s = WatcherBrain.stare_step(s, false, 0.1)
	assert_float(s).is_equal(0.0)


# EY4

func test_after_death_the_enemy_is_hidden_and_respawns_as_before() -> void:
	var e: Enemy = auto_free(Enemy.new())
	var d: EnemyDef = _eye_enemy_def()
	d.respawn = 3.0
	e.def = d
	add_child(e)
	e.set_physics_process(false)  # (no Combat here: it would look for the player)
	var old: Eye = e.eye
	e.die()
	assert_bool(e.visible).is_false()
	assert_float(e.dead).is_equal_approx(3.0, EPS)
	assert_object(e.eye).is_null()
	assert_object(old.get_parent()).is_instanceof(EyeDeath)
	e._spawn()
	assert_object(e.eye).is_not_null()
	assert_object(e.eye).is_not_same(old)


func test_eye_death_frees_itself_after_its_total_time() -> void:
	var holder: Node2D = auto_free(Node2D.new())
	add_child(holder)
	var eye: Eye = Eye.new()
	eye.def = EyeDef.new()
	holder.add_child(eye)
	await await_idle_frame()
	var death: EyeDeath = EyeDeath.start(eye, holder)
	var total: float = EyeDeath.total_time(eye.def)
	assert_float(total).is_equal_approx(eye.def.x_time + eye.def.death_shake_time + eye.def.dissolve_time, EPS)
	death._process(total * 0.5)
	assert_bool(death.is_queued_for_deletion()).is_false()
	death._process(total * 0.6)
	assert_bool(death.is_queued_for_deletion()).is_true()


func test_the_death_pose_runs_x_then_shake_then_burn() -> void:
	var d: EyeDef = EyeDef.new()
	var start: Array[float] = EyeDeath.pose(d, 0.0)
	assert_float(start[0]).is_equal(1.0)  # pupils open
	assert_float(start[4]).is_equal(0.0)  # not burning
	var x_in: Array[float] = EyeDeath.pose(d, d.x_time)
	assert_float(x_in[0]).is_equal(0.0)  # pupils shut
	assert_float(x_in[2]).is_equal(1.0)  # X in
	assert_float(x_in[3]).is_equal_approx(1.0, EPS)
	var end: Array[float] = EyeDeath.pose(d, EyeDeath.total_time(d))
	assert_float(end[4]).is_equal(1.0)  # burnt away


# EY5

func test_irises_left_evenly_spaced() -> void:
	var none: PackedFloat32Array = PackedFloat32Array()
	assert_int(Eye.irises_left(1.0, 4, none)).is_equal(4)
	assert_int(Eye.irises_left(0.74, 4, none)).is_equal(3)
	assert_int(Eye.irises_left(0.49, 4, none)).is_equal(2)
	assert_int(Eye.irises_left(0.24, 4, none)).is_equal(1)
	assert_int(Eye.irises_left(0.0, 4, none)).is_equal(0)


func test_irises_left_honours_explicit_thresholds() -> void:
	var th: PackedFloat32Array = PackedFloat32Array([0.9, 0.3])
	assert_int(Eye.irises_left(0.95, 3, th)).is_equal(3)
	assert_int(Eye.irises_left(0.8, 3, th)).is_equal(2)
	assert_int(Eye.irises_left(0.31, 3, th)).is_equal(2)
	assert_int(Eye.irises_left(0.29, 3, th)).is_equal(1)
	assert_int(Eye.irises_left(0.0, 3, th)).is_equal(0)


func test_a_big_hit_across_two_thresholds_pops_two_one_after_the_other() -> void:
	var d: EyeDef = EyeDef.new()
	for i: int in 4:
		var s: EyeIris = EyeIris.new()
		s.at = Vector2.from_angle(TAU * i / 4.0) * 0.4
		d.irises.append(s)
	var eye: Eye = auto_free(Eye.new())
	eye.def = d
	eye.fed = true
	add_child(eye)
	await await_idle_frame()
	assert_int(eye.left()).is_equal(4)
	eye.set_left(Eye.irises_left(0.45, 4, d.thresholds))  # 1.0 → 0.45: two thresholds at once
	eye._step(0.01)
	assert_int(eye.left()).is_equal(3)
	eye._step(d.pop_gap * 0.5)
	assert_int(eye.left()).is_equal(3)
	eye._step(d.pop_gap)
	assert_int(eye.left()).is_equal(2)


func test_spread_homes() -> void:
	assert_vector(Eye.spread_homes(1, 0.4)[0]).is_equal(Vector2.ZERO)
	var h: Array[Vector2] = Eye.spread_homes(3, 0.4)
	for p: Vector2 in h:
		assert_float(p.length()).is_equal_approx(0.4, EPS)


func test_boss_rings_are_even_and_turn() -> void:
	var dirs: Array[Vector2] = EyeBossBrain.ring_dirs(4, 0.0)
	assert_int(dirs.size()).is_equal(4)
	assert_vector(dirs[1]).is_equal_approx(Vector2(0, 1), Vector2(EPS, EPS))
	var turned: Array[Vector2] = EyeBossBrain.ring_dirs(4, PI / 4.0)
	assert_float(turned[0].angle()).is_equal_approx(PI / 4.0, EPS)


func test_boss_attacks_come_faster_with_each_retina_lost() -> void:
	var b: EyeBossBrain = EyeBossBrain.new()
	b.rage = 0.75
	assert_float(b.faster(4.0, 0)).is_equal_approx(4.0, EPS)
	assert_float(b.faster(4.0, 1)).is_equal_approx(3.0, EPS)
	assert_float(b.faster(4.0, 2)).is_less(b.faster(4.0, 1))


# Boss bars

func test_a_boss_bar_shows_within_sight_and_notches_at_retina_thresholds() -> void:
	var e: Enemy = auto_free(Enemy.new())
	var d: EnemyDef = _eye_enemy_def()
	d.boss_bar = true
	d.eye.irises = [EyeIris.new(), EyeIris.new(), EyeIris.new(), EyeIris.new()]
	e.def = d
	add_child(e)
	e.set_physics_process(false)
	assert_bool(e.shows_boss_bar(e.global_position + Vector2(500, 0))).is_true()
	assert_bool(e.shows_boss_bar(e.global_position + Vector2(1500, 0))).is_false()
	e.hp = 5.0  # hurt: shows from further
	assert_bool(e.shows_boss_bar(e.global_position + Vector2(1500, 0))).is_true()
	var notches: PackedFloat32Array = e.boss_notches()
	assert_int(notches.size()).is_equal(3)
	assert_float(notches[0]).is_equal_approx(0.75, EPS)
	d.boss_bar = false
	assert_bool(e.shows_boss_bar(e.global_position)).is_false()


func test_roaming_paths_stay_inside_and_differ() -> void:
	var a: PackedFloat32Array = PackedFloat32Array([0.7, 1.5, 0.9, 1.9, 0.0, 1.0, 2.0, 3.0])
	var b: PackedFloat32Array = PackedFloat32Array([1.0, 1.4, 0.6, 2.0, 2.5, 0.3, 4.0, 1.2])
	var differ: bool = false
	for i: int in 200:
		var t: float = i * 0.37
		assert_float(Eye.roam_at(a, t).length()).is_less_equal(1.0 + EPS)
		if Eye.roam_at(a, t).distance_to(Eye.roam_at(b, t)) > 0.3:
			differ = true
	assert_bool(differ).is_true()
