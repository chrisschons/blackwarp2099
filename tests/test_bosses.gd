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


func test_each_does_all_its_attacks(id: String, _test_parameters := [["bone-dragon"], ["fire-worm"], ["warded-eye"], ["idol"], ["moth-queen"]]) -> void:
	var e: Enemy = _face(id)
	var brain: BossBrain = e.def.brain
	var room: Area = Area.current(e)
	var inside: Rect2 = Rect2(Vector2.ZERO, room.size)
	var fired: Array[int] = [0]
	var full: int = brain.attacks().size() + 1
	var ok: Array[bool] = [true]
	assert_bool(_until(e, func() -> bool:
		if id != "fire-worm" and not inside.has_point(e.position):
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


func test_the_worm_is_out_of_reach_under_the_floor_and_comes_up_to_you() -> void:
	var e: Enemy = _face("fire-worm")
	e._physics_process(STEP)
	assert_bool(_hurts(e)).is_false()
	assert_bool(_until(e, func() -> bool: return e.state.mode == &"leap")).is_true()
	assert_bool(_hurts(e)).is_true()
	var top: Array[float] = [INF]
	assert_bool(_until(e, func() -> bool:
		top[0] = minf(top[0], e.position.y)
		return e.state.mode == &"rest")).is_true()
	assert_float(top[0]).is_less(Combat.current.player.position.y)
	assert_bool(_hurts(e)).is_false()
	assert_int(e.parts.size()).is_equal(0)


func test_the_worms_body_follows_its_path() -> void:
	var trail: PackedVector2Array = [Vector2(0, 100), Vector2(0, 0), Vector2(100, 0)]
	var pts: PackedVector2Array = FireWormBrain.along(trail, Vector2(100, 0), 3, 50.0)
	assert_vector(pts[0]).is_equal_approx(Vector2(50, 0), Vector2.ONE * 0.01)
	assert_vector(pts[1]).is_equal_approx(Vector2(0, 0), Vector2.ONE * 0.01)
	assert_vector(pts[2]).is_equal_approx(Vector2(0, 50), Vector2.ONE * 0.01)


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
