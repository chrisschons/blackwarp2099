extends GdUnitTestSuite
## Live, the Workshop's bench (WS2, WS-R1): the Spread fires at its dummy row, the numbers count up,
## the row comes back after it dies; walls hold everything in; Surge and pause are the Workshop's.


func test_spread_kills_rows_and_counts() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tools/workshop/live.tscn")
	var live: WorkshopLive = runner.scene()
	live._config.count = 1
	live._apply()
	await runner.simulate_frames(240, 16)  # ~4 s
	var a: BenchStats = live._lane.stats
	assert_float(a.damage).is_greater(0.0)
	assert_int(a.kills).is_greater(0)
	assert_int(a.rounds.size()).override_failure_message("no row killed in 4 s").is_greater(0)


func test_arena_is_the_view_with_walls() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tools/workshop/live.tscn")
	var live: WorkshopLive = runner.scene()
	var want: Vector2 = LiveView.arena_for(live.get_viewport().get_visible_rect().size, WorkshopLive.UNITS)
	assert_vector(live.size).is_equal(want)
	assert_bool(live.solids.has_point_fast(Vector2(4, 4))).is_true()  # a wall at each edge
	assert_bool(live.solids.has_point_fast(live.size - Vector2(4, 4))).is_true()
	assert_bool(live.solids.has_point_fast(live.size / 2.0)).is_false()
	assert_bool(Rect2(Vector2.ZERO, live.size).has_point((live._lane.player as Player).position)).is_true()


func test_dragged_and_stray_bodies_stay_inside() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tools/workshop/live.tscn")
	var live: WorkshopLive = runner.scene()
	live._config.rows = false
	live._config.auto = false
	live._apply()
	live._spawn_lab("res://content/enemies/chaser.tres", 1)
	var e: Enemy = live._lab[0]
	e.vel = Vector2(300, 0)
	live._move_body(e, Vector2(-500, live.size.y / 2.0))  # dragged past the left wall
	assert_float(e.position.x).is_equal(WorkshopLive.WALL + e.def.radius)
	assert_vector(e.vel).is_equal(Vector2.ZERO)
	var p: Player = live._lane.player
	live._move_body(p, Vector2(300, 400))
	assert_vector(p._fixed_at).is_equal(Vector2(300, 400))  # the fixed player stays where it's put
	await runner.simulate_frames(5, 16)
	assert_vector(p.position).is_equal(Vector2(300, 400))
	e.position = Vector2(live.size.x + 200.0, 300.0)  # strayed out (a brain that ignores walls)
	await runner.simulate_frames(2, 16)
	assert_float(e.position.x).is_less_equal(live.size.x - WorkshopLive.WALL - e.def.radius)


func test_surge_holds_while_on_and_never_starts_itself() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tools/workshop/live.tscn")
	var live: WorkshopLive = runner.scene()
	var old_time: float = Tune.surge_time
	Tune.surge_time = 0.3
	live.set_surge(true)
	await runner.simulate_frames(60, 16)  # ~1 s, over three times its length
	assert_bool(Run.surging).is_true()
	live.set_surge(false)
	assert_bool(Run.surging).is_false()
	live._config.count = 3
	live._apply()
	await runner.simulate_frames(180, 16)  # kills would fill the meter
	assert_float(Run.surge).is_equal(0.0)
	assert_bool(Run.surging).is_false()
	Tune.surge_time = old_time


func test_pause_and_step() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tools/workshop/live.tscn")
	var live: WorkshopLive = runner.scene()
	# (no simulate_frames while paused: its timers don't run at time scale 0)
	live.set_paused(true)
	assert_float(Engine.time_scale).is_equal(0.0)
	var t0: float = live._t
	live.step()
	assert_float(Engine.time_scale).is_equal(1.0)  # one frame on...
	for i: int in 3:
		await get_tree().process_frame
	assert_float(Engine.time_scale).is_equal(0.0)  # ...then paused again
	assert_float(live._t).is_greater(t0)
	var t1: float = live._t
	for i: int in 3:
		await get_tree().process_frame
	assert_float(live._t).is_equal(t1)  # nothing moves while paused
	live.set_paused(false)
	assert_float(Engine.time_scale).is_equal(1.0)


func test_enemy_workspace_spawns_and_tunes_live() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tools/workshop/live.tscn")
	var live: WorkshopLive = runner.scene()
	live._config.rows = false
	live._config.auto = false
	live._apply()
	live._spawn_lab("res://content/enemies/chaser.tres", 5)
	await runner.simulate_frames(10, 16)
	assert_int(live._lab.size()).is_equal(5)
	var def: EnemyDef = load("res://content/enemies/chaser.tres")
	var old_speed: float = def.brain.speed
	live._tune({ "path": "res://content/enemies/chaser.tres", "def": { "radius": 12.0 }, "brain": { "speed": 420.0 } })
	assert_float(((live._lab[0] as Enemy).def.brain as EnemyBrain).speed).is_equal(420.0)  # the spawned ones share it
	assert_float((live._lab[0] as Enemy).def.radius).is_equal(12.0)
	await runner.simulate_frames(60, 16)
	assert_int((live._trails as Dictionary).size()).is_greater(0)
	assert_bool((live._lane.player as Player).dead).is_false()
	live._clear_lab()
	assert_int(live._lab.size()).is_equal(0)
	def.brain.speed = old_speed  # (the cached def is shared with other tests)
	def.radius = 9.0
