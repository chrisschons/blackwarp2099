class_name WorldDef
extends Resource
## The world (from the JS scenes/world.json): which rooms there are, in picker order, where each
## sits on the world map (for the world plugin; the game doesn't need it), the room a new game
## starts in, and every exit's link. Made by tools/room_import.gd from the rooms' exits.

## Room ids in picker order.
@export var order: Array[StringName] = []
## Room id → its place on the world map.
@export var positions: Dictionary = {}
## A new game starts here (at its first entrance).
@export var start: StringName
## Every exit: { "room", "to", "at" } (the room it's in, the room it leads to, the entrance there).
@export var links: Array[Dictionary] = []

const PATH: String = "res://content/world.tres"
const ROOMS_DIR: String = "res://rooms/world/"


static func load_world() -> WorldDef:
	return load(PATH) as WorldDef


## The scene file of a room.
static func scene_path(room_id: StringName) -> String:
	return ROOMS_DIR + String(room_id).replace("-", "_") + ".tscn"


func has_room(room_id: StringName) -> bool:
	return order.has(room_id)
