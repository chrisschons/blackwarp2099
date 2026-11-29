extends GdUnitTestSuite
## The planet core (plans/planet-core.md): looping (Area.nearest_copy, the player's wrap), the
## CoreField generator, and later the tendrils, crossings, pulse and gravity.

const EPS: float = 0.001
const SIZE: Vector2 = Vector2(8640, 3240)
const ROCKS: Array[String] = ["res://areas/terrain/float_rock_001.tscn", "res://areas/terrain/float_rock_002.tscn"]


# ---------------- PC1: looping ----------------

func test_nearest_copy_is_within_half_a_size_of_the_camera() -> void:
	var cams: Array[Vector2] = [Vector2(10, 10), Vector2(8600, 3200), Vector2(4320, 1620), Vector2(-300, 3500)]
	var pts: Array[Vector2] = [Vector2(8630, 5), Vector2(5, 3230), Vector2(4000, 100), Vector2(0, 0)]
	for c: Vector2 in cams:
		for p: Vector2 in pts:
			var q: Vector2 = Area.nearest_copy(p, c, SIZE)
			assert_float(absf(q.x - c.x)).is_less_equal(SIZE.x / 2.0 + EPS)
			assert_float(absf(q.y - c.y)).is_less_equal(SIZE.y / 2.0 + EPS)
			# A copy: off by whole sizes.
			var k: Vector2 = (q - p) / SIZE
			assert_float(absf(k.x - roundf(k.x))).is_less(EPS)
			assert_float(absf(k.y - roundf(k.y))).is_less(EPS)


func test_nearest_copy_across_the_seam() -> void:
	assert_vector(Area.nearest_copy(Vector2(8630, 100), Vector2(20, 100), SIZE)).is_equal_approx(Vector2(-10, 100), Vector2(EPS, EPS))
	assert_vector(Area.nearest_copy(Vector2(100, 10), Vector2(100, 3230), SIZE)).is_equal_approx(Vector2(100, 3250), Vector2(EPS, EPS))


func test_wrapping_the_player_keeps_its_place_on_screen() -> void:
	var cam: Vector2 = Vector2(8500, 3100)
	var player: Vector2 = Vector2(8650, 3250)  # just past the corner
	var wrapped: Vector2 = Area.wrap_point(player, SIZE)
	assert_vector(wrapped).is_equal_approx(Vector2(10, 10), Vector2(EPS, EPS))
	var step: Vector2 = wrapped - player
	var cam2: Vector2 = cam + step  # the camera shifts by the same step (Area.looped)
	assert_vector(wrapped - cam2).is_equal_approx(player - cam, Vector2(EPS, EPS))


func test_solids_wrap_points_in_a_loop() -> void:
	var s: Solids = Solids.new()
	s.add(PackedVector2Array([Vector2(100, 100), Vector2(200, 100), Vector2(200, 200), Vector2(100, 200)]))
	s.wrap = SIZE
	s.bake(SIZE)
	assert_bool(s.has_point_fast(Vector2(150, 150) + SIZE)).is_true()
	assert_bool(s.has_point(Vector2(150, 150) - SIZE)).is_true()
	var out: Vector2 = s.push_out(Vector2(110, 150) + Vector2(SIZE.x, 0), 20.0)
	assert_float(out.x).is_less(100.0 + SIZE.x)


# ---------------- PC1: the generator ----------------

func _field(sd: int) -> CoreField:
	var f: CoreField = auto_free(CoreField.new())
	var pool: Array[PackedScene] = []
	for r: String in ROCKS:
		pool.append(load(r))
	f.landmarks = pool
	f.seed = sd
	return f


func test_same_seed_same_landmarks() -> void:
	var a: Array[Dictionary] = _field(42).plan_landmarks()
	var b: Array[Dictionary] = _field(42).plan_landmarks()
	assert_int(a.size()).is_greater(0)
	assert_int(a.size()).is_equal(b.size())
	for i: int in a.size():
		assert_vector(a[i].p).is_equal(b[i].p)
		assert_float(a[i].depth).is_equal(b[i].depth)
		assert_int(a[i].scene).is_equal(b[i].scene)


func test_another_seed_other_landmarks() -> void:
	var a: Array[Dictionary] = _field(42).plan_landmarks()
	var b: Array[Dictionary] = _field(43).plan_landmarks()
	var same: bool = a.size() == b.size()
	if same:
		for i: int in a.size():
			if a[i].p != b[i].p:
				same = false
				break
	assert_bool(same).is_false()


func test_landmarks_keep_their_gap_round_the_loop() -> void:
	var f: CoreField = _field(7)
	var a: Array[Dictionary] = f.plan_landmarks()
	for i: int in a.size():
		for j: int in range(i + 1, a.size()):
			var d: float = Area.nearest_copy(a[j].p, a[i].p, SIZE).distance_to(a[i].p)
			assert_float(d).is_greater_equal(f.landmark_gap - EPS)


func test_the_projection_matches_a_decor_layer() -> void:
	# At the play layer, scale 1 and points stay put; behind, smaller and pulled to the camera.
	assert_float(CoreField.scale_at(0.0, 810.0)).is_equal_approx(1.0, EPS)
	var c: Vector2 = Vector2(500, 500)
	assert_vector(CoreField.project(Vector2(900, 300), c, 1.0)).is_equal_approx(Vector2(900, 300), Vector2(EPS, EPS))
	var k: float = CoreField.scale_at(-1000.0, 810.0)
	assert_float(k).is_less(1.0)
	assert_float(CoreField.scale_at(300.0, 810.0)).is_greater(1.0)
	assert_int(CoreField.z_for(-3000.0)).is_less(CoreField.z_for(-100.0))
	assert_int(CoreField.z_for(-100.0)).is_less(-60)
	assert_int(CoreField.z_for(100.0)).is_greater(0)


func test_solids_hit_moving_shapes() -> void:
	var s: Solids = Solids.new()
	s.bake(SIZE)
	var shapes: Array[PackedVector2Array] = [PackedVector2Array([Vector2(0, 0), Vector2(100, 0), Vector2(100, 100), Vector2(0, 100)])]
	s.set_live(shapes)
	assert_bool(s.has_point_fast(Vector2(50, 50))).is_true()
	assert_bool(s.has_point_fast(Vector2(150, 50))).is_false()
	assert_float(s.push_out(Vector2(95, 50), 20.0).x).is_greater_equal(119.9)


# ---------------- PC4: slow motion and the pulse ----------------

func test_the_pulse_moves_out_from_the_core() -> void:
	var p: PulseDef = PulseDef.new()
	# A wave's crest is where the phase is a whole number; at t = 0 one sits at s = 0...
	assert_float(p.bump(0.0, 0.0)).is_equal_approx(1.0, EPS)
	# ...and a second later it's pulse_speed further out (away from the root).
	assert_float(p.bump(p.pulse_speed, 1.0)).is_equal_approx(1.0, EPS)
	assert_float(p.phase(500.0, 2.0)).is_less(p.phase(500.0, 1.0))
	# The big wave's front too.
	assert_float(p.big_bump(p.big_speed * 2.0, 2.0)).is_equal_approx(1.0, EPS)
	assert_float(p.big_bump(0.0, 2.0)).is_less(0.01)
	assert_float(p.big_bump(100.0, -1.0)).is_equal(0.0)


func test_no_swell_leaves_the_radius_alone() -> void:
	var p: PulseDef = PulseDef.new()
	p.swell = 0.0
	for b: float in [0.0, 0.5, 1.0, 3.2]:
		assert_float(p.radius_scale(b)).is_equal(1.0)
	p.swell = 0.25
	assert_float(p.radius_scale(1.0)).is_equal_approx(1.25, EPS)


func test_sway_is_zero_at_the_root() -> void:
	var p: PulseDef = PulseDef.new()
	for t: float in [0.0, 3.7, 12.0]:
		assert_vector(p.sway_at(0.0, t, Vector2(1.3, 2.1))).is_equal(Vector2.ZERO)
	assert_float(p.sway_at(1.0, 3.7, Vector2(1.3, 2.1)).length()).is_greater(0.0)
	assert_float(p.sway_at(1.0, 3.7, Vector2(1.3, 2.1)).length()).is_less_equal(p.sway + EPS)


func test_the_big_pulse_comes_within_its_range() -> void:
	var p: PulseDef = PulseDef.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 99
	for i: int in 200:
		var w: float = p.next_big(rng)
		assert_float(w).is_between(p.big_every * (1.0 - p.big_random), p.big_every * (1.0 + p.big_random))


func test_the_kick_swings_out_and_back() -> void:
	var p: PulseDef = PulseDef.new()
	assert_float(p.kick(0.0)).is_equal(0.0)
	assert_float(p.kick(0.6)).is_equal_approx(1.0, EPS)
	assert_float(p.kick(0.6 + p.big_ease)).is_equal_approx(0.0, EPS)


# ---------------- PC5: the globe and low gravity ----------------

func _falling(g: float) -> Array:
	var L: EffectLayer = EffectLayer.new()
	L.gravity = g
	var q: Dictionary = { "p": Vector2.ZERO, "v": Vector2.ZERO, "r": 2.0, "life": 1.0, "max": 1.0, "grow": 0.0, "L": L,
		"rot": 0.0, "spin": 0.0, "hits": 0, "rest": false }
	return [q, L]


func test_default_gravity_pulls_as_before() -> void:
	assert_vector(Area.pull(600.0, Vector2(0, Area.NORMAL_GRAVITY))).is_equal(Vector2(0, 600))
	assert_vector(Area.pull(-250.0, Vector2(0, Area.NORMAL_GRAVITY))).is_equal_approx(Vector2(0, -250), Vector2(EPS, EPS))
	assert_float(Area.NORMAL_GRAVITY).is_equal(Rig.GRAVITY)
	# An area at its default: effects fall exactly as they did (v.y += gravity × delta).
	var a: Area = auto_free(Area.new())
	var was: Area = Area._live
	Area._live = a
	var f: Array = _falling(600.0)
	var landed: Array[Dictionary] = []
	Fx.step_particle(f[0], f[1], 0.1, 0.0, null, landed)
	Area._live = was
	assert_vector(f[0].v).is_equal_approx(Vector2(0, 60), Vector2(EPS, EPS))


func test_scaling_gravity_scales_the_fall() -> void:
	assert_vector(Area.pull(600.0, Vector2(0, 180))).is_equal_approx(Vector2(0, 120), Vector2(EPS, EPS))
	assert_vector(Area.pull(600.0, Vector2(90, 0))).is_equal_approx(Vector2(60, 0), Vector2(EPS, EPS))
	var a: Area = auto_free(Area.new())
	a.gravity = Vector2(0, 180)
	var was: Area = Area._live
	Area._live = a
	var f: Array = _falling(600.0)
	var landed: Array[Dictionary] = []
	Fx.step_particle(f[0], f[1], 0.1, 0.0, null, landed)
	assert_vector(Area.pull_at(600.0, Vector2.ZERO)).is_equal_approx(Vector2(0, 120), Vector2(EPS, EPS))
	Area._live = was
	assert_vector(f[0].v).is_equal_approx(Vector2(0, 12), Vector2(EPS, EPS))
	# No area being played: straight down at the thing's own gravity.
	Area._live = null
	assert_vector(Area.pull_at(600.0, Vector2.ZERO)).is_equal(Vector2(0, 600))
	Area._live = was


func test_the_player_ignores_gravity() -> void:
	# The player's flight has no pull in it at all: nothing in player.gd reads the area's gravity.
	var src: String = (load("res://game/player.gd") as GDScript).source_code
	assert_bool(src.contains("pull_at")).is_false()
	assert_bool(src.contains("gravity_at")).is_false()
	assert_bool(src.contains(".gravity")).is_false()


func test_the_globe_flares_and_drifts_without_a_seam() -> void:
	assert_float(CoreGlobe.flare_at(0.0, 1.2)).is_equal_approx(1.0, EPS)
	assert_float(CoreGlobe.flare_at(3.0, 1.2)).is_less(0.01)
	# Its drift is the same on both sides of the seam (a camera a whole size apart).
	var d1: Vector2 = CoreGlobe.drift(Vector2(-20, 3000), SIZE, 0.02)
	var d2: Vector2 = CoreGlobe.drift(Vector2(-20 + SIZE.x, 3000 - SIZE.y), SIZE, 0.02)
	assert_vector(d1).is_equal_approx(d2, Vector2(EPS, EPS))
