extends Node
## The dungeon run (autoload `Dungeon`; plans/dungeon-runs.md): a chain of dungeons, each some
## fight rooms and a boss, the loadout carried from one into the next, until you die or leave.
## This keeps track and travels; what happens inside a room is DungeonRoom's.
## Quitting: the loadout is kept as it was at the start of the dungeon you're in (`checkpoint`),
## and the game comes back there. Dying or leaving forgets it.

## A new dungeon began (its number, from 1).
signal began(number: int)
## The run is over (died, or left for the world).
signal ended

var def: DungeonDef
## True while a run goes on.
var active: bool = false
## Which dungeon of the chain, from 1. Kept after the run ends (the death screen shows it).
var number: int = 0
## This dungeon's rooms in order (the last is the boss's), and which one you're in.
var rooms: Array[StringName] = []
var index: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Where you were in the world, to go back to.
var _home: String = ""
var _home_at: String = ""


func _ready() -> void:
	def = DungeonDef.main()
	rng.randomize()
	Areas.entered.connect(_on_entered)
	Events.player_died.connect(_on_died)


## Start a new run: dungeon 1, with the starting weapon and summon.
func start() -> void:
	if not active:
		_remember_home()
	var primaries: Array[WeaponDef] = []
	var specials: Array[WeaponDef] = []
	for w: WeaponDef in def.start_weapons:
		(primaries if w.slot == WeaponDef.Slot.PRIMARY else specials).append(w)
	Run.begin(primaries, specials)
	var p: Player = _player()
	if p != null and not p.dead:
		p.hp = p.max_hp
	_enter_dungeon(1)


## The door out of a room: the next room, or the next dungeon after the boss's.
func next() -> void:
	if not active:
		return
	if index + 1 < rooms.size():
		index += 1
		Areas.go(rooms[index])
	else:
		_enter_dungeon(number + 1)


## The door home, after a boss: the run ends, and you keep what you carry out in the world.
func leave() -> void:
	var home: StringName = Areas.start_room(Areas.world, StringName(_home))
	var at: StringName = StringName(_home_at) if home == StringName(_home) else &""
	_end()
	Areas.go(home, at)


## Is this the boss's room?
func at_boss() -> bool:
	return index == rooms.size() - 1


## Enemies' health is multiplied by this (1 outside a run).
func enemy_health() -> float:
	return def.health_at(number) if active else 1.0


## A dungeon room opened with no run going (F8, or F6 on its scene): a run starts there, with the
## loadout you have.
func adopt(id: StringName) -> void:
	if active:
		return
	_remember_home()
	active = true
	number = 1
	rooms = def.pick_rooms(rng)
	index = rooms.size() - 1 if id == def.boss_room else 0
	rooms[index] = id
	checkpoint(number)


## Keep the loadout as it is now, to come back to at the start of dungeon `n`.
func checkpoint(n: int) -> void:
	Progress.dungeon = { "number": n, "kit": Run.to_save(), "home": _home, "home_at": _home_at }
	Progress.save_file()


## A saved run: back to the start of its dungeon, with its loadout. False: there's none.
func resume() -> bool:
	active = false
	var d: Dictionary = Progress.dungeon
	if d.is_empty() or not d.get("kit") is Dictionary:
		return false
	Run.from_save(d.kit)
	if not Run.active:
		return false
	_home = str(d.get("home", ""))
	_home_at = str(d.get("home_at", ""))
	_set_dungeon(maxi(1, int(d.get("number", 1))))
	return true


func is_dungeon_room(id: StringName) -> bool:
	return id == def.boss_room or def.fight_rooms.has(id)


func _enter_dungeon(n: int) -> void:
	_set_dungeon(n)
	checkpoint(n)
	Areas.go(rooms[0])


func _set_dungeon(n: int) -> void:
	active = true
	number = n
	rooms = def.pick_rooms(rng)
	index = 0
	began.emit(n)


func _remember_home() -> void:
	var in_dungeon: bool = is_dungeon_room(StringName(Progress.room))
	_home = "" if in_dungeon else Progress.room
	_home_at = "" if in_dungeon else Progress.at


func _end() -> void:
	if not active:
		return
	active = false
	Progress.dungeon = {}
	if is_dungeon_room(StringName(Progress.room)):  # so the save doesn't open in a dungeon room
		Progress.room = _home
		Progress.at = _home_at
	Progress.save_file()
	ended.emit()


## Dying ends it at once, so quitting from the death screen can't undo it.
func _on_died() -> void:
	_end()


## Out in the world some other way (F8, the P screen): the run is over.
func _on_entered(room: Area) -> void:
	if active and not is_dungeon_room(room.id):
		_end()


func _player() -> Player:
	return Combat.current.player if Combat.current != null else null
