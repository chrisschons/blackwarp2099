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
