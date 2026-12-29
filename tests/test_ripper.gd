extends GdUnitTestSuite
## The Ripper (behaviours/specials/ripper.gd) and the tears it leaves (game/rip_tear.gd).

var _runner: GdUnitSceneRunner


func _w(id: String) -> WeaponDef:
	return load("res://content/weapons/%s.tres" % id)


func after_test() -> void:
	Run.end()


## The test area with only the Ripper held and `at` (from the player) as its only enemies.
func _room(at: Array[Vector2], enemy: String = "dummy") -> Array[Enemy]:
	Run.begin([_w("crystals")] as Array[WeaponDef], [_w("ripper")] as Array[WeaponDef])
	_runner = scene_runner("res://tests/scenes/test_area.tscn")
	await _runner.simulate_frames(3, 16)
	var combat: Combat = Combat.current
	for e: Enemy in combat.enemies.duplicate():
		e.queue_free()
	await _runner.simulate_frames(2, 16)
	var out: Array[Enemy] = []
	for q: Vector2 in at:
		var e: Enemy = Enemy.new()
		e.def = load("res://content/enemies/%s.tres" % enemy)
		e.position = combat.player.position + q
		combat.get_parent().add_child(e)
		e.set_physics_process(false)
		e.hp = 1000.0
		out.append(e)
	return out


func _tears() -> Array[Node]:
	return get_tree().get_nodes_in_group(RipTear.GROUP).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())


func test_claw_marks_lie_side_by_side_then_cross() -> void:
	var m: Array[Transform2D] = []
	for k: int in 6:
		m.append(RipperBehaviour.mark(k, 0.0, 24.0))
	assert_vector(m[0].origin).is_equal(Vector2.ZERO)
	for k: int in [1, 2]:
		assert_float(m[k].get_rotation()).is_equal_approx(m[0].get_rotation(), 0.0001)
		assert_float(m[k].origin.length()).is_equal_approx(24.0, 0.001)
		assert_float(m[k].origin.dot(Vector2.from_angle(m[0].get_rotation()))).is_equal_approx(0.0, 0.001)
	assert_float(absf(m[3].get_rotation() - m[0].get_rotation())).is_greater(1.0)


func test_a_tear_opens_stays_and_closes() -> void:
	assert_float(RipTear.open_at(0.0, 3.0)).is_equal(0.0)
	assert_float(RipTear.open_at(1.0, 3.0)).is_equal(1.0)
	assert_float(RipTear.open_at(2.8, 3.0)).is_between(0.05, 0.95)
	assert_float(RipTear.open_at(3.0, 3.0)).is_equal(0.0)


func test_the_cut_hits_then_the_tear_keeps_hurting_until_it_closes() -> void:
	var foes: Array[Enemy] = await _room([Vector2(120, 0)])
	Combat.current.player.special._release(_w("ripper"), 0.0, false)
	await _runner.simulate_frames(4, 16)
	assert_int(_tears().size()).is_equal(1)
	var after_cut: float = foes[0].hp
	assert_float(after_cut).is_less(1000.0)
	await _runner.simulate_frames(60, 16)
	var later: float = foes[0].hp
	assert_float(later).is_less(after_cut)
	await _runner.simulate_frames(150, 16)
	assert_int(_tears().size()).is_equal(0)
	var closed: float = foes[0].hp
	assert_float(closed).is_less(later)
	await _runner.simulate_frames(40, 16)
	assert_float(foes[0].hp).is_equal(closed)


func test_a_tear_stays_where_it_was_made_and_hurts_who_comes_into_it() -> void:
	var foes: Array[Enemy] = await _room([Vector2(120, 0), Vector2(900, 0)])
	Combat.current.player.special._release(_w("ripper"), 0.0, false)
	await _runner.simulate_frames(4, 16)
	var spot: Vector2 = foes[0].position
	assert_float(foes[1].hp).is_equal(1000.0)
	foes[0].position += Vector2(-600, 0)
	foes[1].position = spot
	var left: float = foes[0].hp
	await _runner.simulate_frames(40, 16)
	assert_float(foes[0].hp).is_equal(left)
	assert_float(foes[1].hp).is_less(1000.0)


func test_each_charge_is_a_rip_shared_among_the_enemies_in_reach() -> void:
	var foes: Array[Enemy] = await _room([Vector2(200, 0), Vector2(-200, 0), Vector2(900, 0)])
	Combat.current.player.special._release(_w("ripper"), 1.0, true)
	await _runner.simulate_frames(60, 16)
	assert_int(_tears().size()).is_equal(7)
	assert_float(foes[0].hp).is_less(1000.0)
	assert_float(foes[1].hp).is_less(1000.0)
	assert_float(foes[2].hp).is_equal(1000.0)


func test_with_nothing_in_reach_it_rips_in_front_of_you() -> void:
	await _room([])
	var p: Player = Combat.current.player
	p.special._release(_w("ripper"), 0.0, false)
	await _runner.simulate_frames(4, 16)
	assert_int(_tears().size()).is_equal(1)
	assert_float((_tears()[0] as RipTear).position.x * p.face).is_greater(p.position.x * p.face + 60.0)


func test_only_so_many_stay_open() -> void:
	await _room([])
	for i: int in 6:
		Combat.current.player.special._release(_w("ripper"), 1.0, true)
	await _runner.simulate_frames(80, 16)
	assert_int(_tears().size()).is_equal(RipTear.OPEN_MAX)


func test_its_ticks_set_off_relics_less_than_its_cut() -> void:
	await _room([Vector2(120, 0)])
	var procs: Array[float] = []
	var on_hit: Callable = func(s: HitSource, _e: Enemy, _i: Dictionary) -> void: procs.append(s.proc)
	Events.hit.connect(on_hit)
	Combat.current.player.special._release(_w("ripper"), 0.0, false)
	await _runner.simulate_frames(60, 16)
	Events.hit.disconnect(on_hit)
	assert_int(procs.size()).is_greater(1)
	assert_float(procs[0]).is_equal(1.0)
	assert_float(procs[1]).is_less(0.5)
