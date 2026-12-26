@tool
class_name DungeonDoor
extends Node2D
## A dungeon room's door (plans/dungeons.md): a gap in the wall at the area's edge. Fly into it and
## you're in the next room; no button. Place it on the edge, in the middle of the gap. Its children:
## an Entrance with the same id as `door`, just inside the room, and `Plug`, a solid AreaShape that
## fills the gap. When the door leads nowhere this run, the plug stays; when it does, it's gone.

## Gaps the rooms leave: on the left and right sides this high, on the top and bottom this wide.
const GAP_SIDE: float = 150.0
const GAP_FLAT: float = 180.0
## You go through when your centre is this close to the area's edge.
const REACH: float = 34.0

## Its side (L, R, T, B) and the cell along it, as in content/dungeon.tres: "L0", "R3".
@export var door: String = "L0":
	set(v):
		door = v
		queue_redraw()

var open: bool = false
## Works once you've been outside its zone, so you can't bounce straight back.
var _armed: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	open = DungeonRun.leads(door)
	var plug: AreaShape = get_node_or_null(^"Plug") as AreaShape
	if plug != null:  # (before the Area builds its collision: children are ready first)
		plug.solid = not open
		plug.visible = not open
		plug.outline_width = Area.OUTLINE_PX * 0.5
	set_physics_process(open)


func _physics_process(_delta: float) -> void:
	var p: Player = Combat.current.player if Combat.current != null else null
	if p == null or p.dead:
		return
	var inside: bool = zone().has_point(to_local(p.global_position))
	if inside and _armed:
		_armed = false
		DungeonRun.go(door)
	elif not inside:
		_armed = true


## The strip along the edge that takes you through, in its own space.
func zone() -> Rect2:
	return zone_of(DungeonRoomDef.side(door))


static func zone_of(side: String) -> Rect2:
	if side in ["L", "R"]:
		return Rect2(-REACH, -GAP_SIDE / 2.0, REACH * 2.0, GAP_SIDE)
	return Rect2(-GAP_FLAT / 2.0, -REACH, GAP_FLAT, REACH * 2.0)


## Where a door belongs in a room: on the edge, in the middle of its cell.
static func place_in(def: DungeonRoomDef, id: String) -> Vector2:
	var mid: Vector2 = (Vector2(def.door_cell(id)) + Vector2(0.5, 0.5)) * DungeonRoomDef.CELL
	return mid + Vector2(DungeonRoomDef.STEP[DungeonRoomDef.side(id)]) * DungeonRoomDef.CELL / 2.0


func _draw() -> void:
	if Engine.is_editor_hint():
		draw_rect(zone(), Color(0.48, 0.88, 1.0, 0.6), false, 2.0)
		draw_string(ThemeDB.fallback_font, zone().position + Vector2(4, -6), door, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
