extends GdUnitTestSuite
## Redraw.once, effects stepping once a frame, and the enemy shots' fast path and outline.

const PLAY: PackedScene = preload("res://game/play.tscn")


func test_redraw_once_a_frame() -> void:
	var item: Node2D = auto_free(Node2D.new())
	var drawn: Array[int] = [0]
	item.draw.connect(func() -> void: drawn[0] += 1)
	add_child(item)
	await get_tree().process_frame
	await get_tree().process_frame
	drawn[0] = 0
	var before: int = Redraw.waiting()
	for i: int in 5:
		Redraw.once(item)
	assert_int(Redraw.waiting()).is_equal(before + 1)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_int(drawn[0]).is_equal(1)
	Redraw.once(item)  # freed before its turn: skipped
	item.free()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_int(Redraw.waiting()).is_equal(0)


func test_plain_shots() -> void:
	var spiral: ProjectileDef = load("res://content/projectiles/foe_spiral.tres")
	assert_bool(Bullets.is_plain(spiral)).is_true()
	assert_bool(Bullets.is_plain(load("res://content/projectiles/foe_bomb.tres"))).is_false()  # falls
	assert_bool(Bullets.is_plain(load("res://content/projectiles/boomerang.tres"))).is_false()
	assert_bool(Bullets.is_plain(load("res://content/projectiles/drill.tres"))).is_false()


func test_enemy_shot_flies_hits_and_shows_its_outline() -> void:
	var play: Node = auto_free(PLAY.instantiate())
	add_child(play)
	var combat: Combat = Combat.current
	var bullets: Bullets = combat.bullets
	bullets.set_physics_process(false)
	combat.player.set_physics_process(false)
	var spiral: ProjectileDef = load("res://content/projectiles/foe_spiral.tres")
	var at: Vector2 = combat.player.position + Vector2(100, 0)
	bullets.add(spiral, at, Vector2(-200, 0), null, null, true)
	bullets._step(0.1)
	assert_vector(bullets._pos[0]).is_equal_approx(at + Vector2(-20, 0), Vector2(0.01, 0.01))
	bullets._fill_multimesh()
	assert_int(bullets._mm.visible_instance_count).is_equal(3)  # the dark edge, its own outline, then the dot
	for k: int in 2:
		var o: int = k * Bullets.FLOATS + 8
		var c: Color = Color(bullets._buf[o], bullets._buf[o + 1], bullets._buf[o + 2])
		assert_bool(c.is_equal_approx([Fx.INK, spiral.outline_color][k])).is_true()
	for i: int in 10:
		bullets._step(0.05)
	assert_int(bullets.count()).is_equal(0)  # it hit the player
	assert_float(combat.player.hurt).is_greater(0.0)


func test_long_frames_step_effects_in_pieces() -> void:
	var fx: Fx = auto_free(Fx.new())
	add_child(fx)
	fx.set_process(false)
	fx._process(0.2)
	assert_float(fx._t).is_equal_approx(Fx.STEP_MAX * Fx.STEPS_MAX, 0.0001)
	fx._process(1.0 / 60.0)
	assert_float(fx._t).is_equal_approx(Fx.STEP_MAX * Fx.STEPS_MAX + 1.0 / 60.0, 0.0001)
