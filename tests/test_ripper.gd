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
	return Combat.current.zones.get_children().filter(func(n: Node) -> bool:
		return n is RipTear and not n.is_queued_for_deletion())


func test_a_tear_opens_stays_and_closes() -> void:
	assert_float(RipTear.open_at(0.0, 3.0)).is_equal(0.0)
	assert_float(RipTear.open_at(1.0, 3.0)).is_equal(1.0)
	assert_float(RipTear.open_at(2.8, 3.0)).is_between(0.05, 0.95)
	assert_float(RipTear.open_at(3.0, 3.0)).is_equal(0.0)


func test_the_cut_hits_then_the_tear_keeps_hurting_until_it_closes() -> void:
	var foes: Array[Enemy] = await _room([Vector2(120, 0)])
	Combat.current.player.special._release(_w("ripper"), 0.0, false)
	await _runner.simulate_frames(16, 16)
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
	await _runner.simulate_frames(16, 16)
	var spot: Vector2 = foes[0].position
	assert_float(foes[1].hp).is_equal(1000.0)
	foes[0].position += Vector2(-600, 0)
	foes[1].position = spot
	var left: float = foes[0].hp
	await _runner.simulate_frames(40, 16)
	assert_float(foes[0].hp).is_equal(left)
	assert_float(foes[1].hp).is_less(1000.0)


func test_it_flies_flat_and_the_tear_starts_at_the_hit_and_runs_on() -> void:
	# One in front, one behind it, one out of line above, one behind you.
	var foes: Array[Enemy] = await _room([Vector2(200, 0), Vector2(330, 0), Vector2(250, -150), Vector2(-150, 0)])
	var p: Player = Combat.current.player
	p.face = 1.0
	p.special._release(_w("ripper"), 1.0, true)
	await _runner.simulate_frames(50, 16)
	assert_int(_tears().size()).is_equal(1)
	var tear: RipTear = _tears()[0]
	assert_float(tear.rotation).is_equal(0.0)
	assert_float(tear.position.y).is_equal_approx(foes[0].position.y, 1.0)
	assert_float(tear.position.x).is_between(foes[0].position.x - 100.0, foes[0].position.x)
	assert_float(foes[0].hp).is_less(1000.0)
	assert_float(foes[1].hp).is_less(1000.0)
	assert_float(foes[2].hp).is_equal(1000.0)
	assert_float(foes[3].hp).is_equal(1000.0)


func test_facing_left_it_rips_left() -> void:
	var foes: Array[Enemy] = await _room([Vector2(-150, 0), Vector2(-240, 0)])
	Combat.current.player.face = -1.0
	Combat.current.player.special._release(_w("ripper"), 1.0, true)
	await _runner.simulate_frames(50, 16)
	assert_float(absf((_tears()[0] as RipTear).rotation)).is_equal_approx(PI, 0.001)
	assert_float((_tears()[0] as RipTear).position.x).is_greater(foes[0].position.x)
	assert_float(foes[1].hp).is_less(1000.0)


func test_more_charge_is_a_longer_wider_tear() -> void:
	await _room([])
	var b: RipperBehaviour = _w("ripper").behaviour
	for c: float in [0.0, 0.5, 1.0]:
		b.tear_open(null, Vector2(600, 400), Vector2(900, 0), c, HitSource.of_weapon(_w("ripper")))
	var made: Array[Node] = _tears()
	assert_int(made.size()).is_equal(3)
	for k: int in 2:
		assert_float((made[k + 1] as RipTear).length).is_greater((made[k] as RipTear).length)
		assert_float((made[k + 1] as RipTear).width).is_greater((made[k] as RipTear).width)
		assert_float((made[k + 1] as RipTear).life).is_greater((made[k] as RipTear).life)


func test_a_miss_leaves_no_tear() -> void:
	await _room([Vector2(200, -200)])
	Combat.current.player.special._release(_w("ripper"), 1.0, true)
	await _runner.simulate_frames(90, 16)
	assert_int(_tears().size()).is_equal(0)


func test_only_so_many_stay_open() -> void:
	await _room([])
	var b: RipperBehaviour = _w("ripper").behaviour
	for i: int in RipTear.OPEN_MAX + 6:
		b.tear_open(null, Vector2(600, 400), Vector2(900, 0), 1.0, HitSource.of_weapon(_w("ripper")))
	await _runner.simulate_frames(40, 16)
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
