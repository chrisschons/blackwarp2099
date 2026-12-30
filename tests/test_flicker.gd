extends GdUnitTestSuite
## Nothing is drawn somewhere it never was: shots keep their own place when others go, and an enemy that jumps
## isn't smoothed between the two places (plans/flicker-speed-tests.md FS1).

const PLAY: PackedScene = preload("res://game/play.tscn")


func _bullets() -> Bullets:
	var play: Node = auto_free(PLAY.instantiate())
	add_child(play)
	var bullets: Bullets = Combat.current.bullets
	bullets.set_physics_process(false)
	Combat.current.player.set_physics_process(false)
	return bullets


func test_shots_are_placed_by_us_not_the_engine() -> void:
	var bullets: Bullets = _bullets()
	assert_bool((bullets.get_child(0) as MultiMeshInstance2D).is_physics_interpolated()).is_false()


func test_a_shot_is_shown_between_its_own_ticks() -> void:
	var bullets: Bullets = _bullets()
	var spiral: ProjectileDef = load("res://content/projectiles/foe_spiral.tres")
	var at: Vector2 = Combat.current.player.position + Vector2(300, 0)
	bullets.add(spiral, at, Vector2(0, -200), null, null, true)
	assert_vector(bullets.shown_at(0, 0.3)).is_equal(at)  # new: right where it's fired
	bullets._step(0.1)
	assert_vector(bullets.shown_at(0, 0.0)).is_equal_approx(at, Vector2(0.01, 0.01))
	assert_vector(bullets.shown_at(0, 0.5)).is_equal_approx(at + Vector2(0, -10), Vector2(0.01, 0.01))
	assert_vector(bullets.shown_at(0, 1.0)).is_equal_approx(at + Vector2(0, -20), Vector2(0.01, 0.01))


func test_a_shot_that_goes_leaves_the_others_where_they_are() -> void:
	var bullets: Bullets = _bullets()
	var spiral: ProjectileDef = load("res://content/projectiles/foe_spiral.tres")
	var p: Vector2 = Combat.current.player.position
	for i: int in 3:
		bullets.add(spiral, p + Vector2(200 + 200 * i, 0), Vector2(0, -200), null, null, true)
	bullets._step(0.05)
	bullets._remove(0)  # the last one takes its row
	assert_int(bullets._was.size()).is_equal(2)
	for f: float in [0.0, 0.5, 1.0]:
		assert_vector(bullets.shown_at(0, f)).is_equal_approx(p + Vector2(600, -10.0 * f), Vector2(0.01, 0.01))
		assert_vector(bullets.shown_at(1, f)).is_equal_approx(p + Vector2(400, -10.0 * f), Vector2(0.01, 0.01))


func test_a_jump_is_not_a_move() -> void:
	assert_bool(Enemy.jumped(Vector2.ZERO, Vector2(12, 0))).is_false()  # the wyrm's fastest sweep: about 11 px
	assert_bool(Enemy.jumped(Vector2.ZERO, Vector2(300, 0))).is_true()


func test_the_warp_wyrm_is_shown_between_its_own_ticks() -> void:
	var e: Enemy = auto_free(Enemy.new())
	e.position = Vector2(100, 0)
	e.parts = PackedVector2Array([Vector2(50, 0)])
	e.state.was = PackedVector2Array([Vector2(90, 0), Vector2(40, 0)])
	assert_array(Array(WarpWyrmBrain.shown(e, 0.5))).is_equal([Vector2(95, 0), Vector2(45, 0)])
	e.state.was = PackedVector2Array()  # just out: nothing to come from
	assert_array(Array(WarpWyrmBrain.shown(e, 0.5))).is_equal([Vector2(100, 0), Vector2(50, 0)])


func test_a_shot_lights_the_wyrm_only_where_it_hits() -> void:
	var e: Enemy = auto_free(Enemy.new())
	e.parts = PackedVector2Array([Vector2(100, 0), Vector2(200, 0), Vector2(300, 0)])
	e.part_radius = PackedFloat32Array([40, 40, 40])
	e.flash = 0.07
	assert_float(WarpWyrmBrain.lit_of(e, 2)).is_between(0.1, 0.5)  # a blast: all of it, faintly
	e.flash_at(Vector2(205, 30))
	assert_int(e.flash_part).is_equal(1)
	assert_float(WarpWyrmBrain.lit_of(e, 1)).is_equal(1.0)
	assert_float(WarpWyrmBrain.lit_of(e, -1)).is_equal(0.0)
	e.flash_at(Vector2(5, 0))
	assert_int(e.flash_part).is_equal(-1)
	e.flash = 0.0
	assert_float(WarpWyrmBrain.lit_of(e, -1)).is_equal(0.0)
