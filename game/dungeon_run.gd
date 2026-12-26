extends Node
## The dungeon run being played (autoload `DungeonRun`; plans/dungeons.md DG2): the layout, the room
## you're in and the rooms you've seen. DungeonDoors ask it where they lead; Areas asks it which
## door you arrive at. It also remembers what's done in each room, holds the run's own kit (yours is
## put aside until it ends) and hands out the weapons and summons that drop. DungeonRoom fills the
## rooms.

signal entered(room: int)

const ROOMS_DIR: String = "res://areas/dungeon/"
## Dungeon areas' ids are this and the room's id ("dungeon-hall-a"), so they never match a world area.
const ID_PREFIX: String = "dungeon-"
## The entry room's own entrance, where a run starts.
const START: String = "start"

var layout: DungeonLayout
## The room you're in (its number in the layout).
var room: int = 0
## The door you came in by, in that room (START at the start).
var at: String = START
## Room numbers you've been in.
var visited: Dictionary = {}
## The scene Backspace goes back to (debug builds; the bench sets it).
var back_to: String = ""

## The corner map and the full map (Tab).
var map: DungeonMap

var def: DungeonDef
## Seconds played and enemies killed this run.
var time: float = 0.0
var kills: int = 0

var _down: Dictionary = {}  ## rooms done with
var _visits: Dictionary = {}  ## room → times you've come in
var _left: Dictionary = {}  ## room → the run's time when you last left it
var _prized: Dictionary = {}
var _drops: RandomNumberGenerator
var _drop_chance: float = 0.0
var _kept: Dictionary = {}  ## your own loadout, while a run has its own (Run.put_aside)
var _weapons: Array[WeaponDef] = []
var _end: DungeonEnd
var _scenes: Dictionary = {}  ## room id → PackedScene, all loaded at the start so doors don't wait
var _face: int = 0  ## the way you faced going through a top or bottom door


func _ready() -> void:
	map = DungeonMap.new()
	add_child(map)
	_end = DungeonEnd.new()
	add_child(_end)
	Areas.entered.connect(func(area: Area) -> void:
		if holds(area):
			area.add_child(DungeonRoom.new()))


func _process(delta: float) -> void:
	if active() and not get_tree().paused:
		time += delta


func active() -> bool:
	return layout != null


## Start a run in this layout, at its entry.
func start(new_layout: DungeonLayout) -> void:
	for r: DungeonLayout.Placed in new_layout.rooms:
		if not _scenes.has(r.def.id):
			_scenes[r.def.id] = load(scene_path(r.def.id))
	if _kept.is_empty():
		_kept = Run.put_aside()
	def = DungeonDef.main()
	layout = new_layout
	visited = {}
	_down = {}
	_visits = {}
	_left = {}
	_prized = {}
	time = 0.0
	kills = 0
	_face = 0
	_drops = DungeonLayout.stream(layout.run_seed, "drops")
	_drop_chance = 0.0
	_start_kit()
	if Combat.current != null and Combat.current.player != null:  # (your health comes along)
		Combat.current.player.hp = Combat.current.player.max_hp
	_enter(0, START)
	Areas.go_scene(_scenes[layout.rooms[0].def.id])


## The first weapon and the first summon you carry, and your heavy. (Carrying none, the player's own
## slots give one of each.)
func _start_kit() -> void:
	var one: Array[WeaponDef] = []
	one.assign((_kept.primaries as Array).slice(0, 1))
	var two: Array[WeaponDef] = []
	two.assign((_kept.specials as Array).slice(0, 1))
	if one.is_empty() and two.is_empty():
		Run.end()
	else:
		Run.begin(one, two)
	Run.heavy = _kept.heavy


## The same layout from the start.
func retry() -> void:
	start(layout)


## Out: to where the run was started from, else back into the world.
func give_up() -> void:
	var to: String = back_to
	leave()
	if to != "":
		get_tree().change_scene_to_file(to)
	else:
		Areas.start()


## Out through the tear: the run is won.
func win() -> void:
	_end.show_for(time, visited.size(), layout.rooms.size(), kills, layout.run_seed)


## The run is over (or was left): your own loadout comes back.
func leave() -> void:
	if not active():
		return
	Run.put_back(_kept)
	_kept = {}
	_down = {}
	layout = null
	visited = {}
	_scenes = {}


## Does this door of the room you're in lead anywhere?
func leads(door: String) -> bool:
	return active() and not layout.through(room, door).is_empty()


## Through a door of the room you're in.
func go(door: String) -> void:
	if not leads(door) or Areas.going():
		return
	var to: Array = layout.through(room, door)
	var p: Player = Combat.current.player if Combat.current != null else null
	_face = p.face if p != null and DungeonRoomDef.side(door) in ["T", "B"] else 0
	_enter(to[0], to[1])
	Areas.go_scene(_scenes[layout.rooms[room].def.id])


func _enter(to: int, door: String) -> void:
	_left[room] = time
	_visits[to] = int(_visits.get(to, 0)) + 1
	room = to
	at = door
	visited[to] = true
	entered.emit(to)


# ---------------- what's done, what drops ----------------

## The danger now: 1 at the start, rising with the run's time.
func danger() -> float:
	return def.danger_at(time)


## Is the room you're in done with: cleared, its vault or spring used, its guardian dead?
func is_down() -> bool:
	return _down.has(room)


func set_down() -> void:
	_down[room] = true


## Times you've come into the room you're in (1: the first).
func visit() -> int:
	return _visits.get(room, 1)


## Coming into a fight: a room you cleared fills up again when you've been away for def.reset_after.
func refill() -> void:
	if is_down() and time - float(_left.get(room, time)) >= def.reset_after:
		_down.erase(room)


## True the first time it's asked in each room this run (the arena's prize comes once).
func first_time() -> bool:
	if _prized.has(room):
		return false
	_prized[room] = true
	return true


## A kill: each one without a drop makes the next likelier.
func maybe_drop(at_: Vector2) -> void:
	_drop_chance += def.drop_step
	if _drops.randf() < _drop_chance:
		drop_weapon(at_)


## Drop a weapon or a summon you don't have, if there's room for one.
func drop_weapon(at_: Vector2) -> void:
	var pickups: Pickups = Combat.current.pickups
	var one: Array[WeaponDef] = Run.primaries.duplicate()
	var two: Array[WeaponDef] = Run.specials.duplicate()
	for w: WeaponDef in pickups.weapons():  # (counting what's lying about)
		(one if w.slot == WeaponDef.Slot.PRIMARY else two).append(w)
	var w: WeaponDef = DungeonFill.pick_weapon(DungeonFill.findable(all_weapons(), one, two, def.weapons_max), _drops)
	if w != null:
		_drop_chance = 0.0
		pickups.drop_weapon(at_, w)


func take_weapon(w: WeaponDef) -> void:
	WeaponDef.add_to(Run.primaries if w.slot == WeaponDef.Slot.PRIMARY else Run.specials, w)
	Run.changed.emit()
	Events.weapon_found.emit(w)
	Sfx.play(&"level_up")


func all_weapons() -> Array[WeaponDef]:
	if _weapons.is_empty():
		for f: String in ResourceLoader.list_directory("res://content/weapons"):
			if f.ends_with(".tres"):
				_weapons.append(load("res://content/weapons".path_join(f)))
	return _weapons


func relic_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for f: String in ResourceLoader.list_directory(RelicDef.DIR):
		if f.ends_with(".tres"):
			out.append(StringName(f.get_basename()))
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return out


## Is this area the room of the run you're in?
func holds(area: Area) -> bool:
	return active() and String(area.id) == ID_PREFIX + String(layout.rooms[room].def.id)


## Where you arrive in it (called by Areas). Going up or down keeps the way you faced.
func arrival(area: Area) -> Entrance:
	var e: Entrance = area.entrance(StringName(at))
	if e != null and _face != 0:
		e.face = _face
	return e


static func scene_path(id: StringName) -> String:
	return ROOMS_DIR + String(id).replace("-", "_") + ".tscn"


## Debug builds: Backspace leaves the run for the scene it was started from.
func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if not OS.is_debug_build() or not active() or back_to == "" or Areas.going() or get_tree().paused:
		return
	if k != null and k.pressed and not k.echo and k.physical_keycode == KEY_BACKSPACE:
		leave()
		get_tree().change_scene_to_file(back_to)
