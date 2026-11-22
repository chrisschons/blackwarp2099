extends GdUnitTestSuite
## Demo, the Workshop's bench (WS2, WS-R1): the Spread fires at its dummy row, the numbers count up,
## the row comes back after it dies; walls hold everything in; Surge and pause are the Workshop's.


func test_spread_kills_rows_and_counts() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tools/workshop/demo.tscn")
	var demo: WorkshopDemo = runner.scene()
	demo._config.count = 1
	demo._apply()
	await runner.simulate_frames(240, 16)  # ~4 s
	var a: BenchStats = demo._lane.stats
	assert_float(a.damage).is_greater(0.0)
	assert_int(a.kills).is_greater(0)
	assert_int(a.rounds.size()).override_failure_message("no row killed in 4 s").is_greater(0)


func test_arena_is_the_view_with_walls() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tools/workshop/demo.tscn")
	var demo: WorkshopDemo = runner.scene()
	var want: Vector2 = DemoView.arena_for(demo.get_viewport().get_visible_rect().size, WorkshopDemo.UNITS)
	assert_vector(demo.size).is_equal(want)
	assert_bool(demo.solids.has_point_fast(Vector2(4, 4))).is_true()  # a wall at each edge
	assert_bool(demo.solids.has_point_fast(demo.size - Vector2(4, 4))).is_true()
	assert_bool(demo.solids.has_point_fast(demo.size / 2.0)).is_false()
	assert_bool(Rect2(Vector2.ZERO, demo.size).has_point((demo._lane.player as Player).position)).is_true()


func test_dragged_and_stray_bodies_stay_inside() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tools/workshop/demo.tscn")
	var demo: WorkshopDemo = runner.scene()
	demo._config.rows = false
	demo._config.auto = false
	demo._apply()
	demo._spawn_lab("res://content/enemies/chaser.tres", 1)
	var e: Enemy = demo._lab[0]
	e.vel = Vector2(300, 0)
	demo._move_body(e, Vector2(-500, demo.size.y / 2.0))  # dragged past the left wall
	assert_float(e.position.x).is_equal(WorkshopDemo.WALL + e.def.radius)
	assert_vector(e.vel).is_equal(Vector2.ZERO)
	var p: Player = demo._lane.player
	demo._move_body(p, Vector2(300, 400))
	assert_vector(p._fixed_at).is_equal(Vector2(300, 400))  # the fixed player stays where it's put
	await runner.simulate_frames(5, 16)
	assert_vector(p.position).is_equal(Vector2(300, 400))
	e.position = Vector2(demo.size.x + 200.0, 300.0)  # strayed out (a brain that ignores walls)
	await runner.simulate_frames(2, 16)
	assert_float(e.position.x).is_less_equal(demo.size.x - WorkshopDemo.WALL - e.def.radius)


func test_surge_holds_while_on_and_never_starts_itself() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tools/workshop/demo.tscn")
	var demo: WorkshopDemo = runner.scene()
	var old_time: float = Tune.surge_time
	Tune.surge_time = 0.3
	demo.set_surge(true)
	await runner.simulate_frames(60, 16)  # ~1 s, over three times its length
	assert_bool(Run.surging).is_true()
	demo.set_surge(false)
	assert_bool(Run.surging).is_false()
	demo._config.count = 3
	demo._apply()
	await runner.simulate_frames(180, 16)  # kills would fill the meter
	assert_float(Run.surge).is_equal(0.0)
	assert_bool(Run.surging).is_false()
	Tune.surge_time = old_time


func test_pause_and_step() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tools/workshop/demo.tscn")
	var demo: WorkshopDemo = runner.scene()
	# (no simulate_frames while paused: its timers don't run at time scale 0)
	demo.set_paused(true)
	assert_float(Engine.time_scale).is_equal(0.0)
	var t0: float = demo._t
	demo.step()
	assert_float(Engine.time_scale).is_equal(1.0)  # one frame on...
	for i: int in 3:
		await get_tree().process_frame
	assert_float(Engine.time_scale).is_equal(0.0)  # ...then paused again
	assert_float(demo._t).is_greater(t0)
	var t1: float = demo._t
	for i: int in 3:
		await get_tree().process_frame
	assert_float(demo._t).is_equal(t1)  # nothing moves while paused
	demo.set_paused(false)
	assert_float(Engine.time_scale).is_equal(1.0)


func test_enemy_workspace_spawns_and_tunes_in_demo() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tools/workshop/demo.tscn")
	var demo: WorkshopDemo = runner.scene()
	demo._config.rows = false
	demo._config.auto = false
	demo._apply()
	demo._spawn_lab("res://content/enemies/chaser.tres", 5)
	await runner.simulate_frames(10, 16)
	assert_int(demo._lab.size()).is_equal(5)
	var def: EnemyDef = load("res://content/enemies/chaser.tres")
	var old_speed: float = def.brain.speed
	demo._tune({ "path": "res://content/enemies/chaser.tres", "def": { "radius": 12.0 }, "brain": { "speed": 420.0 } })
	assert_float(((demo._lab[0] as Enemy).def.brain as EnemyBrain).speed).is_equal(420.0)  # the spawned ones share it
	assert_float((demo._lab[0] as Enemy).def.radius).is_equal(12.0)
	await runner.simulate_frames(60, 16)
	assert_int((demo._trails as Dictionary).size()).is_greater(0)
	assert_bool((demo._lane.player as Player).dead).is_false()
	demo._clear_lab()
	assert_int(demo._lab.size()).is_equal(0)
	def.brain.speed = old_speed  # (the cached def is shared with other tests)
	def.radius = 9.0


## The Workshop's messages, as they arrive (setup's Dictionary used to crash the toggle parsing).
func test_messages_from_the_workshop() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tools/workshop/demo.tscn")
	var demo: WorkshopDemo = runner.scene()
	assert_bool(demo._on_message("workshop:setup", [{ "weapon": "res://content/weapons/spread.tres", "surge": false }])).is_true()
	assert_str((demo._lane.weapons[0] as WeaponDef).resource_path).is_equal("res://content/weapons/spread.tres")
	demo._on_message("workshop:surge", [true])
	assert_bool(Run.surging).is_true()
	demo._on_message("workshop:surge", [false])
	assert_bool(Run.surging).is_false()
	demo._on_message("workshop:pause", [true])
	assert_float(Engine.time_scale).is_equal(0.0)
	demo._on_message("workshop:pause", [false])
	assert_float(Engine.time_scale).is_equal(1.0)
	demo._on_message("workshop:fit", [])
	assert_bool(demo.cam.fitted).is_true()
