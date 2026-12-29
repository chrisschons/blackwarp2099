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


func test_a_gulpers_tongue_lashes_who_it_has_drawn_close() -> void:
	var e: Enemy = _face("gulper", Vector2(-180, 0))
	assert_bool(_until(e, func() -> bool: return e.state.has("lick"))).is_true()
	var b: GulperBrain = e.def.brain
	assert_float(b.out_at(0.0)).is_equal(0.0)
	assert_bool(_until(e, func() -> bool: return Combat.current.player.hurt > 0.0, 2.0)).is_true()
	assert_bool(_until(e, func() -> bool: return not e.state.has("lick"), 4.0)).is_true()


func test_a_conductors_helpers_fence_you_in() -> void:
	var e: Enemy = _face("conductor", Vector2(-350, 0))
	var b: ConductorBrain = e.def.brain
	assert_array(b.TURNS).contains([ConductorBrain.Doing.ROUND_YOU, ConductorBrain.Doing.FENCE])
	_run(e, 0.1)
	await get_tree().process_frame  # (they join at the end of the frame)
	var choir: Array = e.state.choir
	for o: Enemy in choir:
		o.set_physics_process(false)
	e.state.nth = b.TURNS.find(ConductorBrain.Doing.FENCE)
	var shut: bool = false
	for i: int in 120 * 12:
		e._physics_process(1.0 / 120.0)
		for o: Enemy in choir:
			o._physics_process(1.0 / 120.0)
		Combat.current.player.hurt = 1.0
		if choir.all(func(o: Enemy) -> bool: return float(o.state.get("beam", 0.0)) > b.fence_width * 0.9):
			shut = true
			break
	assert_bool(shut).is_true()
	var mid: Vector2 = Vector2.ZERO
	for o: Enemy in choir:
		mid += o.position / choir.size()
	assert_float(mid.distance_to(e.state.at)).is_less(40.0)  # (round where you were)
	assert_float(Combat.current.player.position.distance_to(mid)).is_less(b.fence_from)


func test_a_scribes_loop_opens_a_warp_anomaly_that_pulls() -> void:
	var ring: PackedVector2Array = []
	for i: int in 27:
		ring.append(Vector2.from_angle(TAU * i / 24.0) * 100.0)
	assert_int(ScribeBrain.closes(ring, 5000.0)).is_greater_equal(0)
	assert_int(ScribeBrain.closes(ring, 90000.0)).is_equal(-1)  # (too small a loop)
	assert_int(ScribeBrain.closes(ring.slice(0, 15), 5000.0)).is_equal(-1)
	assert_float(WarpAnomaly.area([Vector2.ZERO, Vector2(10, 0), Vector2(10, 10), Vector2(0, 10)])).is_equal_approx(100.0, 0.01)
	var e: Enemy = _face("scribe", Vector2(-400, 0))
	var a: WarpAnomaly = WarpAnomaly.open(e, ring)
	await get_tree().process_frame
	a.set_physics_process(false)
	a.position = e.position
	var p: Player = Combat.current.player
	p.position = e.position + Vector2(-a.reach * 0.6, 0)
	var was: float = p.position.distance_to(a.position)
	for i: int in 120:
		a._physics_process(1.0 / 120.0)
	assert_float(a.opened()).is_equal_approx(1.0, 0.01)
	assert_float(p.position.distance_to(a.position)).is_less(was - 10.0)


func test_scribes_draw_side_by_side() -> void:
	var e: Enemy = _face("scribe", Vector2(-400, 0))
	var b: ScribeBrain = e.def.brain
	var o: Enemy = _add(e.def, e.position + Vector2(60, -200), e.get_parent())
	for one: Enemy in [e, o]:
		assert_bool(_until(one, func() -> bool: return one.state.has("line"))).is_true()
	assert_int(e.state.lane).is_not_equal(o.state.lane)
	for i: int in range(1, 6):
		assert_float(b.lane_offset(i).distance_to(b.lane_offset(i - 1))).is_greater(b.apart * 0.9)
	# It starts nearer to you than to the scribe.
	var start: Vector2 = (e.state.line as PackedVector2Array)[0]
	assert_float(start.distance_to(Combat.current.player.position)).is_less(start.distance_to(e.position))


func test_a_jumbo_wyrms_dart_goes_past_you_and_eases_off() -> void:
	var b: SnakeBrain = (load(DIR + "jumbo-wyrm.tres") as EnemyDef).brain
	assert_float(b.dash_length(500.0)).is_greater(500.0 + b.overshoot * 0.8)
	assert_float(SnakeBrain.dash_pace(1.0)).is_less(SnakeBrain.dash_pace(0.4))


func test_a_reaper_left_behind_comes_back_to_you() -> void:
	var e: Enemy = _face("reaper", Vector2(-1500, 0))
	var b: ReaperBrain = e.def.brain
	assert_bool(_until(e, func() -> bool: return e.position.distance_to(Combat.current.player.position) < b.lands * 1.8, b.lost_after + 1.5)).is_true()
	assert_bool(_until(e, func() -> bool: return not e.state.has("jump"), 1.0)).is_true()
	assert_vector(e.scale).is_equal(Vector2.ONE)


func test_the_soldiers_face_you_and_the_gunner_fires_level() -> void:
	for id: String in ["cannoneer", "gunner"]:
		for off: float in [-400.0, 400.0]:
			var e: Enemy = _face(id, Vector2(off, 0))
			_run(e, 0.1)
			assert_float(e.state.side).override_failure_message(id).is_equal(signf(off))
			e.get_parent().free()
	var g: Enemy = _face("gunner", Vector2(-420, 0))
	assert_bool(_until(g, func() -> bool: return float(g.state.get("left", 0.0)) > 0.0)).is_true()
	var bullets: Bullets = Combat.current.bullets
	bullets.clear()
	_run(g, 1.0)
	assert_int(bullets.count()).is_greater(15)
	var top: float = INF
	var low: float = -INF
	for i: int in bullets.count():
		assert_float(bullets._vel[i].y).is_equal(0.0)
		top = minf(top, bullets._pos[i].y)
		low = maxf(low, bullets._pos[i].y)
	assert_float(low - top).is_greater(20.0)


func test_the_cannons_back_blast_burns() -> void:
	var e: Enemy = _face("cannoneer", Vector2(-420, 0))
	assert_bool(_until(e, func() -> bool: return float(e.state.get("left", 0.0)) > 0.0)).is_true()
	_run(e, 0.3)
	Combat.current.player.hurt = 0.0
	Combat.current.player.position = e.position + Vector2(e.def.radius * 1.75 + 60.0, 0) + (e.def.brain as CannoneerBrain)._shoulder(e)
	assert_bool(_until(e, func() -> bool: return Combat.current.player.hurt > 0.0, 0.8)).is_true()
