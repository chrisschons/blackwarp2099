@tool
extends Control
## The world map (like the JS editor's): every room a rectangle at its place, its real size × 0.1,
## in its colour, with its name. Passages are curves from box edge to box edge, an arrow where you
## arrive (a two-way passage is one curve, door to door, with an arrow at each end); LinkRouter
## picks the sides. Inside each box: its doors (cream frames), edge exits (pink bands) and
## entrances (teal dots); a door or an entrance away from the edge is joined to where its curve
## meets the box by a dotted line, square to that side.
##   drag a room          move it          click: select it      double-click: open its scene
##   shift-click rooms    select several (shift-click again drops one); drag any of them: all move
##   drag the selected room's right / bottom edge or corner   resize it, snapped to 100 (only its
##                         bounds change on Save; nothing in the scene moves)
##   drag a door / entrance  move it (an edge exit slides along its edge; a two-way door's
##                         arrival point comes with it)          Delete: remove the selected one
##   scroll / pinch        zoom             two-finger scroll, middle-drag, Space-drag: pan

signal selected(id: StringName)  ## &"" when nothing is
signal moved(id: StringName, pos: Vector2)
## A room's bounds were dragged to a new size (already snapped).
signal room_resized(id: StringName, size: Vector2)
signal open_requested(id: StringName)
## A door, edge exit or entrance was moved, removed or picked (the panel shows the change).
signal pieces_changed(id: StringName)

const BG: Color = Color("#121019")
const GRID: Color = Color(1, 1, 1, 0.035)
const CREAM: Color = Color("#ece4d0")
## Whatever is selected: rooms' borders, resize handles, the picked door or entrance.
const SELECT: Color = Color("#2f9bff")
const LINK: Color = Color("#35e0c0")
const LINK_ONE_WAY: Color = Color("#ffd447")
const LINK_BROKEN: Color = Color("#ff5a3d")
const DOOR: Color = Color("#ece4d0")
const EDGE_EXIT: Color = Color("#ff3f7f")
const ENTRANCE: Color = Color("#35e0c0")
## A peaceful room's inner border (Area.Category.PEACEFUL: no shooting, no spawns).
const PEACEFUL: Color = Color("#9fe0a8")
## An end farther than this (screen px) from its box's edge gets a dotted line out to it.
const DOT_MIN: float = 3.0
const LABEL_SIZE: int = 13
## How far outside a box's right / bottom edge (screen px) its resize handle reaches.
const HANDLE_REACH: float = 14.0
const HANDLE: float = 12.0  ## a handle's square (screen px)
const Router = preload("res://addons/world_editor/link_router.gd")  ## LinkRouter (preloaded: works before the class cache knows it)

var model: WorldModel
## The room the panel edits (the last one clicked). Set from outside, it becomes the only one
## selected unless it's already in `group`.
var selection: StringName = &"":
	set(v):
		selection = v
		if not group.has(v):
			group.clear()
			if v != &"":
				group.append(v)
## Every selected room, `selection` included (more than one after shift-clicks).
var group: Array[StringName] = []
var zoom: float = 0.35
var pan: Vector2 = Vector2.ZERO  ## screen position of map (0, 0)
## The selected door / edge exit / entrance: { id, kind: "exit" or "entrance", i }, or empty.
var piece: Dictionary = {}
## { id, kind ("room", "exit", "entrance", "resize"), i, grab, start, moved }; a room drag
## also has grabs { id: offset } for each room moving, a resize edges and from (its old size).
var _drag: Dictionary = {}
var _panning: bool = false
var _space: bool = false
var _route_key: Array = []  ## what _routes were computed from (boxes, name tabs, links)
var _routes: Array[Dictionary] = []


func _ready() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_CLICK
	mouse_filter = Control.MOUSE_FILTER_STOP


func to_screen(p: Vector2) -> Vector2:
	return pan + p * zoom


func to_map(p: Vector2) -> Vector2:
	return (p - pan) / zoom


## Zoom and pan so every room shows.
func frame_all() -> void:
	if model == null or model.ids().is_empty() or size.x < 10.0:
		return
	var box: Rect2 = model.map_rect(model.ids()[0])
	for id: StringName in model.ids():
		box = box.merge(model.map_rect(id))
	box = box.grow(40.0)
	zoom = clampf(minf(size.x / box.size.x, size.y / box.size.y), 0.05, 4.0)
	pan = size / 2.0 - box.get_center() * zoom
	queue_redraw()


## The door, edge exit or entrance under a screen point: { id, kind, i }, or empty. The selected
## room's come first, then the others from the top.
func piece_at(screen: Vector2) -> Dictionary:
	var ids: Array[StringName] = model.ids()
	ids.reverse()
	if ids.has(selection):
		ids.erase(selection)
		ids.push_front(selection)
	for id: StringName in ids:  # right on a door (its arrival dot often sits inside it) wins
		for i: int in model.exits(id).size():
			if exit_screen_rect(id, i).has_point(screen):
				return { "id": id, "kind": "exit", "i": i }
	for id: StringName in ids:  # then an entrance, then near a door
		var es: Array[Entrance] = model.entrances(id)
		for i: int in es.size():
			if entrance_screen(id, i).distance_to(screen) <= _dot_radius() + 4.0:
				return { "id": id, "kind": "entrance", "i": i }
		for i: int in model.exits(id).size():
			if exit_screen_rect(id, i).grow(3.0).has_point(screen):
				return { "id": id, "kind": "exit", "i": i }
	return {}


## Where an exit is drawn (screen): its box; a door at least 7 × 12, centred on the real one.
func exit_screen_rect(id: StringName, i: int) -> Rect2:
	var x: Exit = model.exits(id)[i]
	var k: float = WorldModel.K * zoom
	var r: Rect2 = Rect2(to_screen(model.map_rect(id).position) + x.position * k, (x.size * k).max(Vector2(3, 3)))
	if x.door:
		var c: Vector2 = r.get_center()
		r = Rect2(c - r.size.max(Vector2(7, 12)) / 2.0, r.size.max(Vector2(7, 12)))
	return r


func entrance_screen(id: StringName, i: int) -> Vector2:
	return to_screen(model.map_rect(id).position) + model.entrances(id)[i].position * WorldModel.K * zoom


func _dot_radius() -> float:
	return clampf(3.0 * zoom / 0.35, 2.0, 5.0)


## Which of the selected room's resize handles is under a screen point: (1, 0) its right edge,
## (0, 1) its bottom, (1, 1) the corner; (0, 0) none. They sit just outside the box, so an edge
## exit along the inside of the edge still gets the click.
func handle_at(screen: Vector2) -> Vector2:
	if selection == &"" or not model.rooms.has(selection) or group.size() > 1:
		return Vector2.ZERO
	var r: Rect2 = model.map_rect(selection)
	var box: Rect2 = Rect2(to_screen(r.position), r.size * zoom)
	var right: bool = screen.x >= box.end.x - 1.0 and screen.x <= box.end.x + HANDLE_REACH \
		and screen.y >= box.position.y and screen.y <= box.end.y + HANDLE_REACH
	var bottom: bool = screen.y >= box.end.y - 1.0 and screen.y <= box.end.y + HANDLE_REACH \
		and screen.x >= box.position.x and screen.x <= box.end.x + HANDLE_REACH
	return Vector2(1.0 if right else 0.0, 1.0 if bottom else 0.0)


func room_at(screen: Vector2) -> StringName:
	var p: Vector2 = to_map(screen)
	var ids: Array[StringName] = model.ids()
	ids.reverse()  # the ones drawn last are on top
	if ids.has(selection):  # the selected one is drawn on top of all
		ids.erase(selection)
		ids.push_front(selection)
	for id: StringName in ids:
		if model.map_rect(id).has_point(p):
			return id
	return &""


# ---------------- input ----------------

func _gui_input(event: InputEvent) -> void:
	if model == null:
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null:
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if mb.pressed:
				_zoom_at(mb.position, 1.12 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12)
			accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_MIDDLE or (mb.button_index == MOUSE_BUTTON_LEFT and _space):
			_panning = mb.pressed
			accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				grab_focus()
				var edges: Vector2 = handle_at(mb.position)
				if edges != Vector2.ZERO:  # the selected room's edge or corner: resize it
					_drag = { "id": selection, "kind": "resize", "edges": edges, "from": model.room(selection).size,
						"grab": to_map(mb.position), "start": mb.position, "moved": false }
					accept_event()
					return
				if mb.shift_pressed:  # add a room to the selection, or drop it from it
					var sid: StringName = room_at(mb.position)
					if sid != &"":
						_toggle(sid)
						if group.has(sid):
							_start_room_drag(sid, mb.position, false)
					accept_event()
					return
				var hit: Dictionary = piece_at(mb.position)
				var id: StringName = hit.id if not hit.is_empty() else room_at(mb.position)
				if mb.double_click and id != &"":
					open_requested.emit(id)
					return
				if hit.is_empty() and id != &"" and group.size() > 1 and group.has(id):
					# one of several selected: drag them all (a click without a drag selects just it)
					if id != selection:
						selection = id
						selected.emit(id)
					_start_room_drag(id, mb.position, true)
					queue_redraw()
					accept_event()
					return
				_select(id)
				piece = hit
				if not hit.is_empty():  # a door or an entrance: grab it where it was clicked
					var at: Vector2 = model.exits(id)[hit.i].position if hit.kind == "exit" else model.entrances(id)[hit.i].position
					_drag = { "id": id, "kind": hit.kind, "i": hit.i, "start": mb.position, "moved": false,
						"grab": _room_point(id, mb.position) - at }
					pieces_changed.emit(id)
				elif id != &"":
					_start_room_drag(id, mb.position, false)
				queue_redraw()
			elif not _drag.is_empty():
				var d: Dictionary = _drag
				_drag = {}
				if d.moved:
					if d.kind == "room":
						for g: StringName in d.grabs:
							moved.emit(g, model.map_rect(g).position)
					elif d.kind == "resize":
						var to: Vector2 = model.room(d.id).size
						model.room(d.id).size = d.from  # the model makes the change (and marks it)
						room_resized.emit(d.id, to)
					else:
						pieces_changed.emit(d.id)
				elif d.kind == "room" and d.get("collapse", false):
					_select(d.id)
			accept_event()
		return
	var mm: InputEventMouseMotion = event as InputEventMouseMotion
	if mm != null:
		if _panning:
			pan += mm.relative
			queue_redraw()
		elif _drag.is_empty():
			var e: Vector2 = handle_at(mm.position)
			mouse_default_cursor_shape = CURSOR_FDIAGSIZE if e == Vector2.ONE else CURSOR_HSIZE if e.x > 0.0 \
				else CURSOR_VSIZE if e.y > 0.0 else CURSOR_ARROW
		elif _drag.moved or mm.position.distance_to(_drag.start) > 4.0:
			_drag.moved = true
			if _drag.kind == "room":
				var at: Vector2 = to_map(mm.position)
				for g: StringName in _drag.grabs:
					model.world.positions[g] = (at - _drag.grabs[g]).round()
			elif _drag.kind == "resize":
				var grown: Vector2 = (to_map(mm.position) - _drag.grab) / WorldModel.K * _drag.edges
				model.room(_drag.id).size = WorldModel.snap_size(_drag.from + grown).max(Vector2(200, 200))
			elif _drag.kind == "exit":
				model.move_exit(_drag.id, _drag.i, _room_point(_drag.id, mm.position) - _drag.grab)
			else:
				model.move_entrance(_drag.id, _drag.i, _room_point(_drag.id, mm.position) - _drag.grab)
			queue_redraw()
		return
	var pg: InputEventPanGesture = event as InputEventPanGesture  # trackpad: two fingers
	if pg != null:
		pan -= pg.delta * 12.0
		queue_redraw()
		accept_event()
		return
	var mg: InputEventMagnifyGesture = event as InputEventMagnifyGesture  # trackpad: pinch
	if mg != null:
		_zoom_at(mg.position, mg.factor)
		accept_event()
		return
	var k: InputEventKey = event as InputEventKey
	if k != null and k.keycode == KEY_SPACE:
		_space = k.pressed
		accept_event()
	elif k != null and k.pressed and k.keycode == KEY_F:
		frame_all()
		accept_event()
	elif k != null and k.pressed and (k.keycode == KEY_DELETE or k.keycode == KEY_BACKSPACE) and not piece.is_empty():
		var count: int = model.exits(piece.id).size() if piece.kind == "exit" else model.entrances(piece.id).size()
		if piece.i >= count:  # (stale: it was removed from the panel)
			piece = {}
			return
		if piece.kind == "exit":
			model.remove_exit(piece.id, piece.i)
		else:
			model.remove_entrance(piece.id, piece.i)
		var id: StringName = piece.id
		piece = {}
		pieces_changed.emit(id)
		queue_redraw()
		accept_event()


## A screen point in a room's own units.
func _room_point(id: StringName, screen: Vector2) -> Vector2:
	return (to_map(screen) - model.map_rect(id).position) / WorldModel.K


func _zoom_at(at: Vector2, by: float) -> void:
	var before: Vector2 = to_map(at)
	zoom = clampf(zoom * by, 0.05, 4.0)
	pan = at - before * zoom
	queue_redraw()


func _select(id: StringName) -> void:
	var was: int = group.size()
	group.clear()
	if id != &"":
		group.append(id)
	if id != selection or was > 1:
		piece = {}
		selection = id
		selected.emit(id)
	queue_redraw()


## Shift-click: a room joins the selection (and is the one the panel edits) or leaves it.
func _toggle(id: StringName) -> void:
	piece = {}
	if group.is_empty() and selection != &"":
		group.append(selection)
	if group.has(id):
		group.erase(id)
		selection = group[-1] if not group.is_empty() else &""
	else:
		group.append(id)
		selection = id
	selected.emit(selection)
	queue_redraw()


## Start dragging the room under the mouse and every other selected room with it. `collapse`:
## a click that doesn't drag then selects only this room.
func _start_room_drag(id: StringName, at: Vector2, collapse: bool) -> void:
	var grabs: Dictionary = {}
	var moving: Array = group.duplicate() if group.has(id) else [id]
	for g: StringName in moving:
		grabs[g] = to_map(at) - model.map_rect(g).position
	_drag = { "id": id, "kind": "room", "grabs": grabs, "start": at, "moved": false, "collapse": collapse }


# ---------------- drawing ----------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	if model == null:
		return
	_draw_grid()
	var ids: Array[StringName] = model.ids()
	for g: StringName in group:  # the selected ones on top, the one being edited topmost
		if ids.has(g) and g != selection:
			ids.erase(g)
			ids.append(g)
	if ids.has(selection):
		ids.erase(selection)
		ids.append(selection)
	for id: StringName in ids:
		_draw_room(id)
	_draw_links()
	_draw_handles()


## The selected room's resize handles: its right and bottom edge midpoints and the corner, and
## while resizing, the new size.
func _draw_handles() -> void:
	if selection == &"" or not model.rooms.has(selection) or group.size() > 1:
		return
	var r: Rect2 = model.map_rect(selection)
	var box: Rect2 = Rect2(to_screen(r.position), r.size * zoom)
	var hs: Vector2 = Vector2(HANDLE, HANDLE)
	var out: float = 4.0  # nudged outward, over the hit zone outside the edge
	for c: Vector2 in [Vector2(box.end.x + out, box.get_center().y), Vector2(box.get_center().x, box.end.y + out), box.end + Vector2(out, out)]:
		var h: Rect2 = Rect2(c - hs / 2.0, hs)
		draw_rect(h, SELECT)
		draw_rect(h, BG, false, 1.5)
	if not _drag.is_empty() and _drag.kind == "resize" and _drag.moved:
		var s: Vector2 = model.room(selection).size
		draw_string(get_theme_default_font(), box.end + Vector2(10, 18), "%d × %d" % [s.x, s.y],
			HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, SELECT)


func _draw_grid() -> void:
	var step: float = 100.0 * zoom  # every 100 map units (1000 in a room)
	if step < 8.0:
		return
	var x: float = fposmod(pan.x, step)
	while x < size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), GRID)
		x += step
	var y: float = fposmod(pan.y, step)
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), GRID)
		y += step


func _draw_room(id: StringName) -> void:
	var r: Rect2 = model.map_rect(id)
	var box: Rect2 = Rect2(to_screen(r.position), r.size * zoom)
	var c: Color = model.color_of(id)
	var fill: Color = c.lightened(0.12)
	draw_rect(box, fill)
	var sel: bool = id == selection or group.has(id)
	_draw_pieces(id, box)
	draw_rect(box, SELECT if sel else c.lightened(0.4), false, 3.0 if sel else 1.0)
	if model.category_of(id) == Area.Category.PEACEFUL and box.size.x > 10.0 and box.size.y > 10.0:
		draw_rect(box.grow(-3.0), PEACEFUL, false, 2.0)
	var font: Font = get_theme_default_font()
	var fs: int = LABEL_SIZE
	var name_text: String = _label_text(id)
	var tab: Rect2 = _label_tab(id)
	if not tab.has_area():  # fits inside
		var text_col: Color = Color.BLACK if fill.get_luminance() > 0.55 else CREAM
		draw_string(font, box.position + Vector2(6, fs + 3), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, text_col)
	else:  # too narrow: above the box, on a dark tab
		draw_rect(tab, Color(BG, 0.85))
		draw_string(font, box.position + Vector2(4, -4), name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, SELECT if sel else c.lightened(0.6))


func _label_text(id: StringName) -> String:
	return String(id) + ("  •" if model.dirty.has(id) else "")


## A room's name tab above its box (screen), or an empty Rect2 when the name fits inside.
func _label_tab(id: StringName) -> Rect2:
	var r: Rect2 = model.map_rect(id)
	var box: Rect2 = Rect2(to_screen(r.position), r.size * zoom)
	var fs: int = LABEL_SIZE
	var tw: float = get_theme_default_font().get_string_size(_label_text(id), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if tw + 12.0 <= box.size.x and box.size.y > fs + 6.0:
		return Rect2()
	return Rect2(box.position - Vector2(0, fs + 6), Vector2(tw + 8, fs + 6))


## Doors as small frames, edge exits as bands, entrances as dots, all at their place in the room.
func _draw_pieces(id: StringName, _box: Rect2) -> void:
	var xs: Array[Exit] = model.exits(id)
	for i: int in xs.size():
		var r: Rect2 = exit_screen_rect(id, i)
		if xs[i].door:
			draw_rect(r, Color(Fx.INK, 0.9))
			draw_rect(r, DOOR, false, 1.0)
		else:
			draw_rect(r, Color(EDGE_EXIT, 0.75))
		if _is_piece(id, "exit", i):
			draw_rect(r.grow(3.0), SELECT, false, 2.0)
	for i: int in model.entrances(id).size():
		var p: Vector2 = entrance_screen(id, i)
		draw_circle(p, _dot_radius(), ENTRANCE)
		if _is_piece(id, "entrance", i):
			draw_arc(p, _dot_radius() + 4.0, 0.0, TAU, 20, SELECT, 2.0)


func _is_piece(id: StringName, kind: String, i: int) -> bool:
	return not piece.is_empty() and piece.id == id and piece.kind == kind and piece.i == i


## Each exit that leads somewhere: a curve from where it leaves its box to where it arrives in the
## other's. An exit and the one coming back are one curve with an arrow at each end.
## Routing (LinkRouter) runs only when its inputs change: a room moved or resized, a door or
## entrance moved, a link changed, or (for rooms whose name sits on a tab) the zoom.
func _draw_links() -> void:
	var ids: Array[StringName] = model.ids()
	var index: Dictionary = {}
	var boxes: Array[Rect2] = []
	var labels: Array[Rect2] = []
	for id: StringName in ids:
		index[id] = boxes.size()
		boxes.append(model.map_rect(id))
		var tab: Rect2 = _label_tab(id)
		var map_tab: Rect2 = Rect2(boxes[-1].position - Vector2(0, tab.size.y / zoom), tab.size / zoom)
		labels.append(map_tab if tab.has_area() else Rect2())  # (from the box, so panning keeps it)
	var links: Array[Dictionary] = []
	var done: Dictionary = {}  ## "room:i" of exits already drawn as the way back
	for id: StringName in ids:
		var xs: Array[Exit] = model.exits(id)
		for i: int in xs.size():
			if done.has("%s:%d" % [id, i]):
				continue
			var x: Exit = xs[i]
			if x.to == &"":
				continue
			var from: Vector2 = model.exit_map_point(id, i)
			if not model.rooms.has(x.to):  # leads to a room that doesn't exist
				var a: Dictionary = _edge(model.map_rect(id), from)
				_dotted(from, a.at, LINK_BROKEN)
				var o: Vector2 = a.out * 40.0 / zoom
				_curve(PackedVector2Array([a.at, a.at + o * 0.33, a.at + o * 0.66, a.at + o]), LINK_BROKEN, false, true)
				continue
			var back: int = _way_back(id, i)
			if back >= 0:
				done["%s:%d" % [x.to, back]] = true
			# a two-way passage runs door to door; a one-way one from the door to where you arrive
			var to: Vector2 = model.exit_map_point(x.to, back) if back >= 0 else model.entrance_map_point(x.to, x.at)
			links.append({ "a": index[id], "a_door": from, "b": index[x.to], "b_door": to, "two_way": back >= 0 })
	var key: Array = [boxes, labels, links]
	if key != _route_key:
		_route_key = key.duplicate(true)
		_routes = Router.route_all(links, boxes, labels)
	for n: int in mini(links.size(), _routes.size()):
		var l: Dictionary = links[n]
		var r: Dictionary = _routes[n]
		var col: Color = LINK if l.two_way else LINK_ONE_WAY
		_dotted(l.a_door, r.a, col)  # each door (or exit, or arrival) out to its side
		_dotted(l.b_door, r.b, col)
		_curve(r.points, col, l.two_way, true)


## The exit in the other room that comes back to this one, nearest to where this one arrives.
func _way_back(id: StringName, i: int) -> int:
	var x: Exit = model.exits(id)[i]
	var arrive: Vector2 = model.entrance_map_point(x.to, x.at)
	var best: int = -1
	var best_d: float = INF
	var xs: Array[Exit] = model.exits(x.to)
	for j: int in xs.size():
		if xs[j].to != id:
			continue
		var d: float = model.exit_map_point(x.to, j).distance_to(arrive)
		if d < best_d:
			best_d = d
			best = j
	return best


## A dotted line between two map points (skipped when they're as good as the same point).
func _dotted(a: Vector2, b: Vector2, col: Color) -> void:
	var p: Vector2 = to_screen(a)
	var q: Vector2 = to_screen(b)
	if p.distance_to(q) > DOT_MIN:
		draw_dashed_line(p, q, col, 1.5, 4.0, true, true)


## Where a line to p meets box r's edge, and the way out of the box there (links.tsx boxEdge).
func _edge(r: Rect2, p: Vector2) -> Dictionary:
	var sides: Array = [
		[p.x - r.position.x, Vector2(r.position.x, p.y), Vector2.LEFT],
		[r.end.x - p.x, Vector2(r.end.x, p.y), Vector2.RIGHT],
		[p.y - r.position.y, Vector2(p.x, r.position.y), Vector2.UP],
		[r.end.y - p.y, Vector2(p.x, r.end.y), Vector2.DOWN],
	]
	var s: Array = sides[0]
	for o: Array in sides:
		if o[0] < s[0]:
			s = o
	return { "at": (s[1] as Vector2).clamp(r.position, r.end), "out": s[2] }


## A cubic (its 4 points, map units) drawn on screen; arrows at the ends asked for.
func _curve(c: PackedVector2Array, col: Color, arrow_a: bool, arrow_b: bool) -> void:
	var pts: PackedVector2Array = Router.sample(c, 32)
	for n: int in pts.size():
		pts[n] = to_screen(pts[n])
	draw_polyline(pts, Color(BG, 0.8), 5.0, true)
	draw_polyline(pts, col, 2.0, true)
	var p0: Vector2 = pts[0]
	var p3: Vector2 = pts[pts.size() - 1]
	if arrow_b:
		_arrow(p3, (p3 - to_screen(c[2])).normalized(), col)
	if arrow_a:
		_arrow(p0, (p0 - to_screen(c[1])).normalized(), col)


func _arrow(tip: Vector2, dir: Vector2, col: Color) -> void:
	var side: Vector2 = Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([tip, tip - dir * 10.0 + side * 5.0, tip - dir * 10.0 - side * 5.0]), col)
