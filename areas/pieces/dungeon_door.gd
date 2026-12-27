@tool
class_name DungeonDoor
extends Node2D
## A door in a dungeon room (origin: the middle of its foot). Barred until its DungeonRoom opens it.

enum Leads { ON, HOME }

const SIZE: Vector2 = Vector2(92, 150)
const RANGE: float = 95.0
const OPEN_TIME: float = 0.5
const CREAM: Color = Color("#ece4d0")
const ON_COLOR: Color = Color("#35e0c0")
const HOME_COLOR: Color = Color("#ffc94a")

@export var leads: Leads = Leads.ON:
	set(v):
		leads = v
		queue_redraw()
## Barred, or open to use.
@export var open: bool = false:
	set(v):
		open = v
		queue_redraw()

var _k: float = 0.0  ## how far the bars have gone up, 0 to 1
var _t: float = 0.0


func _enter_tree() -> void:
	add_to_group(&"usable")
	add_to_group(Area.GLOW)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta
	_k = move_toward(_k, 1.0 if open else 0.0, delta / OPEN_TIME)
	if open or _k > 0.0:
		queue_redraw()


func use_range() -> float:
	return RANGE if open else -1.0


func prompt() -> String:
	if leads == Leads.HOME:
		return "Leave the dungeon"
	if Dungeon.at_boss():
		return "On to dungeon %d" % (Dungeon.number + 1)
	return "To the boss" if Dungeon.index == Dungeon.rooms.size() - 2 else "Next room"


func use() -> void:
	if not open:
		return
	if leads == Leads.HOME:
		Dungeon.leave()
	else:
		Dungeon.next()


func _draw() -> void:
	var color: Color = HOME_COLOR if leads == Leads.HOME else ON_COLOR
	var r: Rect2 = Rect2(-SIZE.x / 2.0, -SIZE.y, SIZE.x, SIZE.y)
	draw_rect(r.grow(9.0), Fx.INK)
	draw_rect(r.grow(5.0), CREAM if _k > 0.0 else Color("#6b6480"))
	draw_rect(r, Color("#0b0a12"))
	if _k > 0.0:  # light in the doorway, in slow bands
		for i: int in 5:
			var inset: float = i * 8.0 + 3.0 * sin(_t * 2.0 + i)
			draw_rect(r.grow_individual(-inset, -inset, -inset, 0.0), Color(color, 0.16 * _k))
		for i: int in 7:
			var u: float = fposmod(_t * (0.25 + 0.05 * (i % 3)) + i * 0.37, 1.0)
			draw_circle(Vector2((fposmod(i * 0.618, 1.0) - 0.5) * SIZE.x * 0.8, -SIZE.y * u),
				2.5, Color(color, sin(PI * u) * _k))
	var bottom: float = -SIZE.y * _k
	if bottom > -SIZE.y + 1.0:  # the bars, sliding up out of the way
		for i: int in 5:
			var x: float = r.position.x + (i + 0.5) * SIZE.x / 5.0
			draw_line(Vector2(x, -SIZE.y), Vector2(x, bottom), Color("#6b6480"), 7.0)
			draw_line(Vector2(x - 1.5, -SIZE.y), Vector2(x - 1.5, bottom), Color("#9a92ae"), 2.0)
		for y: float in [-SIZE.y * 0.33, -SIZE.y * 0.7]:
			if y < bottom:
				draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color("#6b6480"), 7.0)
