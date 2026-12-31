class_name EnemyTest
extends Node2D
## Every kind of enemy, a batch at a time, and you can't die. Open enemy_test.tscn and press F6.
## Kill a batch and the next kind comes; after the last, the first again.
## N / B: the next or last kind. H: the next mid-size one (Weaver, Clasper, Torcher and the rest).
## G: the next of the newest or just changed ones (NEWEST), mid-size and bosses last.
## P: your weapons and relics (Respawn there starts this kind again).
## New enemies in content/enemies/ join by themselves. Those in content/dungeon.tres come first, the
## cheapest first and in batches sized by their cost there; bosses come last, one at a time.

const ENEMIES: String = "res://content/enemies/"
## Targets that do nothing.
const SKIP: Array[String] = ["dummy", "bigdummy"]
## What G goes through: the kinds to look at now. Change it as new ones come.
const NEWEST: Array[String] = ["lasher", "gulper", "turret-heavy", "gunner", "cannoneer", "warp-wyrmling",
	"warded-eye", "warp-wyrm", "idol", "idol-six", "maw"]
## Kinds that do nothing alone come with these, close by, one of it at a time.
const COMPANY: Dictionary[String, Array] = { "warden": ["bulwark", "orbiter", "orbiter", "chaser", "chaser", "chaser"] }
## These come two at a time, one each side of you.
const EACH_SIDE: Array[String] = ["cannoneer"]
## Those not in content/dungeon.tres that stand on terrain (the rest start in the air).
const PLACED: Dictionary[String, DungeonFoe.Where] = { "turret-gun": DungeonFoe.Where.SURFACE, "turret-heavy": DungeonFoe.Where.SURFACE }
## Next batch this long after the last one dies (and pieces of ones that broke have come out).
const REST: float = 1.6
## They hold still this long as they arrive.
const WAIT: float = 0.8
## Bosses that are left out: one of the dungeons' eyes is enough here.
const SKIP_BOSSES: Array[String] = ["eye_boss", "dungeon-eye-b", "dungeon-eye-c", "dungeon-eye-d"]
## This far from you.
const NEAR: float = 380.0
const FAR: float = 760.0
## The last few are pointed at from the screen's edge.
const POINT_AT: int = 6
## Where you start, as a share of the room.
const START: Vector2 = Vector2(0.5, 0.36)
const CREAM: Color = Color("#ece4d0")

## Where you fight.
@export var room: PackedScene = preload("res://areas/dungeon/arena.tscn")
## What a batch costs, by the costs in content/dungeon.tres: more makes every batch bigger.
@export_range(1, 200, 1) var budget: int = 18
## The most lots in a batch (a lot is one, or a pack of swarmers).
@export_range(1, 40, 1) var lots_max: int = 8

static var _last: int = 0  ## the kind you were on, for Respawn

var kinds: Array[DungeonFoe] = []
var at: int = 0
var _area: Area
var _was_god: bool = false
var _waiting: Array[Enemy] = []
var _wait: float = 0.0
var _rest: float = 0.0
var _hud: Control


func _enter_tree() -> void:
	_was_god = Tune.god
	Tune.god = true


func _exit_tree() -> void:
	Tune.god = _was_god


func _ready() -> void:
	kinds = find_kinds()
	_area = room.instantiate()
	var start: Entrance = Entrance.new()  # (before the Area places the player)
	start.id = &"enemy-test"
	start.position = _area.size * START
	_area.add_child(start)
	start.owner = _area  # (it only looks among its own)
	_area.default_entrance = start.id
	add_child(_area)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 4  # with the HUD
	add_child(layer)
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.draw.connect(_draw_hud)
	layer.add_child(_hud)
	go(recall())


# What another scene like this one changes (tools/enemy_test_2): its kinds, who comes with them, how far off they
# start, where it was, and the lines on the screen.

func find_kinds() -> Array[DungeonFoe]:
	return all_kinds()


func friends(foe: DungeonFoe) -> Array[EnemyDef]:
	var out: Array[EnemyDef] = []
	out.assign(company(foe).map(func(id: String) -> EnemyDef: return load(ENEMIES + id + ".tres")))
	return out


func distances(_foe: DungeonFoe) -> Vector2:
	return Vector2(NEAR, FAR)


func recall() -> int:
	return _last


func remember(i: int) -> void:
	_last = i


## Before the count under its name.
func group(_i: int) -> String:
	return ""


func hint() -> String:
	return "N  next    B  back    H  next mid-size    G  next new one    P  weapons"


## Every kind, in the order they come.
static func all_kinds() -> Array[DungeonFoe]:
	var out: Array[DungeonFoe] = DungeonDef.main().foes.duplicate()
	var have: Dictionary = {}
	for f: DungeonFoe in out:
		have[f.enemy.resource_path] = true
	var others: Array[EnemyDef] = []
	var pieces: Dictionary = {}  # (what others break into come out of those)
	for file: String in ResourceLoader.list_directory(ENEMIES):
		if not file.ends_with(".tres") or (SKIP + SKIP_BOSSES).has(file.get_basename()):
			continue
		var e: EnemyDef = load(ENEMIES + file)
		if e.brain != null and e.brain.get("breaks_into") != null:
			pieces[(e.brain.get("breaks_into") as EnemyDef).resource_path] = true
		if not have.has(e.resource_path):
			others.append(e)
	for e: EnemyDef in others:
		if not pieces.has(e.resource_path):
			var f: DungeonFoe = DungeonFoe.new()
			f.enemy = e
			f.cost = clampi(roundi(e.hp / 5.0), 3, 20)
			f.where = PLACED.get(e.resource_path.get_file().get_basename(), DungeonFoe.Where.AIR)
			out.append(f)
	var order: Dictionary = {}  # (sort_custom doesn't keep ties in order)
	for i: int in out.size():
		order[out[i]] = (1000000 if out[i].enemy.boss_bar else 0) + out[i].cost * 1000 + i
	out.sort_custom(func(a: DungeonFoe, b: DungeonFoe) -> bool: return order[a] < order[b])
	return out


## How many of this kind come at once.
func batch_size(foe: DungeonFoe) -> int:
	return size_by_cost(foe)


func size_by_cost(foe: DungeonFoe) -> int:
	if each_side(foe):
		return 2
	return 1 if foe.enemy.boss_bar or not company(foe).is_empty() else clampi(roundi(float(budget) / foe.cost), 1, lots_max) * foe.pack


static func each_side(foe: DungeonFoe) -> bool:
	return EACH_SIDE.has(foe.enemy.resource_path.get_file().get_basename())


## Who comes along with one of this kind.
static func company(foe: DungeonFoe) -> Array:
	return COMPANY.get(foe.enemy.resource_path.get_file().get_basename(), [])


## The mid-size ones: seldom out of a tear.
static func mid_size(foe: DungeonFoe) -> bool:
	return foe.wave_weight < 1.0


## The next of the NEWEST after this kind (the first of them after the last).
func newest_after(i: int) -> int:
	for id: String in NEWEST.slice(NEWEST.find(_id(i)) + 1) + NEWEST:
		for k: int in kinds.size():
			if _id(k) == id:
				return k
	return i


func _id(i: int) -> String:
	return kinds[i].enemy.resource_path.get_file().get_basename()


## The next mid-size kind after this one, round again after the last.
func next_mid_size() -> int:
	for i: int in range(1, kinds.size() + 1):
		if mid_size(kinds[(at + i) % kinds.size()]):
			return (at + i) % kinds.size()
	return at


## Bring in this kind, in place of what's here.
func go(i: int) -> void:
	at = posmod(i, kinds.size())
	remember(at)
	_rest = 0.0
	_waiting.clear()
	var combat: Combat = Combat.current
	for e: Enemy in combat.enemies.duplicate():
		e.set_physics_process(false)  # (or one could let another out as it goes)
		e.queue_free()
	combat.bullets.cut_enemy_shots(func(_p: Vector2, _r: float) -> bool: return true, CREAM)
	var foe: DungeonFoe = kinds[at]
	var n: int = batch_size(foe)
	var turn: float = 0.0 if each_side(foe) else randf() * TAU
	for k: int in n:
		_bring(foe, _spot(foe, turn + TAU * k / n))
	var first: Vector2 = _waiting[0].position
	for def: EnemyDef in friends(foe):
		var other: DungeonFoe = DungeonFoe.new()
		other.enemy = def
		_bring(other, _spot(other, (first - combat.player.position).angle() + randf_range(-0.35, 0.35)))
	Sfx.play(&"tear", combat.player.position)
	_wait = WAIT


func _bring(foe: DungeonFoe, at_: Vector2) -> void:
	var combat: Combat = Combat.current
	var e: Enemy = Enemy.new()
	e.def = foe.enemy
	e.respawns = false
	e.drops = false  # (ink here would level you up in your real save)
	e.hunts = true
	if DungeonDef.main().guardians.has(foe.enemy):
		e.health = DungeonDef.main().guardian_health
	e.position = at_
	_area.add_child(e)
	e.set_physics_process(false)
	_waiting.append(e)
	combat.fx.play(EffectDef.find(&"dissolve-burst"), { "at": e.position, "color": foe.enemy.color })


## Open air (or ground, or a wall) round you, this way if there's any.
func _spot(foe: DungeonFoe, angle: float) -> Vector2:
	var player: Vector2 = Combat.current.player.position
	var r: float = foe.enemy.radius
	var inside: Rect2 = Rect2(Vector2.ZERO, _area.size).grow(-r)
	var far: Vector2 = distances(foe)
	var p: Vector2 = player
	for i: int in 40:
		var from: Vector2 = player + Vector2.from_angle(angle + randf_range(-0.05, 0.05) * i) * randf_range(far.x, far.y)
		if not inside.has_point(from) or _area.solids.has_point(from):
			continue
		p = DungeonRoom.place(_area.solids, foe, from, 0)
		if inside.has_point(p) and not _area.solids.has_point(p) and p.distance_to(player) > far.x * 0.6:
			return p
	return _area.solids.push_out(player + Vector2(0.0, far.x), r)


## What's left of the batch: pieces of ones that broke and what a hive let out count too.
func alive() -> Array[Enemy]:
	return Combat.current.enemies.filter(func(e: Enemy) -> bool:
		return is_instance_valid(e) and not e.is_queued_for_deletion() and e.alive() and e.is_foe())


func _physics_process(delta: float) -> void:
	Redraw.once(_hud)
	if Combat.frozen():
		return
	if not _waiting.is_empty():
		_wait -= delta
		if _wait <= 0.0:
			for i: int in _waiting.size():
				if is_instance_valid(_waiting[i]):
					_waiting[i].set_physics_process(true)
			_waiting.clear()
	_rest = _rest + delta if alive().is_empty() else 0.0
	if _rest >= REST:
		go(at + 1)


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.physical_keycode:
		KEY_N:
			go(at + 1)
		KEY_B:
			go(at - 1)
		KEY_H:
			go(next_mid_size())
		KEY_G:
			go(newest_after(at))


# ---------------- on the HUD ----------------

## Its name; numbered when several share one (the guardians).
func title(i: int) -> String:
	var same: Array[DungeonFoe] = kinds.filter(func(f: DungeonFoe) -> bool: return f.enemy.name == kinds[i].enemy.name)
	return kinds[i].enemy.name + (" %d" % (same.find(kinds[i]) + 1) if same.size() > 1 else "")


func _draw_hud() -> void:
	if Combat.current == null:
		return
	var left: Array[Enemy] = alive()
	var mid: float = _hud.size.x / 2.0
	DungeonRoom.label(_hud, title(at), Vector2(mid, 44.0), 32, CREAM)
	var state: String = "%d left" % left.size() if not left.is_empty() else "Next: " + title((at + 1) % kinds.size())
	DungeonRoom.label(_hud, "%s%d / %d   ·   %s" % [group(at), at + 1, kinds.size(), state], Vector2(mid, 72.0), 18, CREAM)
	DungeonRoom.label(_hud, hint(), Vector2(mid, _hud.size.y - 24.0), 16, Color(CREAM, 0.7))
	if left.size() <= POINT_AT:
		for e: Enemy in left:
			DungeonRoom.point_at(_hud, e.global_position, e.def.color)
