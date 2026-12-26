@tool
class_name DungeonDoor
extends Node2D
## A dungeon room's door (plans/dungeons.md): a gap in the wall at the area's edge. Fly into it and
## you're in the next room; no button. Place it on the edge, in the middle of the gap. Its children:
## an Entrance with the same id as `door`, just inside the room, and `Plug`, a solid AreaShape that
## fills the gap. When the door leads nowhere this run, the plug stays; when it does, it's gone.

## Gaps the rooms leave, × `wide`: on the left and right sides this high, on the top and bottom this wide.
const GAP_SIDE: float = 150.0
const GAP_FLAT: float = 180.0
## You go through when your centre is this close to the area's edge.
const REACH: float = 34.0
const CAP_IN: float = 16.0

## Its side (L, R, T, B) and the cell along it, as in content/dungeon.tres: "L0", "R3".
@export var door: String = "L0":
	set(v):
		door = v
		queue_redraw()

## The gap's size against the ones above. The full size rooms use 2, the vault 1.
@export_range(0.5, 4, 0.1) var wide: float = 1.0:
	set(v):
		wide = v
		queue_redraw()

var open: bool = false
var _plug: PackedVector2Array
var _body: StaticBody2D  ## while shut
## Works once you've been outside its zone, so you can't bounce straight back.
var _armed: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	open = DungeonRun.leads(door)
	var plug: AreaShape = get_node_or_null(^"Plug") as AreaShape
	if plug != null:  # (before the Area builds its collision: children are ready first)
		_plug = plug.polygon
		if open:  # out of the way, but the gap ends at the area's edge: nothing walks or falls out
			plug.polygon = cap_of(DungeonRoomDef.side(door), wide)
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


## Shuts an open door for now (the guardian's fight): the plug is back.
func shut() -> void:
	if not open or _body != null:
		return
	_body = StaticBody2D.new()
	var shape: CollisionPolygon2D = CollisionPolygon2D.new()
	shape.polygon = _plug
	_body.add_child(shape)
	add_child(_body)
	_show_plug(true)


func unshut() -> void:
	if _body == null:
		return
	_body.queue_free()
	_body = null
	_show_plug(false)


func _show_plug(on: bool) -> void:
	var plug: AreaShape = get_node(^"Plug")
	plug.polygon = _plug if on else cap_of(DungeonRoomDef.side(door), wide)
	plug.visible = on
	set_physics_process(not on)
	Sfx.play(&"ui_close", global_position)
	Combat.current.add_shake(6.0)


## A slab over the gap at the area's edge, CAP_IN into it (Solids only has cells inside the area, and
## you're through before you touch it).
static func cap_of(side: String, k: float) -> PackedVector2Array:
	var tall: float = GAP_SIDE * k + 20.0
	var flat: float = GAP_FLAT * k + 20.0
	var r: Rect2 = { "L": Rect2(-60, -tall / 2.0, 60 + CAP_IN, tall),
		"R": Rect2(-CAP_IN, -tall / 2.0, 60 + CAP_IN, tall),
		"T": Rect2(-flat / 2.0, -60, flat, 60 + CAP_IN),
		"B": Rect2(-flat / 2.0, -CAP_IN, flat, 60 + CAP_IN) }[side]
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


## The strip along the edge that takes you through, in its own space.
func zone() -> Rect2:
	return zone_of(DungeonRoomDef.side(door), wide)


static func zone_of(side: String, k: float) -> Rect2:
	if side in ["L", "R"]:
		return Rect2(-REACH, -GAP_SIDE * k / 2.0, REACH * 2.0, GAP_SIDE * k)
	return Rect2(-GAP_FLAT * k / 2.0, -REACH, GAP_FLAT * k, REACH * 2.0)


## Where a door belongs in a room: on the edge, in the middle of its cell.
static func place_in(def: DungeonRoomDef, id: String) -> Vector2:
	var mid: Vector2 = (Vector2(def.door_cell(id)) + Vector2(0.5, 0.5)) * def.cell_size()
	return mid + Vector2(DungeonRoomDef.STEP[DungeonRoomDef.side(id)]) * def.cell_size() / 2.0


func _draw() -> void:
	if Engine.is_editor_hint():
		draw_rect(zone(), Color(0.48, 0.88, 1.0, 0.6), false, 2.0)
		draw_string(ThemeDB.fallback_font, zone().position + Vector2(4, -6), door, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
