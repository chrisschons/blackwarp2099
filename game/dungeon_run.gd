extends Node
## The dungeon run being played (autoload `DungeonRun`; plans/dungeons.md DG2): the layout, the room
## you're in and the rooms you've seen. DungeonDoors ask it where they lead; Areas asks it which
## door you arrive at. Enemies, rewards and the kit come in DG4.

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

var _scenes: Dictionary = {}  ## room id → PackedScene, all loaded at the start so doors don't wait
var _face: int = 0  ## the way you faced going through a top or bottom door


func _ready() -> void:
	map = DungeonMap.new()
	add_child(map)


func active() -> bool:
	return layout != null


## Start a run in this layout, at its entry.
func start(new_layout: DungeonLayout) -> void:
	for r: DungeonLayout.Placed in new_layout.rooms:
		if not _scenes.has(r.def.id):
			_scenes[r.def.id] = load(scene_path(r.def.id))
	layout = new_layout
	visited = {}
	_face = 0
	_enter(0, START)
	Areas.go_scene(_scenes[layout.rooms[0].def.id])


## The run is over (or was left).
func leave() -> void:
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
	room = to
	at = door
	visited[to] = true
	entered.emit(to)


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
