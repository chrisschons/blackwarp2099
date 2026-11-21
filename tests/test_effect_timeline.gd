extends GdUnitTestSuite
## The effect workspace's timeline (WS3): bars, tails, the loop length, and dragging.


func _layer(kind: EffectLayer.Kind) -> EffectLayer:
	var L: EffectLayer = EffectLayer.new()
	L.kind = kind
	return L


func test_burst_emitter_is_a_point_with_a_tail() -> void:
	var L: EffectLayer = _layer(EffectLayer.Kind.EMITTER)
	L.burst = 20
	L.at = 0.1
	L.life = 0.4
	L.life_plus = 0.2
	assert_that(EffectTimeline.bar(L)).is_equal(Vector2(0.1, 0.1))
	assert_float(EffectTimeline.tail(L)).is_equal_approx(0.6, 0.0001)
	assert_bool(EffectTimeline.runs(L)).is_false()


func test_steady_emitter_and_shader_run_for_their_duration() -> void:
	var e: EffectLayer = _layer(EffectLayer.Kind.EMITTER)
	e.rate = 30.0
	e.duration = 0.5
	assert_that(EffectTimeline.bar(e)).is_equal(Vector2(0.0, 0.5))
	var s: EffectLayer = _layer(EffectLayer.Kind.SHADER)
	s.at = 0.2
	assert_that(EffectTimeline.bar(s)).is_equal(Vector2(0.2, 1.2))  # no duration: 1 s, as Fx does


func test_length_is_the_last_thing_fading() -> void:
	var def: EffectDef = EffectDef.new()
	var a: EffectLayer = _layer(EffectLayer.Kind.EMITTER)
	a.burst = 5
	a.life = 0.3
	var b: EffectLayer = _layer(EffectLayer.Kind.SHAPE)
	b.at = 0.4
	b.life = 0.5
	def.layers = [a, b]
	assert_float(EffectTimeline.length(def)).is_equal_approx(0.9, 0.0001)


func test_dragging_snaps_and_clamps() -> void:
	assert_float(EffectTimeline.moved(0.1, 0.0234)).is_equal_approx(0.12, 0.0001)
	assert_float(EffectTimeline.moved(0.1, -0.5)).is_equal(0.0)
	assert_float(EffectTimeline.stretched(0.3, 0.111)).is_equal_approx(0.41, 0.0001)
	assert_float(EffectTimeline.stretched(0.3, -1.0)).is_equal(EffectTimeline.MIN_DURATION)


func test_every_effect_has_a_length() -> void:
	for p: String in WorkshopLibrary.files_in("res://content/effects", "tres"):
		var def: EffectDef = load(p)
		assert_float(EffectTimeline.length(def)).override_failure_message(p).is_greater(0.0)
