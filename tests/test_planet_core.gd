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


# ---------------- PC6: strung paths ----------------

func _local(sd: int, def: TendrilDef) -> PackedVector2Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = sd
	return CoreTendrils.grow_local(rng, def)


func test_a_strung_root_runs_from_the_globe_to_the_crossing() -> void:
	var local: PackedVector2Array = _local(3, TendrilDef.new())
	var e: Vector2 = local[local.size() - 1]
	for ac: Array in [[Vector2(640, 360), Vector2(1500, 900)], [Vector2(0, 0), Vector2(-300, 40)],
			[Vector2(100, 700), Vector2(120, 690)]]:
		var xf: Transform2D = CoreTendrils.strung(e, ac[0], ac[1])
		assert_vector(xf * local[0]).is_equal_approx(ac[0], Vector2(0.01, 0.01))
		assert_vector(xf * e).is_equal_approx(ac[1], Vector2(0.01, 0.01))


func test_depth_runs_from_the_root_to_the_plane() -> void:
	assert_float(CoreTendrils.depth_behind(0.0, -6000.0, 0.0, 1.6)).is_equal_approx(-6000.0, EPS)
	assert_float(CoreTendrils.depth_behind(1.0, -6000.0, 0.0, 1.6)).is_equal_approx(0.0, EPS)
	var last: float = -1e9
	for k: int in 11:
		var d: float = CoreTendrils.depth_behind(k / 10.0, -6000.0, 0.0, 1.6)
		assert_float(d).is_greater_equal(last)
		last = d
	# Deep fast: half way along it's already most of the way up.
	assert_float(CoreTendrils.depth_behind(0.5, -6000.0, 0.0, 1.6)).is_greater(-3000.0)


func test_same_seed_same_root_shape() -> void:
	var def: TendrilDef = TendrilDef.new()
	assert_array(Array(_local(7, def))).is_equal(Array(_local(7, def)))
	assert_bool(Array(_local(7, def)) == Array(_local(8, def))).is_false()


func test_straighten_one_gives_a_straight_root() -> void:
	var def: TendrilDef = TendrilDef.new()
	def.straighten = 1.0
	for q: Vector2 in _local(11, def):
		assert_float(q.y).is_equal_approx(0.0, EPS)


func test_same_seed_same_tendrils() -> void:
	var def: TendrilDef = TendrilDef.new()
	var a: Array[Dictionary] = CoreTendrils.make(5, def, SIZE)
	var b: Array[Dictionary] = CoreTendrils.make(5, def, SIZE)
	var c: Array[Dictionary] = CoreTendrils.make(6, def, SIZE)
	assert_int(a.size()).is_equal(def.count)
	for i: int in a.size():
		assert_vector(a[i].at).is_equal(b[i].at)
		assert_array(Array(a[i].local)).is_equal(Array(b[i].local))
	assert_bool(a[0].at == c[0].at).is_false()


func test_crossings_keep_their_gap_for_many_seeds() -> void:
	var def: TendrilDef = TendrilDef.new()
	for sd: int in range(1, 9):
		var all: Array[Dictionary] = []
		for t: Dictionary in CoreTendrils.make(sd, def, SIZE):
			if not t.behind:
				all.append(t)
		assert_int(all.size()).is_greater(def.count / 3)
		for i: int in all.size():
			for j: int in range(i + 1, all.size()):
				assert_float(CoreTendrils.gap_between(all[i], all[j], SIZE)).override_failure_message(
					"seed %d: crossings %d and %d too close" % [sd, i, j]).is_greater_equal(def.crossing_gap - EPS)


func test_rings_run_from_the_root_through_the_plane_to_the_end() -> void:
	var def: TendrilDef = TendrilDef.new()
	for t: Dictionary in CoreTendrils.make(4, def, SIZE):
		CoreTendrils.fill_rings(t, def)
		var depth: PackedFloat32Array = t.depth
		var us: PackedFloat32Array = t.u
		var n: int = us.size()
		assert_float(depth[0]).is_equal_approx(float(t.root), EPS)
		assert_float(us[int(t.cross)]).is_equal_approx(1.0, EPS)
		assert_float(depth[int(t.cross)]).is_equal_approx(float(t.end), EPS)
		assert_int((t.profiles as Array).size()).is_equal(n)
		if t.behind:
			assert_int(n - 1).is_equal(int(t.cross))
			assert_float(float(t.end)).is_less(0.0)
			continue
		# PC8: the front is 3–5 steps, ends in front of the play layer (never past the camera), and
		# its last step is the tear.
		var keys: float = float(t.front_len) / def.key_len
		assert_float(keys).is_between(def.front_keys.x, def.front_keys.y)
		assert_float(us[n - 1]).is_equal_approx(float(t.front_len), EPS)
		assert_float(depth[n - 1]).is_between(def.front_depth.x, def.front_depth.y)
		var tear: PackedFloat32Array = t.tear
		assert_float(tear[n - 1]).is_equal_approx(1.0, EPS)
		for i: int in n:
			if tear[i] > 0.0:
				assert_float(us[i]).is_greater(float(t.front_len) - def.key_len)


func test_tear_opens_toward_the_tip() -> void:
	var def: TendrilDef = TendrilDef.new()
	var fl: float = 1000.0
	var start: float = fl - def.key_len * def.tear_length
	assert_float(CoreTendrils.tear_at(start - 1.0, fl, def)).is_equal(0.0)
	assert_float(CoreTendrils.tear_at(fl, fl, def)).is_equal_approx(1.0, EPS)
	var last: float = 0.0
	for k: int in 11:
		var v: float = CoreTendrils.tear_at(lerpf(start, fl, k / 10.0), fl, def)
		assert_float(v).is_greater_equal(last)
		last = v


func test_headings_follow_a_line() -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for k: int in 20:
		pts.append(Vector2(k * 10.0, k * 10.0))
	for h: float in CoreTendrils.headings(pts, 30.0):
		assert_float(h).is_equal_approx(PI / 4.0, EPS)


func test_tendrils_fade_by_distance_round_the_loop() -> void:
	var fade: Vector2 = Vector2(0.28, 0.46)
	assert_float(CoreTendrils.loop_alpha(Vector2(1000, 0), SIZE, fade)).is_equal(1.0)
	assert_float(CoreTendrils.loop_alpha(Vector2(0, 1600), SIZE, fade)).is_equal(0.0)
	assert_float(CoreTendrils.loop_alpha(Vector2(0.37 * SIZE.x, 0), SIZE, fade)).is_between(0.1, 0.9)
	assert_float(CoreTendrils.root_alpha(-6000.0, -6000.0, 0.6)).is_equal_approx(0.0, EPS)
	assert_float(CoreTendrils.root_alpha(-1000.0, -6000.0, 0.6)).is_equal(1.0)


# ---------------- PC7: shapes, the plane and contour lines ----------------

func _ellipse(a: float, b: float, rot: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for k: int in 120:
		var t: float = TAU * k / 120.0
		out.append(Vector2(cos(t) * a, sin(t) * b).rotated(rot) + Vector2(300, 200))
	return out


func _mean(p: PackedFloat32Array) -> float:
	var m: float = 0.0
	for x: float in p:
		m += x
	return m / p.size()


func _axis_ok(p: PackedFloat32Array) -> bool:
	return absf(angle_difference(CoreShapes.long_axis(p) * 2.0, 0.0)) < 0.05


func test_a_baked_profile_is_64_samples_mean_1_long_axis_at_0() -> void:
	var p: PackedFloat32Array = CoreShapes.baked(_ellipse(80, 40, 0.7), 2)
	assert_int(p.size()).is_equal(CoreShapes.SAMPLES)
	assert_float(_mean(p)).is_equal_approx(1.0, EPS)
	assert_bool(_axis_ok(p)).is_true()
	# The long axis really is the long one.
	assert_float(CoreShapes.sample(p, 0.0)).is_greater(CoreShapes.sample(p, PI / 2.0))
	# And Chris's baked shapes.
	var shapes: TendrilShapesDef = load("res://content/core/shapes.tres")
	assert_int(shapes.calm.size()).is_equal(6)
	assert_int(shapes.varied.size()).is_equal(20)
	for q: PackedFloat32Array in shapes.calm + shapes.varied:
		assert_int(q.size()).is_equal(CoreShapes.SAMPLES)
		assert_float(_mean(q)).is_equal_approx(1.0, 0.01)


func test_mirroring_and_flipping_keep_the_axis() -> void:
	var p: PackedFloat32Array = CoreShapes.baked(_ellipse(90, 30, 0.2), 1)
	for q: PackedFloat32Array in [CoreShapes.mirrored(p), CoreShapes.flipped(p)]:
		assert_bool(_axis_ok(q)).is_true()
		assert_float(_mean(q)).is_equal_approx(1.0, EPS)


func test_blending_keys_gives_the_keys_at_the_ends() -> void:
	var a: PackedFloat32Array = CoreShapes.baked(_ellipse(90, 30, 0.0), 1)
	var b: PackedFloat32Array = CoreShapes.circle()
	var run: Array[Dictionary] = [{ "p": a, "twist": 0.2 }, { "p": b, "twist": -0.1 }, { "p": a, "twist": 0.0 }]
	var at0: PackedFloat32Array = CoreTendrils.keyed(run, 0.0)
	var want0: PackedFloat32Array = CoreShapes.rotated(a, 0.2)
	var at1: PackedFloat32Array = CoreTendrils.keyed(run, 1.0)
	for k: int in CoreShapes.SAMPLES:
		assert_float(at0[k]).is_equal_approx(want0[k], EPS)
		assert_float(at1[k]).is_equal_approx(1.0, EPS)


func test_the_plane_switches_over_its_depths() -> void:
	var def: TendrilDef = TendrilDef.new()
	assert_float(CoreTendrils.plane_factor(def.plane_from - 100.0, def)).is_equal(0.0)
	assert_float(CoreTendrils.plane_factor(def.plane_from, def)).is_equal(0.0)
	assert_float(CoreTendrils.plane_factor(def.plane_to, def)).is_equal(1.0)
	assert_float(CoreTendrils.plane_factor(def.plane_to + 300.0, def)).is_equal(1.0)


func test_svg_paths_are_read() -> void:
	var sq: PackedVector2Array = CoreShapes.path_points("M0,0L10,0l0,10H0V0Z")
	assert_array(Array(sq)).is_equal([Vector2(0, 0), Vector2(10, 0), Vector2(10, 10), Vector2(0, 10), Vector2(0, 0)])
	# Relative curves and the smooth one (S), Illustrator style (numbers run together).
	var blob: PackedVector2Array = CoreShapes.path_points("M0,0c0-5,10-5,10,0s-10,5-10,0Z")
	assert_vector(blob[blob.size() - 1]).is_equal_approx(Vector2(0, 0), Vector2(EPS, EPS))
	assert_vector(CoreShapes.centroid(blob)).is_equal_approx(Vector2(5, 0), Vector2(0.05, 0.05))
	assert_int(CoreShapes.svg_paths('<svg><path class="a" d="M0,0L1,0L1,1Z"/><path d="M5,5l1,0l0,1z"/></svg>').size()).is_equal(2)


func test_one_round_ring_has_round_contours() -> void:
	var circle: PackedFloat32Array = CoreShapes.circle()
	var c: Vector2 = Vector2(100, 100)
	for r: float in [10.0, 30.0, 49.0]:
		var h0: float = CoreTendrils.dome_at(c + Vector2(r, 0), c, 50.0, circle, 0.0, 0.0, 1.0, 1.0)
		for a: float in [0.7, 2.0, 4.1]:
			assert_float(CoreTendrils.dome_at(c + Vector2.from_angle(a) * r, c, 50.0, circle, 0.3, 0.0, 1.0, 1.0)).is_equal_approx(h0, 0.01)
	# Highest in the middle, nothing outside.
	assert_float(CoreTendrils.dome_at(c, c, 50.0, circle, 0.0, 0.0, 1.0, 1.0)).is_equal_approx(50.0, EPS)
	assert_float(CoreTendrils.dome_at(c + Vector2(60, 0), c, 50.0, circle, 0.0, 0.0, 1.0, 1.0)).is_equal(-INF)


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


# ---------------- PC9: crossings, sway and pulse reconnected ----------------

func test_crossing_from_a_circle_is_round() -> void:
	var at: Vector2 = Vector2(300, 200)
	var poly: PackedVector2Array = CoreTendrils.crossing_polygon(at, 50.0, CoreShapes.circle(), 0.7, 32)
	assert_int(poly.size()).is_equal(32)
	for q: Vector2 in poly:
		assert_float(q.distance_to(at)).is_equal_approx(50.0, 0.01)
	assert_bool(Geometry2D.is_point_in_polygon(at, poly)).is_true()


func test_pulse_swell_is_capped_at_the_plane() -> void:
	var p: PulseDef = PulseDef.new()
	var big: float = p.radius_scale(1.0 + p.big_strength)
	assert_float(minf(big, CoreTendrils.swell_cap(p, 0.0))).is_equal_approx(1.0 + p.max_crossing_swell, EPS)
	assert_float(CoreTendrils.swell_cap(p, -2000.0)).is_greater(big)
	assert_float(CoreTendrils.wave(p, 0.0, 0.0, -1.0)).is_equal_approx(1.0, EPS)


func test_sway_holds_both_ends_of_a_root() -> void:
	assert_float(CoreTendrils.sway_weight(0.0)).is_equal_approx(0.0, EPS)
	assert_float(CoreTendrils.sway_weight(1.0)).is_equal_approx(0.0, EPS)
	assert_float(CoreTendrils.sway_weight(0.5)).is_equal_approx(1.0, EPS)
