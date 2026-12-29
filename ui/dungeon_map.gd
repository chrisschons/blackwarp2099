class_name DungeonMap
extends CanvasLayer
## The dungeon's maps (plans/dungeons.md DG3; DungeonRun adds this). Both are drawn from the layout:
## the rooms you've been in at their true shape, where you are, and a stub at every door of theirs
## you haven't been through.
## - The corner map, top right: round where you are, always on (Use on the full map turns it off).
## - The full map: `map` (Tab, the pad's View button) opens it and pauses. Tap to keep it open and
##   tap again to close, or hold it to look and let go. `back` closes it too.

const INK: Color = Color("#0c0c0e")
const PAPER: Color = Color("#ece4d0")
const DIM: Color = Color(0.925, 0.894, 0.816, 0.55)
const ROOM: Color = Color("#6c6c74")
const HERE: Color = Color("#a4a4ae")
const YOU: Color = Color("#35e0c0")
const VAULT: Color = Color("#e0b34a")
const REST: Color = Color("#6cb4dc")
const GUARDIAN: Color = Color("#e05a5a")
const ENTRY: Color = Color("#8cc79c")
## The corner map: its box, its gap from the screen's corner and one cell's width.
const CORNER: Vector2 = Vector2(260, 168)
const MARGIN: float = 16.0
const CORNER_CELL: float = 46.0
## The full map: the space round it, and the widest a cell gets.
const EDGE: Vector2 = Vector2(140, 130)
const FULL_CELL_MAX: float = 150.0
## Cell height ÷ width.
const RATIO: float = 540.0 / 960.0
## Holding `map` longer than this, letting go closes it.
const HOLD: float = 0.35
## How far a stub sticks out of its door, in cell widths.
const STUB: float = 0.22

## The corner map shows (kept while the game runs).
static var corner_on: bool = true

var _corner: Control
var _full: Control
var _held: float = -1.0  ## seconds `map` has been down since it opened the map (-1: let go)


func _ready() -> void:
	layer = 5  # over the HUD, under the fade between rooms
	process_mode = Node.PROCESS_MODE_ALWAYS
	_corner = Control.new()
	_corner.clip_contents = true
	_corner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_corner.offset_left = -MARGIN - CORNER.x
	_corner.offset_right = -MARGIN
	_corner.offset_top = MARGIN
	_corner.offset_bottom = MARGIN + CORNER.y
	_full = Control.new()
	_full.set_anchors_preset(Control.PRESET_FULL_RECT)
	_full.visible = false
	for c: Control in [_corner, _full]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	_corner.draw.connect(_draw_corner)
	_full.draw.connect(_draw_full)


func is_open() -> bool:
	return _full.visible


func open() -> void:
	if is_open() or not _in_room() or Combat.current.player.dead or get_tree().paused or Areas.going():
		return
	_full.visible = true
	_held = 0.0
	get_tree().paused = true
	Sfx.play(&"ui_open")


func close() -> void:
	if not is_open():
		return
	_full.visible = false
	Sfx.play(&"ui_close")
	# Deferred, as when the talk box closes: pad B is also the Beast attack.
	get_tree().set_deferred(&"paused", false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("map"):
		if is_open():
			close()
		else:
			open()
	elif event.is_action_released("map"):
		if is_open() and _held > HOLD:
			close()
		_held = -1.0
	elif is_open() and event.is_action_pressed("back"):
		close()
	elif is_open() and event.is_action_pressed("use"):
		corner_on = not corner_on
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _held >= 0.0:
		_held += delta
	_corner.visible = corner_on and not is_open() and _in_room()
	if _corner.visible:
		_corner.queue_redraw()
	if is_open():
		_full.queue_redraw()


## Playing in a dungeon room now.
func _in_room() -> bool:
	return DungeonRun.active() and Combat.current != null and Combat.current.player != null \
		and Area.current(Combat.current.player) != null and DungeonRun.holds(Area.current(Combat.current.player))


# ---------------- what it shows ----------------

## What you know of a layout after being in `visited` (room number → true): { rooms (numbers), links
## (doors between two of them), stubs ([room, door]: open doors to somewhere you haven't been) }.
static func known(layout: DungeonLayout, visited: Dictionary) -> Dictionary:
	var rooms: Array[int] = []
	var links: Array[DungeonLayout.Link] = []
	var stubs: Array[Array] = []
	for i: int in layout.rooms.size():
		if not visited.has(i):
			continue
		rooms.append(i)
		for door: String in layout.rooms[i].def.doors:
			var to: Array = layout.through(i, door)
			if not to.is_empty() and not visited.has(to[0]):
				stubs.append([i, door])
	for l: DungeonLayout.Link in layout.links:
		if visited.has(l.a) and visited.has(l.b):
			links.append(l)
	return { "rooms": rooms, "links": links, "stubs": stubs }


## The cells the known rooms cover, with room for their stubs.
static func known_bounds(layout: DungeonLayout, rooms: Array[int]) -> Rect2:
	var r: Rect2 = Rect2(layout.rooms[rooms[0]].rect())
	for i: int in rooms:
		r = r.merge(Rect2(layout.rooms[i].rect()))
	return r.grow(0.5)


## A place in a room (world px) on the cell grid.
static func on_grid(layout: DungeonLayout, room: int, p: Vector2) -> Vector2:
	return Vector2(layout.rooms[room].at) + p / layout.rooms[room].def.cell_size()


## The middle of a door on the cell grid.
static func door_on_grid(layout: DungeonLayout, room: int, door: String) -> Vector2:
	var r: DungeonLayout.Placed = layout.rooms[room]
	return Vector2(r.at + r.def.door_cell(door)) + Vector2(0.5, 0.5) \
		+ Vector2(DungeonRoomDef.STEP[DungeonRoomDef.side(door)]) * 0.5


# ---------------- drawing ----------------

func _you() -> Vector2:
	return on_grid(DungeonRun.layout, DungeonRun.room, Combat.current.player.position)


func _draw_corner() -> void:
	if not _in_room():
		return
	var cell: Vector2 = Vector2(CORNER_CELL, CORNER_CELL * RATIO)
	_corner.draw_rect(Rect2(Vector2.ZERO, CORNER), Color(INK, 0.62))
	_draw_map(_corner, CORNER / 2.0 - _you() * cell, cell, false)
	# The danger along the bottom: how far it's risen toward the most it gets.
	var k: float = DungeonRun.danger() / DungeonRun.def.danger_max
	var bar: Rect2 = Rect2(76, CORNER.y - 15.0, CORNER.x - 88.0, 6.0)
	_corner.draw_rect(Rect2(0, CORNER.y - 24.0, CORNER.x, 24.0), Color(INK, 0.75))
	_corner.draw_string(ThemeDB.fallback_font, Vector2(12, CORNER.y - 7.0), "DANGER", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, DIM)
	_corner.draw_rect(bar, Color(PAPER, 0.18))
	_corner.draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), GUARDIAN)
	_corner.draw_rect(Rect2(Vector2.ONE, CORNER - Vector2.ONE * 2.0), Color(PAPER, 0.35), false, 2.0)


func _draw_full() -> void:
	if not _in_room():
		return
	var screen: Vector2 = _full.size
	_full.draw_rect(Rect2(Vector2.ZERO, screen), Color(INK, 0.94))
	var box: Rect2 = Rect2(EDGE, screen - EDGE * 2.0)
	var layout: DungeonLayout = DungeonRun.layout
	var rooms: Array[int] = known(layout, DungeonRun.visited).rooms
	var b: Rect2 = known_bounds(layout, rooms)
	var w: float = minf(FULL_CELL_MAX, minf(box.size.x / b.size.x, box.size.y / (b.size.y * RATIO)))
	var cell: Vector2 = Vector2(w, w * RATIO)
	_draw_map(_full, box.get_center() - b.get_center() * cell, cell, true)
	var font: Font = ThemeDB.fallback_font
	_full.draw_string(font, Vector2(48, 70), "Map", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, PAPER)
	_full.draw_string(font, Vector2(48, 100), "Dungeon %d   Seed %d" % [DungeonRun.number, layout.run_seed], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, DIM)
	_full.draw_string(font, Vector2(48, screen.y - 44), "Tab: close      O: corner map %s" % ("off" if corner_on else "on"),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 18, DIM)


## The known rooms on `on`, one cell being `cell` px and the entry's top left corner at `origin`.
func _draw_map(on: Control, origin: Vector2, cell: Vector2, big: bool) -> void:
	var layout: DungeonLayout = DungeonRun.layout
	var now: Dictionary = known(layout, DungeonRun.visited)
	var line: float = 4.0 if big else 2.0
	for s: Array in now.stubs:  # (first, so the room's outline closes over its end)
		_draw_stub(on, origin + door_on_grid(layout, s[0], s[1]) * cell, DungeonRoomDef.side(s[1]), cell, line)
	for i: int in now.rooms:
		var r: Rect2 = Rect2(layout.rooms[i].rect())
		var box: Rect2 = Rect2(origin + r.position * cell, r.size * cell)
		on.draw_rect(box, HERE if i == DungeonRun.room else ROOM)
		on.draw_rect(box, INK, false, line)
	for l: DungeonLayout.Link in now.links:
		_draw_gap(on, origin + door_on_grid(layout, l.a, l.a_door) * cell, DungeonRoomDef.side(l.a_door), cell, line)
	for s: Array in now.stubs:
		_draw_gap(on, origin + door_on_grid(layout, s[0], s[1]) * cell, DungeonRoomDef.side(s[1]), cell, line)
	for i: int in now.rooms:
		var r: DungeonLayout.Placed = layout.rooms[i]
		_draw_icon(on, origin + (Vector2(r.at) + Vector2(r.def.cells) / 2.0) * cell, r.def.kind, cell.x * 0.15, big)
	var at: Vector2 = origin + _you() * cell
	var beat: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 200.0)
	var dot: float = 8.0 if big else 4.5
	on.draw_circle(at, dot * (1.6 + 0.7 * beat), Color(YOU, 0.35))
	on.draw_circle(at, dot + 2.0, INK)
	on.draw_circle(at, dot, YOU)


## A door between two rooms: an opening in the line between them.
func _draw_gap(on: Control, at: Vector2, side: String, cell: Vector2, line: float) -> void:
	var gap: Vector2 = Vector2(cell.x * 0.19, line * 1.5) if side in ["T", "B"] else Vector2(line * 1.5, cell.y * 0.3)
	on.draw_rect(Rect2(at - gap / 2.0, gap), PAPER)


## A door you haven't been through: a short passage that fades out.
func _draw_stub(on: Control, at: Vector2, side: String, cell: Vector2, line: float) -> void:
	var out: Vector2 = Vector2(DungeonRoomDef.STEP[side]) * cell.x * STUB
	var half: Vector2 = Vector2(cell.x * 0.095, 0.0) if side in ["T", "B"] else Vector2(0.0, cell.y * 0.15)
	var far: Color = Color(PAPER, 0.0)
	on.draw_polygon(PackedVector2Array([at - half, at + half, at + half + out, at - half + out]),
		PackedColorArray([PAPER, PAPER, far, far]))


## The rooms worth finding again.
func _draw_icon(on: Control, at: Vector2, kind: DungeonRoomDef.Kind, r: float, big: bool) -> void:
	if big:
		at.y -= 9.0  # room for the word under it
	var color: Color = PAPER
	match kind:
		DungeonRoomDef.Kind.VAULT:  # a gem
			color = VAULT
			_shape(on, PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), color)
		DungeonRoomDef.Kind.REST:  # a cross
			color = REST
			var k: float = r * 0.36
			_shape(on, PackedVector2Array([at + Vector2(-k, -r), at + Vector2(k, -r), at + Vector2(k, -k), at + Vector2(r, -k),
				at + Vector2(r, k), at + Vector2(k, k), at + Vector2(k, r), at + Vector2(-k, r), at + Vector2(-k, k),
				at + Vector2(-r, k), at + Vector2(-r, -k), at + Vector2(-k, -k)]), color)
		DungeonRoomDef.Kind.GUARDIAN:  # an eye
			color = GUARDIAN
			on.draw_circle(at, r + 1.5, INK)
			on.draw_circle(at, r, color)
			_shape(on, PackedVector2Array([at + Vector2(0, -r * 0.8), at + Vector2(r * 0.28, 0), at + Vector2(0, r * 0.8), at + Vector2(-r * 0.28, 0)]), INK)
		DungeonRoomDef.Kind.ENTRY:  # an archway
			color = ENTRY
			_shape(on, PackedVector2Array([at + Vector2(-r * 0.7, r), at + Vector2(-r * 0.7, -r * 0.3), at + Vector2(0, -r),
				at + Vector2(r * 0.7, -r * 0.3), at + Vector2(r * 0.7, r)]), color)
		_:
			return
	if big:
		var word: String = (DungeonRoomDef.Kind.keys()[kind] as String).capitalize()
		on.draw_string_outline(ThemeDB.fallback_font, at + Vector2(-60, r + 19), word, HORIZONTAL_ALIGNMENT_CENTER, 120, 15, 5, INK)
		on.draw_string(ThemeDB.fallback_font, at + Vector2(-60, r + 19), word, HORIZONTAL_ALIGNMENT_CENTER, 120, 15, PAPER)


func _shape(on: Control, points: PackedVector2Array, color: Color) -> void:
	on.draw_colored_polygon(points, color)
	points.append(points[0])
	on.draw_polyline(points, INK, 1.5, true)
