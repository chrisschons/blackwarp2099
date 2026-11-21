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
	assert_int(Run.primaries.size()).is_equal(3)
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
	var runner: GdUnitSceneRunner = scene_runner("res://rooms/test_room.tscn")
	var dummy: Enemy = runner.find_child("Dummy1")
	await runner.simulate_frames(2)
	var combat: Combat = Combat.current
	var before: int = combat.pickups.count()
	combat.damage_enemy(dummy, 1000.0, Vector2.RIGHT, 0.0, 0.0, 0.0, true, HitSource.of_weapon(_test_legendary()))
	assert_int(combat.pickups.count() - before).is_equal(dummy.def.ink + dummy.def.scrap * 2)


# ---------------- harmless hits ----------------

func test_harmless_shot_pushes_without_a_hit() -> void:
	var runner: GdUnitSceneRunner = scene_runner("res://rooms/test_room.tscn")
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
	var runner: GdUnitSceneRunner = scene_runner("res://rooms/test_room.tscn")
	var dummy: Enemy = runner.find_child("Dummy1")
	await runner.simulate_frames(2)
	var heavy: EnemyDef = dummy.def.duplicate()
	heavy.mass = 2.0
	dummy.def = heavy
	dummy.vel = Vector2.ZERO
	Combat.current.push_enemy(dummy, Vector2.RIGHT, 220.0, Color.WHITE)
	assert_float(dummy.vel.x).is_equal_approx(110.0, 0.001)
	assert_float(dummy.flash).is_equal(0.0)
