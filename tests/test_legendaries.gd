extends GdUnitTestSuite
## The legendary weapons (L): one copy each, the scrap multiplier, harmless hits, the Scythe's and
## the Mace's arcs, the tentidrill and red-bee rolls, and the bees' rules.

const CRYSTALS: String = "res://content/weapons/crystals.tres"


## A test legendary: a copy of Crystals with `legendary` on and scrap ×2 (made here, never saved).
func _test_legendary() -> WeaponDef:
	var w: WeaponDef = (load(CRYSTALS) as WeaponDef).duplicate()
	w.legendary = true
	w.scrap_multiplier = 2
	return w


# ---------------- one copy each ----------------

func test_legendary_goes_in_once() -> void:
	var w: WeaponDef = _test_legendary()
	var list: Array[WeaponDef] = []
	assert_bool(WeaponDef.add_to(list, w)).is_true()
	assert_bool(WeaponDef.add_to(list, w)).is_false()
	assert_int(list.size()).is_equal(1)


func test_legendary_file_goes_in_once() -> void:  # two loads of the same file are one weapon
	for path: String in ["res://content/weapons/scythe.tres", "res://content/weapons/frost_scepter.tres",
			"res://content/weapons/burning_mace.tres", "res://content/weapons/honey_axe.tres"]:
		if not ResourceLoader.exists(path):
			continue
		var list: Array[WeaponDef] = []
		WeaponDef.add_to(list, load(path))
		WeaponDef.add_to(list, load(path))
		assert_int(list.size()).override_failure_message(path).is_equal(1)
		assert_bool((load(path) as WeaponDef).legendary).override_failure_message(path).is_true()


func test_ordinary_weapons_still_stack() -> void:
	var w: WeaponDef = load(CRYSTALS)
	var list: Array[WeaponDef] = []
	WeaponDef.add_to(list, w)
	assert_bool(WeaponDef.add_to(list, w)).is_true()
	assert_int(list.size()).is_equal(2)


func test_run_begin_and_ensure_refuse_a_second_copy() -> void:
	var w: WeaponDef = _test_legendary()
	var c: WeaponDef = load(CRYSTALS)
	Run.begin([w, w, c, c], [])
	assert_int(Run.primaries.size()).is_equal(2)  # one slot each; the ordinary one stacks
	assert_int(Run.copies(w)).is_equal(1)
	assert_int(Run.copies(c)).is_equal(2)
	Run.end()
	Run.ensure(&"primary", [w, w])
	assert_int(Run.primaries.size()).is_equal(1)
	Run.end()


# ---------------- scrap ----------------

func test_scrap_multiplier() -> void:
	var w: WeaponDef = _test_legendary()
	assert_int(Combat.scrap_of(3, HitSource.of_weapon(w))).is_equal(6)
	var relic: HitSource = HitSource.of_weapon(w)
	relic.from_relic = true
	assert_int(Combat.scrap_of(3, relic)).is_equal(3)  # its relics' kills: as usual
	assert_int(Combat.scrap_of(3, HitSource.of_weapon(load(CRYSTALS)))).is_equal(3)
	assert_int(Combat.scrap_of(3, null)).is_equal(3)  # statuses


func test_kill_drops_multiplied_scrap_not_ink() -> void:
	Tune.scrap_drops = true  # (off in the game for now)
	var runner: GdUnitSceneRunner = scene_runner("res://tests/scenes/test_area.tscn")
	var dummy: Enemy = runner.find_child("Dummy1")
	await runner.simulate_frames(2)
	var combat: Combat = Combat.current
	var before: int = combat.pickups.count()
	combat.damage_enemy(dummy, 1000.0, Vector2.RIGHT, 0.0, 0.0, 0.0, true, HitSource.of_weapon(_test_legendary()))
	assert_int(combat.pickups.count() - before).is_equal(dummy.def.ink + dummy.def.scrap * 2)
	Tune.scrap_drops = false


# ---------------- harmless hits ----------------

func test_harmless_shot_pushes_without_a_hit() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tests/scenes/test_area.tscn")
	var bullets: Bullets = runner.find_child("Bullets")
	var dummy: Enemy = runner.find_child("Dummy1")
	await runner.simulate_frames(2)
	var hits: Array[int] = [0]
	var count: Callable = func(_s: HitSource, _e: Enemy, _i: Dictionary) -> void: hits[0] += 1
	Events.hit.connect(count)
	var shot: ProjectileDef = ProjectileDef.new()
	shot.speed = 600.0
	shot.life = 1.0
	shot.knock = 220.0
	shot.radius = 4.0
	bullets.clear()
	var hp: float = dummy.hp
	var wobble: float = dummy.wobble
	bullets.add(shot, dummy.position - Vector2(30, 0), Vector2(600, 0), null, HitSource.of_weapon(_test_legendary()))
	await runner.simulate_frames(6)
	Events.hit.disconnect(count)
	assert_int(hits[0]).is_equal(0)
	assert_float(dummy.hp).is_equal(hp)
	assert_float(dummy.flash).is_equal(0.0)
	assert_float(dummy.wobble).is_greater(wobble)  # (a dummy has no mass: a push makes it wobble)
	assert_int(bullets.count()).is_equal(0)  # used up on the hit


func test_push_moves_a_massive_enemy() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tests/scenes/test_area.tscn")
	var dummy: Enemy = runner.find_child("Dummy1")
	await runner.simulate_frames(2)
	var heavy: EnemyDef = dummy.def.duplicate()
	heavy.mass = 2.0
	dummy.def = heavy
	dummy.vel = Vector2.ZERO
	Combat.current.push_enemy(dummy, Vector2.RIGHT, 220.0, Color.WHITE)
	assert_float(dummy.vel.x).is_equal_approx(110.0, 0.001)
	assert_float(dummy.flash).is_equal(0.0)


# ---------------- the Scythe ----------------

func test_scythe_arc_reach() -> void:
	var reach: float = 170.0
	var half: float = 1.22
	assert_bool(ScytheBehaviour.in_arc(Vector2(100, 0), 10.0, 1.0, reach, half)).is_true()  # inside
	assert_bool(ScytheBehaviour.in_arc(Vector2(178, 0), 10.0, 1.0, reach, half)).is_true()  # at the edge (its radius)
	assert_bool(ScytheBehaviour.in_arc(Vector2(185, 0), 10.0, 1.0, reach, half)).is_false()  # past it
	assert_bool(ScytheBehaviour.in_arc(Vector2.from_angle(1.15) * 120.0, 0.0, 1.0, reach, half)).is_true()  # low edge
	assert_bool(ScytheBehaviour.in_arc(Vector2.from_angle(1.4) * 120.0, 0.0, 1.0, reach, half)).is_false()  # below it
	assert_bool(ScytheBehaviour.in_arc(Vector2(-100, 0), 10.0, 1.0, reach, half)).is_false()  # behind
	assert_bool(ScytheBehaviour.in_arc(Vector2(-100, 0), 10.0, -1.0, reach, half)).is_true()  # facing it


func test_scythe_sweep_hits_and_fires_icicles() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tests/scenes/test_area.tscn")
	var player: Player = runner.find_child("Player")
	var bullets: Bullets = runner.find_child("Bullets")
	var dummy: Enemy = runner.find_child("Dummy1")
	await runner.simulate_frames(2)
	var w: WeaponDef = load("res://content/weapons/scythe.tres")
	var scythe: ScytheBehaviour = w.behaviour
	player.face = 1
	dummy.position = player.position + Vector2(150, -40)
	bullets.clear()
	var hp: float = dummy.hp
	var hit: Array[Enemy] = scythe.sweep(player.primary, w, {})
	assert_array(hit).contains([dummy])
	assert_float(dummy.hp).is_equal_approx(hp - 4.0 * Combat.damage_scale(), 0.001)
	assert_int(bullets.count()).is_equal(3)  # the icicles
	assert_float(bullets._damage[0]).is_equal(0.0)


# ---------------- the Frost Scepter ----------------

func test_frost_bolt_freezes_and_scepter_kills_drop_double_scrap() -> void:
	Tune.scrap_drops = true  # (off in the game for now)
	var runner: GdUnitSceneRunner = scene_runner("res://tests/scenes/test_area.tscn")
	var bullets: Bullets = runner.find_child("Bullets")
	var dummy: Enemy = runner.find_child("Dummy1")
	await runner.simulate_frames(2)
	var w: WeaponDef = load("res://content/weapons/frost_scepter.tres")
	assert_bool(w.legendary).is_true()
	assert_int(w.scrap_multiplier).is_equal(2)
	bullets.clear()
	bullets.add(w.on_fire[0], dummy.position - Vector2(30, 0), Vector2(800, 0), null, HitSource.of_weapon(w))
	await runner.simulate_frames(6)
	assert_bool(dummy.frozen()).is_true()
	var combat: Combat = Combat.current
	var before: int = combat.pickups.count()
	var crystals: int = Combat.scrap_of(dummy.def.scrap, HitSource.of_weapon(load(CRYSTALS)))
	combat.damage_enemy(dummy, 1000.0, Vector2.RIGHT, 0.0, 0.0, 0.0, true, HitSource.of_weapon(w))
	assert_int(combat.pickups.count() - before).is_equal(dummy.def.ink + crystals * 2)
	Tune.scrap_drops = false


# ---------------- the Burning Mace ----------------

func test_mace_arc_reach() -> void:
	var m: MaceBehaviour = (load("res://content/weapons/burning_mace.tres") as WeaponDef).behaviour
	assert_bool(MaceBehaviour.in_arc(Vector2(60, -20), 10.0, 1.0, m.reach, m.half_arc)).is_true()  # inside
	assert_bool(MaceBehaviour.in_arc(Vector2(118, 0), 10.0, 1.0, m.reach, m.half_arc)).is_true()  # at the edge
	assert_bool(MaceBehaviour.in_arc(Vector2(125, 0), 10.0, 1.0, m.reach, m.half_arc)).is_false()  # past it
	assert_bool(MaceBehaviour.in_arc(Vector2(0, -80), 0.0, 1.0, m.reach, m.half_arc)).is_false()  # straight up: past ±80°
	assert_bool(MaceBehaviour.in_arc(Vector2(-60, 0), 10.0, 1.0, m.reach, m.half_arc)).is_false()  # behind


func test_mace_hits_hard_and_sets_green_fire() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tests/scenes/test_area.tscn")
	var player: Player = runner.find_child("Player")
	var dummy: Enemy = runner.find_child("Dummy1")
	await runner.simulate_frames(2)
	var w: WeaponDef = load("res://content/weapons/burning_mace.tres")
	player.face = 1
	dummy.position = player.position + Vector2(80, 10)
	dummy.hp = 1000.0  # (the saved level scales damage: keep it alive to see the fire)
	var hp: float = dummy.hp
	var hit: Array[Enemy] = (w.behaviour as MaceBehaviour).land(player.primary, w, {})
	assert_array(hit).contains([dummy])
	assert_float(dummy.hp).is_equal_approx(hp - 9.0 * Combat.damage_scale(), 0.001)
	assert_bool(dummy.has_status(&"burn_green")).is_true()
	assert_float(Combat.current.stop).is_greater(0.0)


# ---------------- the Honey Axe ----------------

const AXE: String = "res://content/weapons/honey_axe.tres"


## A test room with the Honey Axe as the only primary, ticked once (so it's listening).
func _axe_room() -> GdUnitSceneRunner:
	var w: WeaponDef = load(AXE)
	Run.begin([w] as Array[WeaponDef], [] as Array[WeaponDef])
	var runner: GdUnitSceneRunner = scene_runner("res://tests/scenes/test_area.tscn")
	await runner.simulate_frames(3)
	return runner


func _bees_out(player: Player, w: WeaponDef) -> int:
	var st: Dictionary = player.primary._states[w]
	return Combat.current.bullets.count_from(st.bee_source) if st.has("bee_source") else 0


func test_axe_hits_release_bees_and_bees_never_make_bees() -> void:
	var runner: GdUnitSceneRunner = await _axe_room()
	var player: Player = runner.find_child("Player")
	var dummy: Enemy = runner.find_child("Dummy1")
	var w: WeaponDef = load(AXE)
	Combat.current.bullets.clear()
	Events.hit.emit(player.primary.source_of(w), dummy, { "damage": 3.0, "dir": Vector2.RIGHT, "status": false })
	assert_int(_bees_out(player, w)).is_equal(2)
	var st: Dictionary = player.primary._states[w]
	Events.hit.emit(st.bee_source, dummy, { "damage": 0.6, "dir": Vector2.RIGHT, "status": false })  # a sting
	assert_int(_bees_out(player, w)).is_equal(2)
	Events.hit.emit(null, dummy, { "damage": 1.0, "dir": Vector2.ZERO, "status": true })  # a status tick
	assert_int(_bees_out(player, w)).is_equal(2)
	Run.end()


func test_bee_cap_holds() -> void:
	var runner: GdUnitSceneRunner = await _axe_room()
	var player: Player = runner.find_child("Player")
	var dummy: Enemy = runner.find_child("Dummy1")
	var w: WeaponDef = load(AXE)
	var axe: HoneyAxeBehaviour = w.behaviour
	Combat.current.bullets.clear()
	for i: int in 40:
		Events.hit.emit(player.primary.source_of(w), dummy, { "damage": 3.0, "dir": Vector2.RIGHT, "status": false })
	assert_int(_bees_out(player, w)).is_equal(axe.bees_max)
	Run.end()


func test_bees_to_spawn() -> void:
	assert_int(HoneyAxeBehaviour.bees_to_spawn(0, 24, 2)).is_equal(2)
	assert_int(HoneyAxeBehaviour.bees_to_spawn(23, 24, 2)).is_equal(1)
	assert_int(HoneyAxeBehaviour.bees_to_spawn(24, 24, 2)).is_equal(0)
	assert_int(HoneyAxeBehaviour.bees_to_spawn(30, 24, 2)).is_equal(0)


# ---------------- L6: the real icicle, and the rolls ----------------

func test_icicle_is_harmless_and_pushes() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tests/scenes/test_area.tscn")
	var bullets: Bullets = runner.find_child("Bullets")
	var dummy: Enemy = runner.find_child("Dummy1")
	await runner.simulate_frames(2)
	var icicle: ProjectileDef = load("res://content/projectiles/icicle.tres")
	assert_float(icicle.damage).is_equal(0.0)
	assert_float(icicle.knock).is_greater(0.0)
	var hits: Array[int] = [0]
	var count: Callable = func(_s: HitSource, _e: Enemy, _i: Dictionary) -> void: hits[0] += 1
	Events.hit.connect(count)
	bullets.clear()
	var hp: float = dummy.hp
	var wobble: float = dummy.wobble
	var scythe: WeaponDef = load("res://content/weapons/scythe.tres")
	bullets.add(icicle, dummy.position - Vector2(30, 0), Vector2(900, 0), null, HitSource.of_weapon(scythe))
	await runner.simulate_frames(6)
	Events.hit.disconnect(count)
	assert_int(hits[0]).is_equal(0)
	assert_float(dummy.hp).is_equal(hp)
	assert_float(dummy.wobble).is_greater(wobble)


func test_tentidrill_roll_about_half_of_hitting_sweeps() -> void:
	seed(4242)
	var n: int = 0
	var tries: int = 20000
	for i: int in tries:
		if ScytheBehaviour.tentidrills_roll(0.5, true):
			n += 1
	assert_float(float(n) / tries).is_equal_approx(0.5, 0.02)
	for i: int in 1000:  # a sweep that hit nothing never rolls
		assert_bool(ScytheBehaviour.tentidrills_roll(0.5, false)).is_false()


func test_red_bee_roll_about_a_third_of_spawns() -> void:
	seed(4242)
	var n: int = 0
	var tries: int = 20000
	for i: int in tries:
		if HoneyAxeBehaviour.red_roll(0.35):
			n += 1
	assert_float(float(n) / tries).is_equal_approx(0.35, 0.02)


func test_red_bees_in_play_about_a_third_of_releases() -> void:
	var runner: GdUnitSceneRunner = await _axe_room()
	var player: Player = runner.find_child("Player")
	var dummy: Enemy = runner.find_child("Dummy1")
	var w: WeaponDef = load(AXE)
	var st: Dictionary = player.primary._states[w]
	seed(99)
	for i: int in 600:
		Combat.current.bullets.clear()  # (stay under the cap)
		Events.hit.emit(player.primary.source_of(w), dummy, { "damage": 3.0, "dir": Vector2.RIGHT, "status": false })
	assert_int(st.spawns).is_equal(600)
	assert_float(float(st.reds) / st.spawns).is_equal_approx(0.35, 0.06)
	Run.end()


func test_scythe_tentidrills_about_half_of_hitting_sweeps_in_play() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://tests/scenes/test_area.tscn")
	var player: Player = runner.find_child("Player")
	var dummy: Enemy = runner.find_child("Dummy1")
	await runner.simulate_frames(2)
	var w: WeaponDef = load("res://content/weapons/scythe.tres")
	var scythe: ScytheBehaviour = w.behaviour
	player.face = 1
	var st: Dictionary = {}
	seed(7)
	for i: int in 400:
		dummy.hp = 100000.0
		dummy.position = player.position + Vector2(120, 0)
		scythe.sweep(player.primary, w, st)
		Combat.current.bullets.clear()
	assert_float(float(st.get("drills", 0)) / 400.0).is_equal_approx(0.5, 0.07)
