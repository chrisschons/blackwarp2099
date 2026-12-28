extends Node
## The run being played (autoload `DungeonRun`; plans/dungeons.md): a chain of dungeons, the loadout
## carried from one into the next, until you die or leave. For the dungeon you're in: its layout, the
## room you're in, the rooms you've seen and what's done in each. DungeonDoors ask it where they lead;
## Areas asks it which door you arrive at. DungeonRoom fills the rooms.
## Quitting: the loadout is kept as it was at the start of the dungeon you're in (`checkpoint`), and
## the game comes back there. Dying or leaving forgets it.

signal entered(room: int)

const ROOMS_DIR: String = "res://areas/dungeon/"
## Dungeon areas' ids are this and the room's id ("dungeon-hall-a"), so they never match a world area.
const ID_PREFIX: String = "dungeon-"
## The entry room's own entrance, where a run starts.
const START: String = "start"

var layout: DungeonLayout
## Which dungeon of the chain, from 1. Kept after the run ends.
var number: int = 0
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
## Seconds played and enemies killed this run, all its dungeons together.
var time: float = 0.0
var kills: int = 0

var _down: Dictionary = {}  ## rooms done with
var _visits: Dictionary = {}  ## room → times you've come in
var _left: Dictionary = {}  ## room → the run's time when you last left it
var _opened: Dictionary = {}  ## combat rooms you've beaten once: their passages never close again
var _broken: Dictionary = {}  ## room → { which: true }: the breakable things broken in it
var _began: float = 0.0  ## the run's time when this dungeon began
## What the guardian left and you haven't taken.
var reward: Array[WeaponDef] = []
## Room → the summons its fight left that you haven't taken (empty: taken).
var found: Dictionary = {}
var _end: DungeonEnd
var _scenes: Dictionary = {}  ## room id → PackedScene, all loaded at the start so doors don't wait
var _face: int = 0  ## the way you faced going through a top or bottom door


func _ready() -> void:
	map = DungeonMap.new()
	add_child(map)
	_end = DungeonEnd.new()
	add_child(_end)
	def = DungeonDef.main()
	Events.player_died.connect(_on_died)
	Areas.entered.connect(func(area: Area) -> void:
		if holds(area):
			area.add_child(DungeonRoom.new()))


func _process(delta: float) -> void:
	if active() and not get_tree().paused:
		time += delta


func active() -> bool:
	return layout != null


## Start a run: dungeon 1 with the starting weapon and summon, in this layout (none: a random one).
func begin(first: DungeonLayout = null) -> void:
	var primaries: Array[WeaponDef] = []
	var specials: Array[WeaponDef] = []
	for w: WeaponDef in def.start_weapons:
		(primaries if w.slot == WeaponDef.Slot.PRIMARY else specials).append(w)
	Run.begin(primaries, specials)
	time = 0.0
	kills = 0
	_set_dungeon(1, first)
	_go_in()


## Straight to the guardian of dungeon `n` (the bench), four minutes in, with about what you'd carry by
## then: a weapon and two summons more for each dungeon before it, from the layout's seed.
func practise(n: int, in_layout: DungeonLayout) -> void:
	var primaries: Array[WeaponDef] = []
	var specials: Array[WeaponDef] = []
	for w: WeaponDef in def.start_weapons:
		(primaries if w.slot == WeaponDef.Slot.PRIMARY else specials).append(w)
	Run.begin(primaries, specials)
	var rng: RandomNumberGenerator = DungeonLayout.stream(in_layout.run_seed, "practise")
	for slot: WeaponDef.Slot in [WeaponDef.Slot.PRIMARY, WeaponDef.Slot.SPECIAL]:
		var pool: Array[WeaponDef] = DungeonDef.pool().filter(func(w: WeaponDef) -> bool: return w.slot == slot)
		var held: Array[WeaponDef] = Run.slots_for(pool[0])
		for i: int in (n - 1) * (1 if slot == WeaponDef.Slot.PRIMARY else 2):
			var full: bool = held.size() >= Run.slots_max(pool[0])
			var from: Array[WeaponDef] = held if full else pool
			Run.take(from[rng.randi_range(0, from.size() - 1)])
	time = 0.0
	kills = 0
	_set_dungeon(n, in_layout)
	_began = -240.0
	var to: int = layout.guardian()
	for door: String in layout.rooms[to].def.doors:
		if not layout.through(to, door).is_empty():
			_enter(to, door)
	Areas.go_scene(scene())


## On to the next dungeon with everything you carry.
func next() -> void:
	_set_dungeon(number + 1)
	_go_in()


## The dungeon a saved run is in (0: no run is saved).
func saved() -> int:
	var d: Dictionary = Progress.dungeon
	return maxi(1, int(d.get("number", 1))) if d.get("kit") is Dictionary else 0


## A saved run: at the start of its dungeon again, with its loadout (then open `scene()`).
## False: there's none.
func resume() -> bool:
	var d: Dictionary = Progress.dungeon
	if d.is_empty() or not d.get("kit") is Dictionary:
		return false
	Run.from_save(d.kit)
	if not Run.active:
		return false
	time = 0.0
	kills = 0
	var seed_value: int = int(d.get("seed", -1))
	_set_dungeon(maxi(1, int(d.get("number", 1))), DungeonLayout.make(def, seed_value) if seed_value >= 0 else null)
	_enter(0, START)
	return true


## Keep the loadout as it is now, to come back to at the start of dungeon `n` (its layout's seed, or
## -1: not made yet).
func checkpoint(n: int, seed_value: int) -> void:
	Progress.dungeon = { "number": n, "kit": Run.to_save(), "seed": seed_value }
	Progress.save_file()


func _set_dungeon(n: int, in_layout: DungeonLayout = null) -> void:
	number = n
	layout = in_layout
	while layout == null:
		layout = DungeonLayout.make(def, randi() % 1000000)
	for r: DungeonLayout.Placed in layout.rooms:
		if not _scenes.has(r.def.id):
			_scenes[r.def.id] = load(scene_path(r.def.id))
	visited = {}
	_down = {}
	_visits = {}
	_left = {}
	_opened = {}
	_broken = {}
	reward = []
	found = {}
	_began = time
	_face = 0


func _go_in() -> void:
	checkpoint(number, layout.run_seed)
	if Combat.current != null and Combat.current.player != null:  # (your health comes along)
		Combat.current.player.hp = Combat.current.player.max_hp
	_enter(0, START)
	Areas.go_scene(scene())


## Out: to where the run was started from, else back into the world.
func give_up() -> void:
	var to: String = back_to
	leave()
	if to != "":
		get_tree().change_scene_to_file(to)
	else:
		Areas.start()


## Out through the tear: this dungeon is done. On, or home.
func win() -> void:
	_end.show_for(number, time, kills, not reward.is_empty())


## The run is over (or was left). You keep what you carry.
func leave() -> void:
	if not active():
		return
	_forget()
	set_aside()


## Out of the run without forgetting it: `resume` comes back to it (the title screen, as quitting does).
func set_aside() -> void:
	layout = null
	visited = {}
	reward = []
	_scenes = {}


func _forget() -> void:
	Progress.dungeon = {}
	Progress.save_file()


## Dying forgets the saved run at once, so quitting from the death screen can't undo it.
func _on_died() -> void:
	if active():
		_forget()


## Enemies' health is multiplied by this (1 outside a run).
func enemy_health() -> float:
	return def.health_at(number) if active() else 1.0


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
	Areas.go_scene(scene())


## The scene of the room you're in.
func scene() -> PackedScene:
	return _scenes[layout.rooms[room].def.id]


func _enter(to: int, door: String) -> void:
	_left[room] = time
	_visits[to] = int(_visits.get(to, 0)) + 1
	room = to
	at = door
	visited[to] = true
	entered.emit(to)


# ---------------- what's done ----------------

## The danger now: higher in each dungeon, and rising while you're in it.
func danger() -> float:
	return def.danger_at(number, time - _began)


## `most` enemies at once, or fewer when that's too many for the danger now (in a run only).
func crowd(most: int) -> int:
	if not active():
		return most
	return mini(most, def.guardian_crowd_at(number) if with_guardian() else def.crowd_at(danger()))


## Are you in the guardian's room?
func with_guardian() -> bool:
	return active() and layout.rooms[room].def.kind == DungeonRoomDef.Kind.GUARDIAN


## How many more the guardian may let out itself: it can go a quarter over its room's crowd, so it
## still does when the waves have filled the room, and never further. No limit anywhere else.
func guardian_space() -> int:
	if not with_guardian() or Combat.current == null:
		return 1000
	var here: int = Combat.current.enemies.filter(func(e: Enemy) -> bool: return e.alive() and not e is Breakable).size()
	return maxi(0, roundi(def.guardian_crowd_at(number) * 1.25) - here)


## What the guardian offers: any weapons and summons, one of them a copy of a summon you hold once
## summons come faster (def.summons_from).
func guardian_offers() -> Array[WeaponDef]:
	return _offers(DungeonDef.pool(), "reward:%d" % number)


## What winning this room's fight offers: summons, in the arena, from dungeon def.summons_from on.
## Once a dungeon, so none if it already has.
func room_offers() -> Array[WeaponDef]:
	if number < def.summons_from or found.has(room) or layout.rooms[room].def.kind != DungeonRoomDef.Kind.ARENA:
		return []
	return _offers(DungeonDef.pool().filter(func(w: WeaponDef) -> bool: return w.slot == WeaponDef.Slot.SPECIAL),
		"summons:%d" % number)


func _offers(pool: Array[WeaponDef], stream: String) -> Array[WeaponDef]:
	var rng: RandomNumberGenerator = DungeonLayout.stream(layout.run_seed, stream)
	var out: Array[WeaponDef] = DungeonDef.draw_offers(pool, def.offers, rng)
	return DungeonDef.with_a_copy(out, Run.specials, rng) if number >= def.summons_from else out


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


## Are this room's passages free: its first fight is won. They never close again.
func opened() -> bool:
	return _opened.has(room)


func set_opened() -> void:
	_opened[room] = true


## Breakable things stay broken for the rest of this dungeon (they'd be free ink otherwise).
func set_broken(which: int) -> void:
	(_broken.get_or_add(room, {}) as Dictionary)[which] = true


func is_broken(which: int) -> bool:
	return (_broken.get(room, {}) as Dictionary).has(which)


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
