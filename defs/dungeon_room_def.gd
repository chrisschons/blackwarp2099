@tool
class_name DungeonRoomDef
extends Resource
## One handmade dungeon room, as the layout generator sees it (plans/dungeons.md): its kind, its
## size in cells (1920 × 1080 each) and where its doors can be. The room's scene
## is areas/dungeon/<id>.tscn (from DG2).

enum Kind { ENTRY, SMALL, MEDIUM, LONG, TALL, ARENA, VAULT, REST, GUARDIAN }

const CELL: Vector2 = Vector2(1920, 1080)
## Side letter → the step to the cell on the other side of the door.
const STEP: Dictionary = { "L": Vector2i.LEFT, "R": Vector2i.RIGHT, "T": Vector2i.UP, "B": Vector2i.DOWN }
const FACING: Dictionary = { "L": "R", "R": "L", "T": "B", "B": "T" }

@export var id: StringName
@export var kind: Kind = Kind.SMALL
## Width and height in cells.
@export var cells: Vector2i = Vector2i.ONE
## Half size (the vault): its cells are 960 × 540, though it takes up whole ones in the layout.
@export var compact: bool = false
## Door ids: the side (L, R, T, B) and the cell along it, counted from the left or the top. "R3" is
## on the right side of the fourth row.
@export var doors: PackedStringArray = []
## Seconds its fight should take (for the run length estimate).
@export_range(0, 300, 1, "suffix:s") var fight_time: float = 15.0
## What it can spend on the enemies waiting in it (DungeonDef.foes have the prices). 0: no fight.
@export_range(0, 200, 1) var budget: int = 0
## Then more come out of tears for this long, up to `wave_count` of them alive at once. Both the
## budget and the count grow with the run's danger.
@export_range(0, 120, 1, "suffix:s") var wave_time: float = 0.0
@export_range(0, 100, 1) var wave_count: int = 0


## World size of the room.
func size() -> Vector2:
	return Vector2(cells) * cell_size()


## One of its cells in the world.
func cell_size() -> Vector2:
	return CELL * 0.5 if compact else CELL


static func side(door: String) -> String:
	return door.left(1)


## The cell (within the room) this door is on.
func door_cell(door: String) -> Vector2i:
	var i: int = door.substr(1).to_int()
	match side(door):
		"L":
			return Vector2i(0, i)
		"R":
			return Vector2i(cells.x - 1, i)
		"T":
			return Vector2i(i, 0)
	return Vector2i(i, cells.y - 1)


## The cell just outside this door, in the room's own cells.
func door_out(door: String) -> Vector2i:
	return door_cell(door) + (STEP[side(door)] as Vector2i)


## A door id this room could have: a known side, a whole number, inside the room.
func door_ok(door: String) -> bool:
	return STEP.has(side(door)) and door.substr(1).is_valid_int() \
		and Rect2i(Vector2i.ZERO, cells).has_point(door_cell(door))
