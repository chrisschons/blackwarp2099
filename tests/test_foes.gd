extends GdUnitTestSuite
## The dungeon's enemies (plans/dungeons.md DG4c): sizes, shields only a Beast attack breaks, and the ones that come
## apart. Their looks and moves are Chris's to judge; these are the rules.

const DIR: String = "res://content/enemies/"


func _put(id: String) -> Enemy:
	var room: Area = Area.new()
	add_child(room)
	auto_free(room)
	var combat: Combat = Combat.new()
	auto_free(combat)
	var e: Enemy = Enemy.new()
	e.def = load(DIR + id + ".tres")
	e.respawns = false
	room.add_child(e)
	e.set_physics_process(false)
	return e


func test_nothing_is_smaller_than_the_darter() -> void:
	var least: float = (load(DIR + "darter.tres") as EnemyDef).radius
	for f: DungeonFoe in DungeonDef.main().foes:
		assert_float(f.enemy.radius).is_greater_equal(least)
		for key: String in ["breaks_into", "lets_out"]:
			var piece: EnemyDef = f.enemy.brain.get(key) as EnemyDef if f.enemy.brain != null else null
			if piece != null:
				assert_float(piece.radius).is_greater_equal(least)


func test_a_carried_shield_covers_its_front() -> void:
	assert_bool(FoeKit.covers(Vector2.RIGHT, 1.1, Vector2.LEFT)).is_true()  # a shot going left, into it
	assert_bool(FoeKit.covers(Vector2.RIGHT, 1.1, Vector2.RIGHT)).is_false()  # in the back
	assert_bool(FoeKit.covers(Vector2.RIGHT, 1.1, Vector2.DOWN)).is_false()  # from above
	assert_bool(FoeKit.covers(Vector2.ZERO, PI, Vector2.RIGHT)).is_true()  # all round


func test_a_beam_stops_at_terrain() -> void:
	var s: Solids = Solids.new()
	s.add(PackedVector2Array([Vector2(300, 0), Vector2(400, 0), Vector2(400, 400), Vector2(300, 400)]))
	assert_float(FoeKit.beam_length(s, Vector2(100, 200), Vector2.RIGHT, 1000.0)).is_between(195.0, 210.0)
	assert_float(FoeKit.beam_length(s, Vector2(100, 200), Vector2.LEFT, 1000.0)).is_equal(1000.0)


func test_the_floor_from_above_and_from_inside() -> void:
	var s: Solids = Solids.new()
	s.add(PackedVector2Array([Vector2(0, 300), Vector2(400, 300), Vector2(400, 500), Vector2(0, 500)]))
	assert_float(FoeKit.floor_y(s, Vector2(200, 100), 400.0)).is_between(298.0, 302.0)
	assert_float(FoeKit.floor_y(s, Vector2(200, 360), 400.0)).is_between(298.0, 302.0)
	assert_bool(is_nan(FoeKit.floor_y(s, Vector2(200, 100), 50.0))).is_true()


func test_a_part_is_hit_like_the_body() -> void:
	var e: Enemy = _put("wyrm")
	e.parts = [Vector2(500, 0)]
	e.part_radius = [10.0]
	assert_vector(e.nearest_part(Vector2(480, 0))).is_equal(Vector3(500, 0, 10))
	assert_vector(e.nearest_part(Vector2(10, 0))).is_equal(Vector3(0, 0, e.def.radius))


func test_crowds_thin_the_effects() -> void:
	assert_float(Fx.crowd_share(0)).is_equal(1.0)
	assert_float(Fx.crowd_share(Fx.CAP_OVER)).is_equal_approx(Fx.CROWD_LEAST, 0.001)
	assert_float(Fx.crowd_share(450)).is_less(1.0)


func test_walkers_slide_off_cliffs() -> void:
	var s: Solids = Solids.new()
	s.add(PackedVector2Array([Vector2(100, 300), Vector2(300, 300), Vector2(400, 700), Vector2(0, 700)]))
	assert_float(FoeKit.slide(s, Vector2(200, 300))).is_equal(0.0)
	assert_float(FoeKit.slide(s, Vector2(50, 500))).is_equal(-1.0)
	assert_float(FoeKit.slide(s, Vector2(350, 500))).is_equal(1.0)


# ---------------- the mid-size ones ----------------

const MID: Array[String] = ["toller", "kiln", "weaver", "discus", "clasper", "torcher", "anvil", "gulper", "scribe"]


## One of them in a real room, with the player `off` from it.
func _face(id: String, off: Vector2) -> Enemy:
	var room: Area = (load("res://areas/dungeon/arena.tscn") as PackedScene).instantiate()
	auto_free(room)
	add_child(room)
	var e: Enemy = Enemy.new()
	e.def = load(DIR + id + ".tres")
	e.respawns = false
	e.position = room.size * Vector2(0.5, 0.35)
	room.add_child(e)
	e.set_physics_process(false)
	Combat.current.player.set_physics_process(false)
	Combat.current.player.position = e.position + off
	return e


## Runs it until `done` (at most 12 s of its time). True if that came.
func _until(e: Enemy, done: Callable) -> bool:
	for i: int in 1440:
		if done.call():
			return true
		e._physics_process(1.0 / 120.0)
	return false


func _hit(e: Enemy, beast: bool) -> bool:  # from the player's side; true: it hurt
	var was: float = e.hp
	var s: HitSource = HitSource.new()
	s.breaks_shields = beast
	Combat.current.damage_enemy(e, 1.0, (e.position - Combat.current.player.position).normalized(), 0.0, 0.0, 0.0, true, s)
	return e.hp < was


func test_each_mid_size_attack_lands_on_someone_who_stays_put() -> void:
	for id: String in MID:
		var e: Enemy = _face(id, Vector2(-260, 0))
		var p: Player = Combat.current.player
		assert_bool(_until(e, func() -> bool: return p.hurt > 0.0)).override_failure_message(id).is_true()
		e.get_parent().free()


func test_a_toll_has_gaps_and_stops_at_terrain() -> void:
	assert_bool(TollerBrain.in_gap(0.1, 0.0, 2, 0.8)).is_true()
	assert_bool(TollerBrain.in_gap(PI, 0.0, 2, 0.8)).is_true()
	assert_bool(TollerBrain.in_gap(PI / 2.0, 0.0, 2, 0.8)).is_false()
	for safe: String in ["gap", "wall", ""]:
		var e: Enemy = _face("toller", Vector2(-300, 0))
		var p: Player = Combat.current.player
		assert_bool(_until(e, func() -> bool: return not (e.state.get("waves", []) as Array).is_empty())).is_true()
		var w: Dictionary = e.state.waves[0]
		var a: float = (p.position - (w.at as Vector2)).angle()
		w.gap = a if safe == "gap" else a + PI / 2.0
		if safe == "wall":
			var lens: PackedFloat32Array = w.lens
			lens.fill(150.0)
			w.lens = lens  # (terrain 150 px away all round)
		_until(e, func() -> bool: return p.hurt > 0.0 or not (e.state.waves as Array).has(w))
		assert_bool(p.hurt > 0.0).is_equal(safe == "")
		e.get_parent().free()


func test_a_kiln_is_only_open_round_its_fire() -> void:
	assert_bool(KilnBrain.in_cone(Vector2(200, 0), 0.0, 0.4, 400.0, 10.0)).is_true()
	assert_bool(KilnBrain.in_cone(Vector2(0, 200), 0.0, 0.4, 400.0, 10.0)).is_false()
	assert_bool(KilnBrain.in_cone(Vector2(500, 0), 0.0, 0.4, 400.0, 10.0)).is_false()
	var e: Enemy = _face("kiln", Vector2(-260, 0))
	e._physics_process(1.0 / 120.0)
	assert_bool(_hit(e, false)).is_false()
	assert_bool(_until(e, func() -> bool: return float(e.state.get("cooling", 0.0)) > 0.0)).is_true()
	assert_bool(_hit(e, false)).is_true()
	assert_bool(_until(e, func() -> bool: return float(e.state.get("open", 0.0)) <= 0.0)).is_true()
	var hp: float = e.hp
	for i: int in 200:  # shut: no shot, blast, status or super gets in, or cracks it
		_hit(e, false)
	Combat.current.explode(e.position, 200.0, 50.0, Color.WHITE)
	Combat.current.damage_enemy(e, 50.0, Vector2.ZERO, 0.0, 0.0, 0.0, true, null, true)
	var super_hit: HitSource = HitSource.new()
	super_hit.breaks_shields = true
	super_hit.from_super = true
	Combat.current.damage_enemy(e, 50.0, Vector2.RIGHT, 0.0, 0.0, 0.0, true, super_hit)
	assert_float(e.hp).is_equal(hp)
	for i: int in (e.def.brain as KilnBrain).shell:  # punches break it
		assert_bool(e.state.get("broken", false)).is_false()
		assert_bool(_hit(e, false)).is_false()
		assert_bool(_hit(e, true)).is_true()
	assert_bool(e.state.get("broken", false)).is_true()
	assert_bool(_hit(e, false)).is_true()


func test_a_discus_is_bare_while_its_shield_is_out() -> void:
	var e: Enemy = _face("discus", Vector2(-420, 0))
	e._physics_process(1.0 / 120.0)
	assert_bool(_hit(e, false)).is_false()
	assert_bool(_until(e, func() -> bool: return e.state.has("disc"))).is_true()
	assert_bool(_hit(e, false)).is_true()
	assert_bool(_until(e, func() -> bool: return not e.state.has("disc"))).is_true()  # it comes back
	assert_bool(_hit(e, false)).is_false()
	assert_bool(_hit(e, true) and e.state.get("broken", false)).is_true()
	assert_bool(_until(e, func() -> bool: return e.state.has("disc"))).is_false()  # never thrown again


func test_a_discus_whose_disc_is_shot_down_loses_its_temper() -> void:
	for where: String in ["hand", "air"]:
		var e: Enemy = _face("discus", Vector2(-420, 0))
		var b: DiscusBrain = e.def.brain
		e._physics_process(1.0 / 120.0)
		if where == "air":
			assert_bool(_until(e, func() -> bool: return e.state.has("disc"))).is_true()
			await get_tree().process_frame  # (it joins at the end of the frame)
		var target: Enemy = e.state.part if where == "air" else e
		var hits: int = 0
		while not e.state.get("broken", false) and hits < 200:
			Combat.current.damage_enemy(target, 2.0, Vector2.RIGHT, 0.0)
			hits += 1
		assert_int(hits).override_failure_message(where).is_equal(ceili(e.max_hp * b.disc_health / 2.0))
		assert_float(e.hp).is_equal(e.max_hp)
		assert_bool(e.state.has("disc")).is_false()
		assert_bool(_until(e, func() -> bool: return e.vel.length() > b.speed * 4.0)).override_failure_message(where).is_true()  # it dashes
		assert_bool(_until(e, func() -> bool: return Combat.current.bullets.count() > 0)).is_true()
		e.get_parent().free()


func test_a_web_cuts_only_whats_inside() -> void:
	var web: PackedVector2Array = [Vector2(0, -200), Vector2(200, 150), Vector2(-200, 150)]
	assert_bool(WeaverBrain.caught(web, Vector2.ZERO, 8.0)).is_true()
	assert_bool(WeaverBrain.caught(web, Vector2(0, 155), 8.0)).is_true()
	assert_bool(WeaverBrain.caught(web, Vector2(0, 220), 8.0)).is_false()


func test_a_torchers_tank_is_on_its_back() -> void:
	assert_bool(TorcherBrain.on_tank(0.0, Vector2.RIGHT)).is_true()  # from behind, the way it faces
	assert_bool(TorcherBrain.on_tank(0.0, Vector2.LEFT)).is_false()
	assert_bool(TorcherBrain.on_tank(0.0, Vector2.ZERO)).is_false()  # (a blast right on it)


func test_a_conductors_helpers_circle_it_come_back_and_go_with_it() -> void:
	var e: Enemy = _face("conductor", Vector2(-420, 0))
	var brain: ConductorBrain = e.def.brain
	var helpers: Callable = func() -> Array:
		return Combat.current.enemies.filter(func(o: Enemy) -> bool: return is_instance_valid(o) and o.def == brain.helper and o.alive())
	e._physics_process(1.0 / 120.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_int(helpers.call().size()).is_equal(brain.count)
	e._physics_process(1.0 / 120.0)
	var p: Player = Combat.current.player  # they shoot whoever stays put
	for i: int in 720:
		if p.hurt > 0.0:
			break
		e._physics_process(1.0 / 120.0)
		for o: Enemy in helpers.call():
			o._physics_process(1.0 / 120.0)
		Combat.current.bullets._step(1.0 / 120.0)
	assert_bool(p.hurt > 0.0).is_true()
	(helpers.call()[0] as Enemy).die()
	await get_tree().process_frame
	assert_int(helpers.call().size()).is_equal(brain.count - 1)
	for i: int in ceili(brain.calls * 120.0) + 5:
		e._physics_process(1.0 / 120.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_int(helpers.call().size()).is_equal(brain.count)
	e.free()
	for o: Enemy in helpers.call():
		for i: int in 60:
			o._physics_process(1.0 / 120.0)
	assert_int(helpers.call().size()).is_equal(0)


func test_an_anvil_is_only_open_while_stuck() -> void:
	var e: Enemy = _face("anvil", Vector2(0, 300))
	e._physics_process(1.0 / 120.0)
	assert_bool(_hit(e, false)).is_false()
	assert_bool(_until(e, func() -> bool: return float(e.state.get("stuck", 0.0)) > 0.0)).is_true()
	assert_bool(_hit(e, false)).is_true()
	assert_bool(_until(e, func() -> bool: return float(e.state.get("stuck", 0.0)) <= 0.0)).is_true()
	assert_bool(_hit(e, false)).is_false()
	assert_bool(_hit(e, true) and e.state.get("broken", false)).is_true()
	assert_bool(_hit(e, false)).is_true()


func test_anvil_spikes_follow_the_ground_and_stop_at_a_drop() -> void:
	var s: Solids = Solids.new()
	s.add(PackedVector2Array([Vector2(0, 300), Vector2(400, 300), Vector2(400, 500), Vector2(0, 500)]))
	assert_float(AnvilBrain.next_spike(s, Vector2(200, 300), 1.0).y).is_between(298.0, 302.0)
	assert_bool(is_nan(AnvilBrain.next_spike(s, Vector2(390, 300), 1.0).y)).is_true()


func test_a_gulper_swallows_shots_and_chokes_on_a_beast() -> void:
	assert_bool(GulperBrain.in_mouth(0.0, Vector2.LEFT)).is_true()  # a shot going left, into it
	assert_bool(GulperBrain.in_mouth(0.0, Vector2.RIGHT)).is_false()
	assert_float(GulperBrain.drag_at(Vector2(100, 0), 0.0, 0.5, 600.0, 300.0)).is_greater(150.0)
	assert_float(GulperBrain.drag_at(Vector2(0, 100), 0.0, 0.5, 600.0, 300.0)).is_equal(0.0)
	assert_float(GulperBrain.drag_at(Vector2(700, 0), 0.0, 0.5, 600.0, 300.0)).is_equal(0.0)
	var e: Enemy = _face("gulper", Vector2(-420, 0))
	assert_bool(_hit(e, false)).is_true()  # shut
	assert_bool(_until(e, func() -> bool: return float(e.state.get("in", 0.0)) > 0.0)).is_true()
	assert_bool(_hit(e, false)).is_false()
	assert_int(e.state.fed).is_equal(1)
	assert_bool(_hit(e, true)).is_true()
	assert_float(e.state["in"]).is_equal(0.0)
	assert_bool(_hit(e, false)).is_true()  # choking


func test_a_scribes_line_goes_off_from_its_start() -> void:
	assert_vector(ScribeBrain.burning(10, 0.0, 1.0, 0.3)).is_equal(Vector2i(0, 1))
	assert_vector(ScribeBrain.burning(10, 0.55, 1.0, 0.3)).is_equal(Vector2i(3, 6))
	assert_vector(ScribeBrain.burning(10, 1.4, 1.0, 0.3)).is_equal(Vector2i(10, 10))
	var e: Enemy = _face("scribe", Vector2(-420, 0))
	var p: Player = Combat.current.player
	var from: Vector2 = p.position
	assert_bool(_until(e, func() -> bool: return e.state.has("line"))).is_true()
	for i: int in 1440:  # flying straight on: never hit
		if not e.state.has("line"):
			break
		p.position = from + Vector2(-250.0 * i / 120.0, 0.0)
		e._physics_process(1.0 / 120.0)
	assert_bool(p.hurt > 0.0).is_false()


# ---------------- the walker's leg joints ----------------

func test_a_walkers_joints_bring_it_down() -> void:
	var e: Enemy = _face("strider", Vector2(-500, 0))
	var b: StriderBrain = e.def.brain
	assert_bool(_until(e, func() -> bool: return not (e.state.get("joints", []) as Array).is_empty())).is_true()
	await get_tree().process_frame  # (they join at the end of the frame)
	var joints: Array = e.state.joints
	assert_int(joints.size()).is_equal(b.leg_x.size())
	for j: Enemy in joints:
		assert_bool(Combat.current.enemies.has(j) and not j.is_foe()).is_true()
	var combat: Combat = Combat.current
	var hp: float = e.hp
	combat.damage_enemy(e, 10.0, Vector2.RIGHT, 0.0)
	assert_float(hp - e.hp).is_equal_approx(10.0 * b.armour_takes, 0.01)  # armoured
	assert_float(e.state.get("bent", 0.0)).is_equal(0.0)
	var hits: int = 0
	while float(e.state.get("stun", 0.0)) <= 0.0 and hits < 100:
		combat.damage_enemy(joints[1], 4.0, Vector2.RIGHT, 0.0)
		hits += 1
	assert_int(hits).is_equal(ceili(e.max_hp * b.joint_health / 4.0))
	hp = e.hp
	combat.damage_enemy(e, 10.0, Vector2.RIGHT, 0.0)
	assert_float(hp - e.hp).is_equal_approx(10.0, 0.01)  # down: in full
	var up: float = e.position.y
	for i: int in 120:
		e._physics_process(1.0 / 120.0)
	assert_float(e.position.y).is_greater(up + 40.0)
	assert_float(e.tell).is_equal(0.0)
	assert_bool(_until(e, func() -> bool: return e.state.stun <= 0.0 and e.state.down <= 0.0)).is_true()
	hp = e.hp
	combat.damage_enemy(e, 10.0, Vector2.RIGHT, 0.0)
	assert_float(hp - e.hp).is_equal_approx(10.0 * b.armour_takes, 0.01)  # up again
	e.die()
	assert_bool((joints[0] as Enemy).alive()).is_false()  # they go with it


# ---------------- how attacks look ----------------

func test_enemy_attacks_use_only_plain_effects() -> void:
	var find: RegEx = RegEx.create_from_string("EffectDef\\.find\\(&\"([^\"]+)\"\\)")
	for file: String in DirAccess.get_files_at("res://behaviours/enemies"):
		if not file.ends_with(".gd"):
			continue
		for m: RegExMatch in find.search_all(FileAccess.get_file_as_string("res://behaviours/enemies/" + file)):
			for l: EffectLayer in EffectDef.find(StringName(m.get_string(1))).layers:  # (blobs and halftone are shader layers)
				assert_bool(l.shader == &"").override_failure_message("%s: %s" % [file, m.get_string(1)]).is_true()


func test_every_enemy_shot_has_a_dark_edge() -> void:
	_face("strider", Vector2(-500, 0))
	var bullets: Bullets = Combat.current.bullets
	for id: String in ["enemy_orbiter", "foe_spiral"]:
		bullets.clear()
		var shot: ProjectileDef = load("res://content/projectiles/%s.tres" % id)
		bullets.add(shot, Combat.current.player.position + Vector2(200, 0), Vector2.RIGHT, null, null, true)
		bullets._fill_multimesh()
		assert_int(bullets._mm.visible_instance_count).is_equal(3 if shot.outline > 0.0 else 2)
		assert_float(bullets._buf[8]).is_equal_approx(Fx.INK.r, 0.001)  # under the rest
		assert_float(bullets._buf[0]).is_greater(shot.radius + shot.outline)
