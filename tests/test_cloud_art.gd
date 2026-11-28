extends GdUnitTestSuite
## plans/cloud-art.md CA1: painted clouds' maths (CloudArt) and the packed cumulus.

const PACKED: String = "res://img/clouds/cumulus.png"


func test_tone_cover_full_tone_covers_every_dot() -> void:
	for r: float in [0.0, 0.3, 0.7, 0.99, 1.0]:
		assert_float(CloudArt.tone_cover(1.0, r)).is_equal(1.0)
		assert_float(CloudArt.tone_cover(0.0, r)).is_equal(0.0)


func test_tone_cover_grows_with_tone() -> void:
	var last: float = -1.0
	for t: float in [0.1, 0.3, 0.5, 0.7, 0.9]:
		var n: float = 0.0
		for i: int in 100:
			n += CloudArt.tone_cover(t, float(i) / 100.0)
		assert_float(n).is_greater(last)
		last = n


func test_tone_bias_keeps_the_ends() -> void:
	for b: float in [-0.3, 0.0, 0.3]:
		assert_float(CloudArt.tone_value(0.0, b)).is_equal(0.0)
		assert_float(CloudArt.tone_value(1.0, b)).is_equal(1.0)
	assert_float(CloudArt.tone_value(0.5, 0.08)).is_greater(0.5)


func test_pick_art_is_stable_and_in_range() -> void:
	for s: int in [0, 1, 7, 12345, -3]:
		var i: int = CloudArt.pick_art(s, 3)
		assert_int(i).is_between(0, 2)
		assert_int(CloudArt.pick_art(s, 3)).is_equal(i)
	assert_int(CloudArt.pick_art(5, 0)).is_equal(-1)


func test_flip_for_tail() -> void:
	assert_bool(CloudArt.flip_for(CloudDef.ArtTail.RIGHT, -1)).is_true()
	assert_bool(CloudArt.flip_for(CloudDef.ArtTail.RIGHT, 1)).is_false()
	assert_bool(CloudArt.flip_for(CloudDef.ArtTail.LEFT, 1)).is_true()
	assert_bool(CloudArt.flip_for(CloudDef.ArtTail.NONE, 1)).is_false()
	assert_bool(CloudArt.flip_for(CloudDef.ArtTail.NONE, -1)).is_false()


func test_art_width_scales() -> void:
	var tex: ImageTexture = ImageTexture.create_from_image(Image.create(400, 100, false, Image.FORMAT_RGBA8))
	var d: CloudDef = CloudDef.new()
	d.art_scale = 0.5
	assert_float(CloudArt.art_width(d, tex)).is_equal(200.0)
	d.art_scale = 2.0
	assert_float(CloudArt.art_width(d, tex)).is_equal(800.0)
	assert_float(CloudArt.art_width(d, null)).is_equal(0.0)


func test_compose_full_ink_is_the_ink() -> void:
	var cols: Dictionary = { "body": Color.WHITE, "tone": Color(0.7, 0.7, 0.8), "under": Color(1, 0.5, 0.4),
		"ink": Color(0.05, 0.0, 0.1), "tint": Color(0.5, 0.6, 0.9) }
	for tone: float in [0.0, 0.5, 1.0]:
		var c: Color = CloudArt.compose(1.0, tone, 0.5, cols)
		assert_bool(c.is_equal_approx(Color(0.05, 0.0, 0.1))).is_true()
	assert_bool(CloudArt.compose(0.0, 0.0, 0.0, { "body": Color.WHITE, "tone": Color.GRAY, "under": Color.RED,
		"ink": Color.BLACK }).is_equal_approx(Color.WHITE)).is_true()


func test_under_k_bottom_and_top() -> void:
	for r: float in [0.0, 0.5, 0.99]:
		assert_float(CloudArt.under_k(0.0, 0.2, 0.1, r)).is_equal(1.0)
		assert_float(CloudArt.under_k(0.31, 0.2, 0.1, r)).is_equal(0.0)


func test_rim_facing() -> void:
	assert_float(CloudArt.rim_facing(Vector2.LEFT, Vector2.RIGHT)).is_equal(0.0)
	assert_float(CloudArt.rim_facing(Vector2.RIGHT, Vector2.RIGHT)).is_equal(1.0)


## The packed cumulus: no ink outside the silhouette, and the tone has a feathered edge.
func test_packed_cumulus() -> void:
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(PACKED))
	assert_object(img).is_not_null()
	img.convert(Image.FORMAT_RGBA8)
	var stray: int = 0
	var soft: int = 0
	for y: int in range(0, img.get_height(), 3):
		for x: int in range(0, img.get_width(), 3):
			var c: Color = img.get_pixel(x, y)
			if c.a == 0.0 and c.r > 0.0:
				stray += 1
			if c.g > 0.05 and c.g < 0.95:
				soft += 1
	assert_int(stray).is_equal(0)
	assert_int(soft).is_greater(100)


## A cloud is its image × art_scale, and reshape (the breathing) only moves the tone bias.
func test_cloud_size_and_breathing() -> void:
	var c: Cloud = auto_free(Cloud.new()) as Cloud
	c.def = load("res://content/clouds/cumulus_art.tres") as CloudDef
	add_child(c)
	var tex: Texture2D = c.def.art[0]
	assert_float(c.width()).is_equal_approx(float(tex.get_width()) * c.def.art_scale, 0.001)
	var before: float = float(c.material_of().get_shader_parameter(&"tone_bias"))
	c.reshape(3.0)
	var after: float = float(c.material_of().get_shader_parameter(&"tone_bias"))
	assert_float(absf(after - before)).is_greater(0.0)
	assert_float(absf(after - c.def.tone_bias)).is_less_equal(CloudArt.BREATHE + 0.0001)
	assert_float(c.width()).is_equal_approx(float(tex.get_width()) * c.def.art_scale, 0.001)


func test_tone_opacity_fades_tone_toward_body() -> void:
	var cols: Dictionary = { "body": Color.WHITE, "tone": Color(0.6, 0.6, 0.6), "under": Color.RED, "ink": Color.BLACK }
	assert_bool(CloudArt.compose(0.0, 1.0, 0.0, cols).is_equal_approx(Color(0.6, 0.6, 0.6))).is_true()
	cols["tone_opacity"] = 0.0
	assert_bool(CloudArt.compose(0.0, 1.0, 0.0, cols).is_equal_approx(Color.WHITE)).is_true()
	cols["tone_opacity"] = 0.5
	assert_float(CloudArt.compose(0.0, 1.0, 0.0, cols).r).is_equal_approx(0.8, 0.001)


func test_state_mix() -> void:
	var d: Color = Color.WHITE
	var s: Color = Color(1, 0.5, 0.2)
	var n: Color = Color(0.1, 0.1, 0.3)
	assert_bool(CloudArt.state_mix(d, s, n, 0.0, 0.0).is_equal_approx(d)).is_true()
	assert_bool(CloudArt.state_mix(d, s, n, 1.0, 0.0).is_equal_approx(s)).is_true()
	assert_bool(CloudArt.state_mix(d, s, n, 0.0, 1.0).is_equal_approx(n)).is_true()
	assert_bool(CloudArt.state_mix(d, s, n, 0.5, 0.5).is_equal_approx(Color(0.55, 0.3, 0.25))).is_true()
	# Night is capped so the weights never pass 1.
	assert_bool(CloudArt.state_mix(d, s, n, 1.0, 1.0).is_equal_approx(s)).is_true()


## The cycle's look says which state the clouds are in: day at noon, sunset at the dusk key, night
## at the night key, halfway between dusk and night.
func test_cycle_gives_cloud_states() -> void:
	var cyc: DayCycleDef = DayCycleDef.main()
	var base: AtmosphereDef = AtmosphereDef.new()
	var noon: AtmosphereDef = cyc.look_at(12.5, base)
	assert_float(noon.cloud_sunset).is_equal(0.0)
	assert_float(noon.cloud_night).is_equal(0.0)
	assert_float(cyc.look_at(18.5, base).cloud_sunset).is_equal_approx(1.0, 0.001)
	assert_float(cyc.look_at(21.0, base).cloud_night).is_equal_approx(1.0, 0.001)
	var mid: AtmosphereDef = cyc.look_at(19.75, base)
	assert_float(mid.cloud_sunset).is_equal_approx(0.5, 0.01)
	assert_float(mid.cloud_night).is_equal_approx(0.5, 0.01)


func test_def_makes_missing_states() -> void:
	var d: CloudDef = CloudDef.new()
	assert_object(d.state(&"sunset")).is_not_null()
	assert_object(d.sunset).is_same(d.state(&"sunset"))
