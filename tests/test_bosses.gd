extends GdUnitTestSuite
## The big bosses (BossBrain): each does all its attacks on someone who stays put, stays in the room, and
## keeps its own rules. Their looks and moves are Chris's to judge.

const STEP: float = 1.0 / 120.0


## One of them in a real room, with the player `off` from it.
func _face(id: String, off: Vector2 = Vector2(-500, 0)) -> Enemy:
	var room: Area = (load("res://areas/dungeon/arena.tscn") as PackedScene).instantiate()
	auto_free(room)
	add_child(room)
	var e: Enemy = Enemy.new()
	e.def = load("res://content/enemies/%s.tres" % id)
	e.respawns = false
	e.position = room.size * Vector2(0.5, 0.35)
	room.add_child(e)
	e.set_physics_process(false)
	Combat.current.player.set_physics_process(false)
	Combat.current.player.position = e.position + off
	return e


## Runs it until `done` (at most `most` s of its time). True if that came.
func _until(e: Enemy, done: Callable, most: float = 30.0) -> bool:
	for i: int in roundi(most / STEP):
		if done.call():
			return true
		e._physics_process(STEP)
	return false


func _hurts(e: Enemy, at: Enemy = null) -> bool:
	at = e if at == null else at
	var was: float = at.hp
	Combat.current.damage_enemy(at, 1.0, Vector2.RIGHT, 0.0, 0.0, 0.0, true, HitSource.new())
	return at.hp < was


func test_each_does_all_its_attacks(id: String, _test_parameters := [["bone-dragon"], ["warp-wyrm"], ["warded-eye"], ["idol"], ["idol-six"], ["moth-queen"], ["maw"]]) -> void:
	var e: Enemy = _face(id)
	var brain: BossBrain = e.def.brain
	var room: Area = Area.current(e)
	var inside: Rect2 = Rect2(Vector2.ZERO, room.size)
	var fired: Array[int] = [0]
	var full: int = brain.attacks().size() + 1
	var ok: Array[bool] = [true]
	assert_bool(_until(e, func() -> bool:
		if id != "warp-wyrm" and not inside.has_point(e.position):
			ok[0] = false
		fired[0] = maxi(fired[0], Combat.current.bullets.count())
		return int(e.state.get("turn", 0)) >= full, 60.0)).is_true()
	assert_bool(ok[0]).is_true()
	assert_int(fired[0]).is_greater(4)


func test_the_skull_always_faces_you_and_never_turns_over() -> void:
	var e: Enemy = _face("bone-dragon")
	var b: BoneDragonBrain = e.def.brain
	for off: Vector2 in [Vector2(-700, 0), Vector2(700, 0), Vector2(300, 700), Vector2(-300, -600)]:
		Combat.current.player.position = e.position + off
		b.idle(e, Combat.current, STEP) if e.state.has("side") else b.think(e, Combat.current, STEP)
		assert_float(e.state.side).is_equal(signf(Combat.current.player.position.x - e.position.x))
		for i: int in 200:
			b._face(e, Combat.current, STEP, 5.0)
		assert_float(absf(e.state.tilt)).is_less_equal(b.tilt_max + 0.001)


func test_every_bone_fires_and_the_tail_comes_together_again() -> void:
	var e: Enemy = _face("bone-dragon")
	var b: BoneDragonBrain = e.def.brain
	assert_bool(_until(e, func() -> bool: return e.state.get("mode") == &"volley")).is_true()
	assert_float(e.parts[0].distance_to(e.parts[1])).is_greater(b.spacing * e.def.radius * 1.4)
	assert_bool(_until(e, func() -> bool: return e.state.mode == &"gather")).is_true()
	assert_int(e.state.fired).is_equal(b.segments * b.volleys)
	assert_bool(_until(e, func() -> bool: return e.state.mode == &"rest")).is_true()
	e._physics_process(STEP)
	for i: int in range(1, b.segments):
		assert_float(e.parts[i].distance_to(e.parts[i - 1])).is_equal_approx(b.spacing * e.def.radius, 1.0)


func test_a_broken_bone_hurts_the_dragon_stays_a_ghost_and_doesnt_fire() -> void:
	var e: Enemy = _face("bone-dragon")
	var b: BoneDragonBrain = e.def.brain
	e._physics_process(STEP)
	await get_tree().process_frame  # (they join at the end of the frame)
	var part: EnemyPart = e.state.bones[3]
	var was: float = e.hp
	Combat.current.damage_enemy(part, part.max_hp * 0.5, Vector2.RIGHT, 0.0)
	assert_float(was - e.hp).is_equal_approx(part.max_hp * 0.5, 0.01)
	assert_bool(b.whole(e, 3)).is_true()
	Combat.current.damage_enemy(part, part.max_hp, Vector2.RIGHT, 0.0)
	assert_bool(b.whole(e, 3)).is_false()
	assert_int(b.bones_left(e).size()).is_equal(b.segments - 1)
	assert_bool(_until(e, func() -> bool: return e.state.mode == &"volley")).is_true()
	assert_bool(is_nan(b.fires_in(e, 3))).is_true()
	assert_int(e.parts.size()).is_equal(b.segments)  # (its ghost's place on the tail)
	assert_bool(_until(e, func() -> bool: return e.state.mode == &"gather")).is_true()
	assert_int(e.state.fired).is_equal((b.segments - 1) * b.volleys)


func test_the_wyrm_comes_out_of_terrain_and_goes_back_into_it() -> void:
	var e: Enemy = _face("warp-wyrm")
	e._physics_process(STEP)
	assert_bool(_hurts(e)).is_false()
	assert_bool(_until(e, func() -> bool: return e.state.mode == &"leap")).is_true()
	assert_bool(_until(e, func() -> bool: return e.state.head_out)).is_true()
	assert_bool(_hurts(e)).is_true()
	var far: Array[float] = [0.0]  # off the screen and back
	assert_bool(_until(e, func() -> bool:
		far[0] = maxf(far[0], e.position.distance_to(Combat.current.player.position))
		return e.state.has("to"))).is_true()
	assert_float(far[0]).is_greater(700.0)
	var solids: Solids = FoeKit.solids_of(e)
	for on: Dictionary in [e.state.from, e.state.to]:
		assert_bool(solids.has_point((on.at as Vector2) - (on.n as Vector2) * 3.0)).is_true()
		assert_bool(solids.has_point((on.at as Vector2) + (on.n as Vector2) * 24.0)).is_false()
	assert_bool(_until(e, func() -> bool: return e.state.mode == &"rest")).is_true()
	assert_bool(_hurts(e)).is_false()
	assert_int(e.parts.size()).is_equal(0)


func test_the_wyrms_body_follows_its_path() -> void:
	var path: PackedVector2Array = [Vector2(0, 100), Vector2(0, 0), Vector2(100, 0)]
	var pts: PackedVector2Array = WarpWyrmBrain.along(path, 200.0, 4, 50.0)
	for i: int in 4:
		assert_vector(pts[i]).is_equal_approx([Vector2(100, 0), Vector2(50, 0), Vector2(0, 0), Vector2(0, 50)][i], Vector2.ONE * 0.01)
	assert_float(WarpWyrmBrain.through(-5.0, 500.0, 50.0)).is_equal(0.0)
	assert_float(WarpWyrmBrain.through(250.0, 500.0, 50.0)).is_equal(1.0)
	assert_float(WarpWyrmBrain.through(510.0, 500.0, 50.0)).is_equal(0.0)


func test_the_wyrms_sweep_goes_through_you_and_on_without_a_kink() -> void:
	for ad: Vector2 in [Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
		var path: PackedVector2Array = [Vector2(-400, 300)]
		path.append_array(WarpWyrmBrain.sweep(path[0], ad, Vector2.ZERO, 1000.0, 1.5))
		path.append_array(WarpWyrmBrain.sweep(path[-1], WarpWyrmBrain.heading(path), Vector2(80, 0), 1000.0, -1.5))
		var near: float = INF
		for i: int in range(1, path.size() - 1):
			near = minf(near, path[i].length())
			assert_float(absf(angle_difference((path[i] - path[i - 1]).angle(), (path[i + 1] - path[i]).angle()))).is_less(0.8)
		assert_float(near).is_less(40.0)
		assert_float(path[-1].length()).is_greater(700.0)


func test_an_idols_hands_come_off_one_by_one() -> void:
	for id: String in ["idol", "idol-six"]:
		var e: Enemy = _face(id)
		var b: IdolBrain = e.def.brain
		e._physics_process(STEP)
		await get_tree().process_frame
		var was: float = e.hp
		for i: int in b.hands():
			Combat.current.damage_enemy(e.state.pieces[i], (e.state.pieces[i] as Enemy).max_hp + 1.0, Vector2.RIGHT, 0.0)
			e.hp = was  # (the idol feels it as well)
			assert_int(b.hands_left(e).size()).is_equal(b.hands() - 1 - i)
			for k: int in 240:
				e._physics_process(STEP)
		assert_bool(_until(e, func() -> bool: return e.state.mode == &"bellow")).override_failure_message(id).is_true()
		e.get_parent().free()


func test_the_maws_tentacles_come_off_and_it_goes_on() -> void:
	var e: Enemy = _face("maw")
	var b: MawBrain = e.def.brain
	e._physics_process(STEP)
	await get_tree().process_frame
	var was: float = e.hp
	Combat.current.damage_enemy(e.state.arms[0].piece, 10.0, Vector2.RIGHT, 0.0)
	assert_float(was - e.hp).is_equal_approx(10.0, 0.01)
	for a: Dictionary in e.state.arms:
		Combat.current.damage_enemy(a.piece, (a.piece as Enemy).max_hp + 1.0, Vector2.RIGHT, 0.0)
		e.hp = was
	assert_int(b.arms_left(e).size()).is_equal(0)
	assert_bool(_until(e, func() -> bool: return int(e.state.turn) > b.attacks().size() + 1, 60.0)).is_true()


func test_a_fist_on_a_spike_is_stuck_and_the_idol_stunned() -> void:
	for id: String in ["idol", "idol-six"]:
		var e: Enemy = _face(id)
		var b: IdolBrain = e.def.brain
		e._physics_process(STEP)
		assert_int(e.parts.size()).is_equal(b.hands())
		await get_tree().process_frame
		var spikes: Array[IdolSpike] = b.spikes_in(e)
		assert_int(spikes.size()).is_greater(0)
		for i: int in 100:
			spikes[0]._physics_process(STEP)
		assert_bool(spikes[0].up()).is_true()
		Combat.current.player.position = spikes[0].tip() - Vector2(0, 40)
		assert_bool(_until(e, func() -> bool: return e.state.get("mode") == &"stuck")).override_failure_message(id).is_true()
		var was: float = e.hp
		Combat.current.damage_enemy(e, 10.0, Vector2.RIGHT, 0.0)
		assert_float(was - e.hp).is_equal_approx(10.0 * b.stuck_takes, 0.01)
		assert_bool(_until(e, func() -> bool: return e.state.mode != &"stuck", b.stuck_time + 0.2)).is_true()
		assert_bool(spikes[0].up()).is_false()
		e.get_parent().free()


func test_a_larva_left_alone_bursts_and_wraps_you() -> void:
	var e: Enemy = _face("moth-queen")
	assert_bool(_until(e, func() -> bool: return not (e.state.get("larvae", []) as Array).is_empty())).is_true()
	await get_tree().process_frame
	var larva: Enemy = e.state.larvae[0]
	var p: Player = Combat.current.player
	larva.set_physics_process(false)
	p.webs.clear()
	p.position = larva.position + Vector2(400, 0)
	assert_bool(_until(larva, func() -> bool: return not larva.alive(), 9.0)).is_true()
	assert_bool(p.webs.stuck()).is_true()
	assert_float(p.webs.speed()).is_equal(0.0)


func test_the_maw_drags_you_from_anywhere_and_bites() -> void:
	var e: Enemy = _face("maw", Vector2(-420, 0))
	var b: MawBrain = e.def.brain
	var p: Player = Combat.current.player
	assert_int(b.tentacles).is_greater(3)
	assert_bool(_until(e, func() -> bool: return e.state.get("mode") == &"vacuum")).is_true()
	var far: float = p.position.distance_to(e.position)
	assert_bool(_until(e, func() -> bool: return p.position.distance_to(e.position) < far - 60.0, 1.5)).is_true()
	assert_bool(_until(e, func() -> bool: return e.state.mode == &"shut", b.breath)).is_true()
	assert_float(p.hurt).is_greater(0.0)


func test_the_eye_is_shielded_until_its_wards_are_gone_and_they_come_back() -> void:
	var e: Enemy = _face("warded-eye")
	var b: WardedEyeBrain = e.def.brain
	e._physics_process(STEP)
	await get_tree().process_frame  # (they join at the end of the frame)
	var wards: Array = b.left(e)
	assert_int(wards.size()).is_equal(b.wards)
	for o: Enemy in wards:
		assert_bool(_hurts(e)).is_false()
		assert_bool(_hurts(e, o)).is_true()
		Combat.current.damage_enemy(o, 9999.0, Vector2.RIGHT, 0.0)
	assert_bool(_hurts(e)).is_true()
	assert_bool(_until(e, func() -> bool: return b.shielded(e), b.open_time - 0.5)).is_false()
	assert_bool(_until(e, func() -> bool: return b.shielded(e), 1.0)).is_true()
	await get_tree().process_frame
	assert_int(b.left(e).size()).is_equal(b.wards)
	assert_bool(_hurts(e)).is_false()
	wards = b.left(e)
	e.die()
	assert_bool((wards[0] as Enemy).alive()).is_false()


func test_the_idols_fist_lands_on_the_ground() -> void:
	var e: Enemy = _face("idol")
	var b: IdolBrain = e.def.brain
	assert_bool(_until(e, func() -> bool: return e.state.get("mode") == &"down")).is_true()
	var foot: Vector2 = e.parts[int(e.state.hand)] + Vector2(0, b.hand_radius * 0.8)
	var solids: Solids = FoeKit.solids_of(e)
	assert_bool(solids.has_point(foot + Vector2(0, 3))).is_true()
	assert_bool(solids.has_point(foot - Vector2(0, 14))).is_false()
