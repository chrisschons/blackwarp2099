extends GdUnitTestSuite
## The afterimage doesn't hitch on the first boost: one shared shader for the session, and the
## whole ghost pool built at load.


## A parent with one sprite and one polygon (what the rigs are made of) and an Afterimage.
func _rig() -> Node2D:
	var parent: Node2D = Node2D.new()
	var spr: Sprite2D = Sprite2D.new()
	spr.texture = PlaceholderTexture2D.new()
	parent.add_child(spr)
	var poly: Polygon2D = Polygon2D.new()
	poly.polygon = PackedVector2Array([Vector2.ZERO, Vector2(10, 0), Vector2(0, 10)])
	parent.add_child(poly)
	var ai: Afterimage = Afterimage.new()
	parent.add_child(ai)
	parent.move_child(ai, 0)
	add_child(parent)
	auto_free(parent)
	return parent


func test_shader_is_shared_between_afterimages() -> void:
	var a: Afterimage = _rig().get_child(0)
	var b: Afterimage = _rig().get_child(0)
	assert_object((a.material as ShaderMaterial).shader).is_same((b.material as ShaderMaterial).shader)


func test_flat_and_additive_get_their_own_shaders() -> void:
	assert_object(Afterimage._shader_for(true, false)).is_same(Afterimage._shader_for(true, false))
	assert_object(Afterimage._shader_for(true, false)).is_not_same(Afterimage._shader_for(false, false))
	assert_object(Afterimage._shader_for(true, false)).is_not_same(Afterimage._shader_for(true, true))


func test_pool_is_built_at_load() -> void:
	var ai: Afterimage = _rig().get_child(0)
	await await_idle_frame()
	for g: Node2D in ai._groups:
		assert_int(g.get_child_count()).is_equal(2)
		assert_bool(g.get_child(0) is Sprite2D).is_true()
		assert_bool(g.get_child(1) is Polygon2D).is_true()


func test_warm_up_ghost_is_faint_and_then_hidden() -> void:
	var ai: Afterimage = _rig().get_child(0)
	await await_idle_frame()
	var g0: Node2D = ai._groups[0]
	assert_float(g0.modulate.a).is_less_equal(Afterimage.WARM_ALPHA)
	await await_idle_frame()
	await await_idle_frame()
	assert_bool(g0.visible).is_false()


func test_first_boost_makes_no_new_nodes() -> void:
	var ai: Afterimage = _rig().get_child(0)
	await await_idle_frame()
	var before: int = 0
	for g: Node2D in ai._groups:
		before += g.get_child_count()
	ai.emitting = true
	for i in ai._groups.size():
		ai._spawn()
	var after: int = 0
	for g: Node2D in ai._groups:
		after += g.get_child_count()
	assert_int(after).is_equal(before)
