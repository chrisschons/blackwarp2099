extends GdUnitTestSuite
## The Quill (behaviours/specials/quill.gd): the line you draw (game/quill_line.gd) and its warps (game/quill_warp.gd).

var _runner: GdUnitSceneRunner


func _w(id: String) -> WeaponDef:
	return load("res://content/weapons/%s.tres" % id)


func after_test() -> void:
	Run.end()


## The test area with only the Quill held (`copies` of it) and `at` (from the player) as its only enemies.
func _room(at: Array[Vector2], copies: int = 1) -> Array[Enemy]:
	Run.begin([_w("crystals")] as Array[WeaponDef], [_w("quill")] as Array[WeaponDef])
	_runner = scene_runner("res://tests/scenes/test_area.tscn")
	await _runner.simulate_frames(3, 16)
	var combat: Combat = Combat.current
	for e: Enemy in combat.enemies.duplicate():
		e.queue_free()
	await _runner.simulate_frames(2, 16)
	var out: Array[Enemy] = []
	for q: Vector2 in at:
		var e: Enemy = Enemy.new()
		e.def = load("res://content/enemies/dummy.tres")
		e.position = combat.player.position + q
		combat.get_parent().add_child(e)
		e.set_physics_process(false)
		e.hp = 1000.0
		out.append(e)
	return out


func _all(type: Variant) -> Array[Node]:
	return Combat.current.zones.get_children().filter(func(n: Node) -> bool: return is_instance_of(n, type) and not n.is_queued_for_deletion())


func _circle(middle: Vector2, r: float) -> PackedVector2Array:
	var pts: PackedVector2Array = []
	var n: int = ceili(TAU * r / 15.0) + 1
	for i: int in n + 1:
		pts.append(middle + Vector2.from_angle(TAU * i / n) * r)
	return pts


## Fly the Quill round a circle and let go at strength c.
func _draw_and_release(middle: Vector2, r: float, c: float) -> void:
	var slot: SpecialSlot = Combat.current.player.special
	var st: Dictionary = slot._state(_w("quill"))
	var ink: QuillLine = QuillLine.new()
	ink.by = _w("quill").behaviour
	Combat.current.zones.add_child(ink)
	st.ink = ink
	for p: Vector2 in _circle(middle, r):
		ink.write(p, c)
	slot._release(_w("quill"), c, c >= 1.0)


func test_a_circle_closes_and_a_straight_line_does_not() -> void:
	var ink: QuillLine = auto_free(QuillLine.new())
	ink.by = _w("quill").behaviour
	for i: int in 40:
		ink.write(Vector2(i * 15.0, 0), 0.0)
	assert_int(ink.loops.size()).is_equal(0)
	for p: Vector2 in _circle(Vector2(900, 0), 60.0):
		ink.write(p, 0.0)
	assert_int(ink.loops.size()).is_equal(1)
	assert_float(QuillWarp.size_of(ink.loops[0])).is_between(50.0, 70.0)


func test_a_loop_nearly_there_closes_as_you_let_go() -> void:
	var round_: PackedVector2Array = _circle(Vector2.ZERO, 60.0)
	assert_int(QuillLine.snaps(round_.slice(0, round_.size() / 2), 0.35, 2500.0)).is_equal(-1)
	assert_int(QuillLine.snaps(round_.slice(0, round_.size() * 4 / 5), 0.35, 2500.0)).is_equal(0)
	assert_int(QuillLine.snaps(PackedVector2Array([Vector2.ZERO]), 0.35, 2500.0)).is_equal(-1)


func test_the_line_is_only_so_long_and_keeps_only_so_many_loops() -> void:
	var by: QuillBehaviour = _w("quill").behaviour
	var ink: QuillLine = auto_free(QuillLine.new())
	ink.by = by
	for i: int in 300:
		ink.write(Vector2(i * 15.0, 0), 0.0)
	assert_float(QuillLine.length(ink.bits)).is_less_equal(by.longest)
	for k: int in 6:
		for p: Vector2 in _circle(Vector2(5000 + k * 190.0, 0), 60.0):
			ink.write(p, 0.0)
	assert_int(ink.loops.size()).is_equal(by.loops_max)


func test_more_charge_makes_a_bigger_warp_up_to_a_limit() -> void:
	var by: QuillBehaviour = _w("quill").behaviour
	var loop: PackedVector2Array = _circle(Vector2.ZERO, 50.0)
	assert_float(by.warp_radius(loop, 0.5)).is_greater(by.warp_radius(loop, 0.0) * 1.3)
	assert_float(by.warp_radius(loop, 1.0)).is_greater(by.warp_radius(loop, 0.5))
	assert_float(by.warp_radius(_circle(Vector2.ZERO, 400.0), 1.0)).is_equal(by.radius_max)


func test_a_tap_strokes_a_line_in_front_that_hits_once() -> void:
	var face: float = 1.0
	var foes: Array[Enemy] = await _room([Vector2(130, 0), Vector2(-130, 0)])
	Combat.current.player.face = face
	Combat.current.player.special._release(_w("quill"), 0.0, false)
	await _runner.simulate_frames(60, 16)
	assert_float(foes[0].hp).is_equal_approx(1000.0 - (_w("quill").behaviour as QuillBehaviour).damage_min * Combat.damage_scale(), 0.01)
	assert_float(foes[1].hp).is_equal(1000.0)
	assert_int(_all(QuillLine).size()).is_equal(0)


func test_a_loop_opens_a_warp_that_hurts_drags_and_shuts() -> void:
	var foes: Array[Enemy] = await _room([Vector2(300, 0), Vector2(520, 0)])
	foes[1].def = load("res://content/enemies/chaser.tres")  # (a dummy has no mass: nothing drags it)
	_draw_and_release(foes[0].position, 60.0, 0.0)
	await _runner.simulate_frames(50, 16)
	assert_int(_all(QuillWarp).size()).is_equal(1)
	assert_float(foes[0].hp).is_less(1000.0)
	assert_float(foes[1].hp).is_equal(1000.0)
	assert_float(foes[1].vel.x).is_less(0.0)
	await _runner.simulate_frames(110, 16)
	assert_int(_all(QuillWarp).size()).is_equal(0)


func test_copies_draw_beside_each_other() -> void:
	var foes: Array[Enemy] = await _room([Vector2(300, 0)])
	_draw_and_release(foes[0].position, 60.0, 0.0)
	Combat.current.player.special._release(_w("quill"), 0.0, false)
	assert_int(_all(QuillWarp).size()).is_equal(2)
	assert_float(_all(QuillWarp)[0].position.distance_to(_all(QuillWarp)[1].position)).is_greater(20.0)


func test_charging_draws_behind_you_and_calling_it_off_leaves_nothing() -> void:
	await _room([])
	var p: Player = Combat.current.player
	Input.action_press("special")
	for i: int in 60:
		p.position.x += 4.0
		await _runner.simulate_frames(1, 16)
	assert_int(_all(QuillLine).size()).is_equal(1)
	assert_float(QuillLine.length((_all(QuillLine)[0] as QuillLine).bits)).is_greater(60.0)
	p.special.charge = 0.0
	p.special._was_held = false
	Input.action_release("special")
	await _runner.simulate_frames(6, 16)
	assert_int(_all(QuillLine).size()).is_equal(0)
