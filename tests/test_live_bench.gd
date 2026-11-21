extends GdUnitTestSuite
## Live, the Workshop's bench (WS2): the Spread fires at its dummy row, the numbers count up, the
## row comes back after it dies, and A/B runs a second lane with its own numbers.


func test_spread_kills_rows_and_counts() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tools/workshop/live.tscn")
	var live: WorkshopLive = runner.scene()
	live._config.count = 1
	live._apply()
	await runner.simulate_frames(240, 16)  # ~4 s
	var a: BenchStats = live._lanes[0].stats
	assert_float(a.damage).is_greater(0.0)
	assert_int(a.kills).is_greater(0)
	assert_int(a.rounds.size()).override_failure_message("no row killed in 4 s").is_greater(0)
	assert_bool(live._lanes[1].player.visible).is_false()  # no B without A/B


func test_ab_runs_two_lanes() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tools/workshop/live.tscn")
	var live: WorkshopLive = runner.scene()
	live._config.a = "res://content/weapons/spread.tres"
	live._config.b = "res://content/weapons/spread.tres"
	live._config.ab = true
	live._apply()
	await runner.simulate_frames(240, 16)
	var a: BenchStats = live._lanes[0].stats
	var b: BenchStats = live._lanes[1].stats
	assert_float(a.damage).is_greater(0.0)
	assert_float(b.damage).is_greater(0.0)
	assert_str(live._lanes[1].weapons[0].resource_path).is_equal("res://content/weapons/spread.tres")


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
	assert_bool((live._lanes[0].player as Player).dead).is_false()
	live._clear_lab()
	assert_int(live._lab.size()).is_equal(0)
	def.brain.speed = old_speed  # (the cached def is shared with other tests)
	def.radius = 9.0
