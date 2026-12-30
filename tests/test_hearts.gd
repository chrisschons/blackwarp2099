extends GdUnitTestSuite
## The dungeon hearts (tools/heart_test, behaviours/hearts): each one's way in works as it says, opens it, and it
## closes again a layer down, to the end. How they look and how hard they are is Chris's to judge.

const SCENE: String = "res://tools/heart_test/heart_test.tscn"
const STEP: float = 1.0 / 120.0

var t: HeartTest
var fist: HitSource


func before_test() -> void:
	t = auto_free((load(SCENE) as PackedScene).instantiate())
	add_child(t)
	t.set_physics_process(false)
	t.area.set_physics_process(false)
	t.junk.set_physics_process(false)
	Combat.current.player.set_physics_process(false)
	fist = HitSource.new()
	fist.breaks_shields = true


func after_test() -> void:
	HeartTest._last = 0
	Run.end()


func _player() -> Player:
	return Combat.current.player


## This heart, with its shields up. The test runs it by hand.
func _up(id: String) -> Heart:
	t.go(HeartTest.ORDER.find(id))
	var h: Heart = t.heart
	h.set_physics_process(false)
	_player().position = h.position + Vector2(-900, -300)
	assert_bool(_until(h, func() -> bool: return h.phase == Heart.Phase.SHIELD, 3.0)).is_true()
	await get_tree().process_frame  # (its pieces join)
	return h


func _until(h: Heart, done: Callable, most: float) -> bool:
	for i: int in int(most / STEP):
		if done.call():
			return true
		h._physics_process(STEP)
	return done.call()


func _hit(e: Enemy, dmg: float, source: HitSource = null) -> void:
	Combat.current.stop = 0.0
	Combat.current.damage_enemy(e, dmg, Vector2.RIGHT, 0.0, 0.0, 0.0, false, source)


## Gets through its shields the way you're meant to.
func _solve(h: Heart) -> void:
	var p: Player = _player()
	var combat: Combat = Combat.current
	match HeartTest.ORDER[t.at]:
		"boiler", "rooted-heart":
			for part: EnemyPart in h.pieces.duplicate():
				_hit(part, 99999.0)
		"tidewheel":
			var b: HeartTidewheelBrain = h.def.brain
			for i: int in h.need:
				_until(h, func() -> bool:
					p.position = b.at(h, i)
					return h.phase != Heart.Phase.SHIELD or h.state.k[i] >= 1.0, 8.0)
		"storm-organ":
			var b: HeartStormOrganBrain = h.def.brain
			for part: EnemyPart in h.pieces.duplicate():
				_until(h, func() -> bool:
					p.position = b.ball(h)
					return h.state.charged > 0.0, 5.0)
				_hit(part, 1.0, fist)
		"glass-heart":
			var b: HeartGlassBrain = h.def.brain
			p.beast.blocking = true
			_until(h, func() -> bool:
				# Stand between the beam and a lens: on the beam, the lens nearly behind the mirror.
				p.position = h.position + Vector2.from_angle(h.state.dir) * 640.0
				p.face = 1 if p.position.x < h.position.x else -1
				return h.phase != Heart.Phase.SHIELD, 90.0)
			p.beast.blocking = false
		"glutton":
			_until(h, func() -> bool:
				for c: HeartChunk in t.junk.chunks():
					if c.ore and not c.thrown:
						_hit(c.hit, 3.0, fist)
						c.punched(h.position - c.position)
						c.position = h.position + Vector2(h.def.radius + 20.0, 0)
				return h.phase != Heart.Phase.SHIELD, 60.0)
		"music-box":
			_until(h, func() -> bool: return not (h.def.brain as HeartMusicBoxBrain).playing(h), 8.0)
			for i: int in (h.state.tune as PackedInt32Array).duplicate():
				_hit(h.pieces[i], 3.0, fist)
				for k: int in 70:
					h._physics_process(STEP)
		"black-sun":
			var b: HeartBlackSunBrain = h.def.brain
			_until(h, func() -> bool:
				p.hurt = 0.3
				p.position = h.state.at
				if h.state.ember == HeartBlackSunBrain.Ember.CARRIED:
					p.position = b.lamp(h, (h.state.lit as Array).find(false))
				return h.phase != Heart.Phase.SHIELD, 60.0)
	combat.stop = 0.0
	h._physics_process(STEP)


func test_n_goes_through_them_all_and_round() -> void:
	assert_int(t.kinds.size()).is_greater_equal(6)
	for i: int in t.kinds.size():
		assert_int(t.at).is_equal(i)
		assert_str(t.heart.def.name).is_equal(t.kinds[i].name)
		t.go(t.at + 1)
	assert_int(t.at).is_equal(0)


func test_each_one_opens_by_its_own_way_in_three_times_and_dies() -> void:
	for id: String in HeartTest.ORDER:
		var h: Heart = await _up(id)
		for round_: int in 3:
			var what: String = "%s, round %d" % [id, round_]
			assert_int(h.round_).override_failure_message(what).is_equal(round_)
			_hit(h, 50.0)
			assert_float(h.hp).override_failure_message(what + ": shut, it can't be hurt").is_equal_approx(h.max_hp * (1.0 - round_ / 3.0), 0.5)
			_solve(h)
			assert_int(h.phase).override_failure_message(what + ": it doesn't open").is_equal(Heart.Phase.BREAK)
			assert_bool(_until(h, func() -> bool: return h.phase == Heart.Phase.OPEN, 3.0)).is_true()
			_hit(h, 99999.0)
			if round_ < 2:
				assert_float(h.hp).override_failure_message(what).is_equal_approx(h.max_hp * (2.0 - round_) / 3.0, 0.5)
				assert_bool(_until(h, func() -> bool: return h.phase == Heart.Phase.SHIELD, 4.0)).override_failure_message(what).is_true()
				await get_tree().process_frame
		assert_int(h.phase).override_failure_message(id).is_equal(Heart.Phase.DYING)
		assert_bool(_until(h, func() -> bool: return not h.alive(), 4.0)).override_failure_message(id).is_true()


func test_it_shuts_again_by_itself_no_layer_lost() -> void:
	var h: Heart = await _up("boiler")
	h.crack()
	assert_bool(_until(h, func() -> bool: return h.phase == Heart.Phase.CLOSE, 20.0)).is_true()
	assert_bool(_until(h, func() -> bool: return h.phase == Heart.Phase.SHIELD, 3.0)).is_true()
	assert_int(h.round_).is_equal(0)


func test_a_wrong_bell_starts_the_tune_again() -> void:
	var h: Heart = await _up("music-box")
	h.state.played = h.need
	var tune: PackedInt32Array = h.state.tune
	_hit(h.pieces[tune[0]], 3.0, fist)
	assert_int(h.done).is_equal(1)
	_hit(h.pieces[(tune[1] + 1) % 5 if (tune[1] + 1) % 5 != tune[0] else (tune[1] + 2) % 5], 3.0, fist)
	assert_int(h.done).is_equal(0)
	assert_bool((h.def.brain as HeartMusicBoxBrain).playing(h)).is_true()


func test_a_coil_needs_the_charge_and_a_fist() -> void:
	var h: Heart = await _up("storm-organ")
	_hit(h.pieces[0], 3.0, fist)
	assert_int(h.done).is_equal(0)
	(h.def.brain as HeartStormOrganBrain).charge(h, Combat.current)
	_hit(h.pieces[0], 3.0)
	assert_int(h.done).is_equal(0)
	_hit(h.pieces[0], 3.0, fist)
	assert_int(h.done).is_equal(1)
	assert_float(h.state.charged).is_equal(0.0)


func test_a_beam_comes_back_off_a_guard_facing_it() -> void:
	assert_bool(HeartGlassBrain.blocks(Vector2.LEFT, 1.0)).is_true()
	assert_bool(HeartGlassBrain.blocks(Vector2.LEFT, -1.0)).is_false()
	assert_vector(HeartGlassBrain.reflected(Vector2(-0.8, 0.6), 1.0, 0.0)).is_equal_approx(Vector2(0.8, 0.6), Vector2.ONE * 0.01)
	assert_float(HeartGlassBrain.reflected(Vector2.LEFT, 1.0, 1.0).y).is_greater(0.3)  # down tilts it down…
	assert_float(HeartGlassBrain.reflected(Vector2.RIGHT, -1.0, 1.0).y).is_greater(0.3)  # …whichever way you face


func test_gravity_goes_where_it_says() -> void:
	var c: Vector2 = Vector2(1000, 1000)
	assert_vector(HeartArea.field(Vector4(0, 1, 0, 0), Vector2.ZERO, c)).is_equal_approx(Vector2.DOWN, Vector2.ONE * 0.01)
	assert_vector(HeartArea.field(Vector4(0, 0, 1, 0), Vector2(0, 1000), c)).is_equal_approx(Vector2.RIGHT, Vector2.ONE * 0.01)
	assert_float(HeartArea.field(Vector4(0, 0, 0, 1), Vector2(0, 1000), c).x).is_equal_approx(0.0, 0.01)
	t.area.shift(Vector2(1.5, 0))
	for i: int in 600:
		t.area._physics_process(STEP)
	assert_vector(Area.pull_at(900.0, Vector2(500, 500))).is_equal_approx(Vector2(1350, 0), Vector2.ONE * 5.0)


func test_loose_pieces_fall_the_way_gravity_pulls() -> void:
	t.area.shift(Vector2(1.5, 0))
	for i: int in 600:
		t.area._physics_process(STEP)
	var c: HeartChunk = t.junk.put(t.area.heart_at + Vector2(-700, -200), 20.0, Vector2.ZERO)
	var was: Vector2 = c.position
	for i: int in 60:
		await get_tree().physics_frame
	assert_float(c.position.x - was.x).is_greater(20.0)
	assert_float(absf(c.position.y - was.y)).is_less(15.0)
	for i: int in 20:
		var p: Vector2 = t.junk.upstream(20.0)
		assert_bool(t.area.solids.has_point(p)).is_false()
		assert_float(p.x).is_less(t.area.size.x * 0.6)


func test_the_ways_in_are_in_the_open_and_in_reach() -> void:
	for id: String in HeartTest.ORDER:
		var h: Heart = await _up(id)
		for i: int in 240:
			h._physics_process(STEP)
		for p: Vector2 in (h.def.brain as HeartBrain).targets(h):
			assert_bool(t.area.solids.has_point(p)).override_failure_message("%s: %s in the wall" % [id, p]).is_false()
			assert_bool(Rect2(Vector2.ZERO, t.area.size).has_point(p)).override_failure_message(id).is_true()
