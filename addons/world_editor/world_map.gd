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
##   drag a node (the big dots: an exit's, an entrance's)  move it: a door goes anywhere (red when
##                         out of its area), an edge exit jumps to the nearest edge and fills it;
##                         a two-way door's arrival point comes with it
##   click a connection's curve or an exit's node   select it      Delete: remove it (both ways)
##   Area tool (A): drag a box to make a new area that size (snapped to 100; only written on Save)
##   Door tool (D) / Edge tool (E): drag from one area to another to connect them both ways;
##                         Select tool (V or Esc) for everything above
##   Ctrl/Cmd+Z  undo      Ctrl/Cmd+Shift+Z, Ctrl+Y  redo
##   scroll / pinch        zoom             two-finger scroll, middle-drag, Space-drag: pan

signal selected(id: StringName)  ## &"" when nothing is
signal moved(id: StringName, pos: Vector2)
## A room's bounds were dragged to a new size (already snapped).
signal room_resized(id: StringName, size: Vector2)
signal open_requested(id: StringName)
## A door, edge exit or entrance was moved, removed or picked (the panel shows the change).
signal pieces_changed(id: StringName)
signal tool_changed(tool: String)
signal undo_requested
signal redo_requested
## Something to show in the status line.
signal said(text: String)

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
## A connection end's node (an exit's dot) and an entrance's dot (screen px radius).
const NODE_R: float = 7.0
const ENTRANCE_R: float = 5.5
## Each area's default entrance (where you arrive when nothing names one): bigger, gold; the
## world's start area's is labelled START (a new game begins there).
const START_R: float = 10.0
const START: Color = Color("#ffd447")
## How near a connection's curve (screen px) a click selects it.
const CURVE_PICK: float = 6.0
## The tools: "select" (move, resize, pick), "area" (drag a box: a new area), "door" and "edge"
## (drag between areas to connect them).
const TOOLS: Array[String] = ["select", "area", "door", "edge"]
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
var _links: Array[Dictionary] = []  ## the links last drawn (with their exit: id, i)
var tool: String = "select":
	set(v):
		if v == tool or not TOOLS.has(v):
			return
		tool = v
		if not _drag.is_empty() and (_drag.kind == "connect" or _drag.kind == "area"):
			_drag = {}
		mouse_default_cursor_shape = CURSOR_CROSS if v != "select" else CURSOR_ARROW
		tool_changed.emit(v)
		queue_redraw()
var _mouse: Vector2 = Vector2.ZERO  ## the pointer (screen), for the connect preview
var _hovering: bool = false  ## the pointer is over the map (for the Edge tool's hover preview)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hovering:
		_hovering = false
		queue_redraw()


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
	for id: StringName in ids:  # an exit's node first (its arrival dot often sits near it)
		for i: int in model.exits(id).size():
			if exit_node_screen(id, i).distance_to(screen) <= NODE_R + 3.0:
				return { "id": id, "kind": "exit", "i": i }
	for id: StringName in ids:  # then an entrance, then on a door's frame
		var es: Array[Entrance] = model.entrances(id)
		for i: int in es.size():
			if entrance_screen(id, i).distance_to(screen) <= _entrance_r(id, i) + 3.0:
				return { "id": id, "kind": "entrance", "i": i }
		var xs: Array[Exit] = model.exits(id)
		for i: int in xs.size():
			if xs[i].door and exit_screen_rect(id, i).grow(3.0).has_point(screen):
				return { "id": id, "kind": "exit", "i": i }
	return {}


## The connection whose curve passes under a screen point, as its exit { id, kind: "exit", i }
## (a two-way one: the end nearer the point), or empty.
func link_at(screen: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = CURVE_PICK
	for n: int in mini(_links.size(), _routes.size()):
		var pts: PackedVector2Array = Router.sample(_routes[n].points, 32)
		for k: int in pts.size() - 1:
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(screen, to_screen(pts[k]), to_screen(pts[k + 1]))
			var d: float = q.distance_to(screen)
			if d < best_d:
				best_d = d
				var l: Dictionary = _links[n]
				var use_back: bool = l.back >= 0 and k > pts.size() / 2
				best = { "id": l.to if use_back else l.id, "kind": "exit", "i": l.back if use_back else l.i }
	return best


## Where an exit's node (its big dot) sits on screen: its box's middle.
func exit_node_screen(id: StringName, i: int) -> Vector2:
	return to_screen(model.exit_map_point(id, i))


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
			if mb.pressed and tool == "area":  # Area: drag out a box anywhere
				grab_focus()
				_drag = { "kind": "area", "start": mb.position, "moved": false }
				_mouse = mb.position
				accept_event()
				return
			if mb.pressed and tool != "select":  # Door / Edge: drag from an area to another
				grab_focus()
				var from: StringName = room_at(mb.position)
				if from != &"":
					_drag = { "id": from, "kind": "connect", "from": _room_point(from, mb.position), "start": mb.position, "moved": false }
					_mouse = mb.position
				queue_redraw()
				accept_event()
				return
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
				var on_curve: bool = false
				if hit.is_empty():
					hit = link_at(mb.position)
					on_curve = not hit.is_empty()
				var id: StringName = hit.id if not hit.is_empty() else room_at(mb.position)
				if mb.double_click and id != &"" and not on_curve:
					open_requested.emit(id)
					return
				if on_curve:  # a connection: select it (Delete removes it)
					_select(id)
					piece = hit
					pieces_changed.emit(id)
					queue_redraw()
					accept_event()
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
				if d.kind == "connect":
					_finish_connect(d, mb.position)
				elif d.kind == "area":
					_finish_area(d, mb.position)
				elif d.moved:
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
		elif _drag.is_empty() and tool != "select":
			_mouse = mm.position
			_hovering = true
			if tool == "edge":  # the edge a drag from here would start on
				queue_redraw()
		elif _drag.is_empty():
			var e: Vector2 = handle_at(mm.position)
			mouse_default_cursor_shape = CURSOR_FDIAGSIZE if e == Vector2.ONE else CURSOR_HSIZE if e.x > 0.0 \
				else CURSOR_VSIZE if e.y > 0.0 else CURSOR_ARROW
		elif _drag.kind == "connect" or _drag.kind == "area":
			_mouse = mm.position
			_drag.moved = _drag.moved or mm.position.distance_to(_drag.start) > 4.0
			queue_redraw()
		elif _drag.moved or mm.position.distance_to(_drag.start) > 4.0:
			if not _drag.moved:  # the first move: undo comes back to before the drag
				model.checkpoint({ "room": "Move area", "resize": "Resize area", "exit": "Move exit", "entrance": "Move entrance" }[_drag.kind])
			_drag.moved = true
			if _drag.kind == "room":
				var at: Vector2 = to_map(mm.position)
				for g: StringName in _drag.grabs:
					model.world.positions[g] = (at - _drag.grabs[g]).round()
			elif _drag.kind == "resize":
				var grown: Vector2 = (to_map(mm.position) - _drag.grab) / WorldModel.K * _drag.edges
				model.room(_drag.id).size = WorldModel.snap_size(_drag.from + grown).max(Vector2(200, 200))
			elif _drag.kind == "exit" and not model.exits(_drag.id)[_drag.i].door:
				model.move_edge(_drag.id, _drag.i, _room_point(_drag.id, mm.position))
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
	if k != null and k.pressed and k.keycode == KEY_Z and k.is_command_or_control_pressed():
		if k.shift_pressed:
			redo_requested.emit()
		else:
			undo_requested.emit()
		accept_event()
		return
	if k != null and k.pressed and k.keycode == KEY_Y and k.ctrl_pressed:
		redo_requested.emit()
		accept_event()
		return
	if k != null and k.pressed and not k.is_command_or_control_pressed() and not k.alt_pressed:
		var pick: String = { KEY_V: "select", KEY_A: "area", KEY_D: "door", KEY_E: "edge", KEY_ESCAPE: "select" }.get(k.keycode, "")
		if pick != "":
			tool = pick
			accept_event()
			return
	if k != null and k.keycode == KEY_SPACE:
		_space = k.pressed
		accept_event()
	elif k != null and k.pressed and k.keycode == KEY_F:
		frame_all()
		accept_event()
	elif k != null and k.pressed and (k.keycode == KEY_DELETE or k.keycode == KEY_BACKSPACE) and not piece.is_empty():
		if not model.rooms.has(piece.id):
			piece = {}
			return
		var count: int = model.exits(piece.id).size() if piece.kind == "exit" else model.entrances(piece.id).size()
		if piece.i >= count:  # (stale: it was removed from the panel)
			piece = {}
			return
		if piece.kind == "exit":
			model.checkpoint("Delete connection")
			model.remove_connection(piece.id, piece.i)
		else:
			model.checkpoint("Delete entrance")
			model.remove_entrance(piece.id, piece.i)
		var id: StringName = piece.id
		piece = {}
		pieces_changed.emit(id)
		queue_redraw()
		accept_event()


## A screen point in a room's own units.
func _room_point(id: StringName, screen: Vector2) -> Vector2:
	return (to_map(screen) - model.map_rect(id).position) / WorldModel.K


## The box an Area-tool drag from `a` to `b` (screen) makes: its top-left on the map and its size
## in room units (snapped to 100, at least 200 × 200).
func area_box(a: Vector2, b: Vector2) -> Dictionary:
	var r: Rect2 = Rect2(to_map(a), Vector2.ZERO).expand(to_map(b))
	return { "at": r.position.round(), "size": WorldModel.snap_size(r.size / WorldModel.K).max(Vector2(200, 200)) }


## Area tool released: a new area (untitled-area-N) from the template, the size of the box. It's
## only in the editor until Save writes it.
func _finish_area(d: Dictionary, at: Vector2) -> void:
	queue_redraw()
	if not d.moved:
		return
	var box: Dictionary = area_box(d.start, at)
	var id: StringName = model.untitled_id()
	model.checkpoint("New area")
	model.new_room(id, box.at)
	model.resize(id, box.size)
	_select(id)
	said.emit("New area %s (written when you Save)" % id)
	pieces_changed.emit(id)


## Door / Edge tool released: connect the area it started in to the one under the pointer.
func _finish_connect(d: Dictionary, at: Vector2) -> void:
	queue_redraw()
	if not d.moved:
		return
	var to: StringName = room_at(at)
	if to == &"":
		said.emit("Drop the other end inside an area")
		return
	var pb: Vector2 = _room_point(to, at)
	var x: Exit
	if tool == "door":
		model.checkpoint("Add door connection")
		x = model.connect_doors(d.id, d.from, to, pb)
		said.emit("Door: %s ⇄ %s" % [d.id, to])
	else:
		model.checkpoint("Add edge connection")
		var r: Dictionary = model.connect_edges(d.id, d.from, to, pb)
		x = r.exit
		said.emit("Edge: %s ⇄ %s%s" % [d.id, to, "  (replaced the old connection on that edge)" if r.replaced > 0 else ""])
	_select(d.id)
	piece = { "id": d.id, "kind": "exit", "i": model.exits(d.id).find(x) }
	pieces_changed.emit(d.id)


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
	for id: StringName in ids:
		_draw_spawn_lines(id)
	for id: StringName in ids:
		_draw_nodes(id)
	_draw_handles()
	_draw_connect()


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


## Doors as small frames and edge exits as bands, at their place in the room (their nodes and the
## entrances' dots are drawn over the curves: _draw_nodes).
func _draw_pieces(id: StringName, _box: Rect2) -> void:
	var xs: Array[Exit] = model.exits(id)
	for i: int in xs.size():
		var r: Rect2 = exit_screen_rect(id, i)
		if xs[i].door:
			draw_rect(r, Color(Fx.INK, 0.9))
			draw_rect(r, LINK_BROKEN if model.out_of_bounds(id, i) else DOOR, false, 1.0)
		else:
			draw_rect(r, Color(EDGE_EXIT, 0.3))
			draw_rect(r, Color(EDGE_EXIT, 0.7), false, 1.0)
		if _is_piece(id, "exit", i):
			draw_rect(r.grow(3.0), SELECT, false, 2.0)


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
			var back: int = model.way_back(id, i)
			if back >= 0:
				done["%s:%d" % [x.to, back]] = true
			# a two-way passage runs door to door; a one-way one from the door to where you arrive
			var to: Vector2 = model.exit_map_point(x.to, back) if back >= 0 else model.entrance_map_point(x.to, x.at)
			var out: bool = model.out_of_bounds(id, i) or (back >= 0 and model.out_of_bounds(x.to, back))
			links.append({ "a": index[id], "a_door": from, "b": index[x.to], "b_door": to, "two_way": back >= 0,
				"id": id, "i": i, "to": x.to, "back": back, "out": out })
	var key: Array = [boxes, labels, links]
	if key != _route_key:
		_route_key = key.duplicate(true)
		_routes = Router.route_all(links, boxes, labels)
	_links = links
	for n: int in mini(links.size(), _routes.size()):
		var l: Dictionary = links[n]
		var r: Dictionary = _routes[n]
		var col: Color = LINK_BROKEN if l.out else LINK if l.two_way else LINK_ONE_WAY
		var picked: bool = _is_piece(l.id, "exit", l.i) or (l.back >= 0 and _is_piece(l.to, "exit", l.back))
		_dotted(l.a_door, r.a, col)  # each door (or exit, or arrival) out to its side
		_dotted(l.b_door, r.b, col)
		_curve(r.points, SELECT if picked else col, l.two_way, true, 4.0 if picked else 2.0)


## From each exit's node, a dotted line to its spawn point: the entrance in the same area its
## way back arrives at.
func _draw_spawn_lines(id: StringName) -> void:
	var es: Array[Entrance] = model.entrances(id)
	for i: int in model.exits(id).size():
		var e: Entrance = model.arrival_for(id, i)
		if e == null:
			continue
		var a: Vector2 = exit_node_screen(id, i)
		var b: Vector2 = entrance_screen(id, es.find(e))
		if a.distance_to(b) > NODE_R + _entrance_r(id, es.find(e)):
			draw_dashed_line(a, b, Color(ENTRANCE, 0.8), 1.5, 4.0, true, true)


## Each exit's node (a big dot at its middle: cream for a door, pink for an edge, red for a door
## out of its area) and each entrance's dot, over the curves so they're easy to grab.
func _draw_nodes(id: StringName) -> void:
	var xs: Array[Exit] = model.exits(id)
	for i: int in xs.size():
		var p: Vector2 = exit_node_screen(id, i)
		var col: Color = LINK_BROKEN if model.out_of_bounds(id, i) else DOOR if xs[i].door else EDGE_EXIT
		draw_circle(p, NODE_R + 1.5, BG)
		draw_circle(p, NODE_R, col)
		if xs[i].to == &"":  # leads nowhere: hollow
			draw_circle(p, NODE_R - 3.0, BG)
		if _is_piece(id, "exit", i):
			draw_arc(p, NODE_R + 4.0, 0.0, TAU, 24, SELECT, 2.5)
	for i: int in model.entrances(id).size():
		var p: Vector2 = entrance_screen(id, i)
		var r: float = _entrance_r(id, i)
		if is_start(id, i):  # a gold ring around a dark core and a gold centre, labelled
			draw_circle(p, r + 2.0, BG)
			draw_circle(p, r, START)
			draw_circle(p, r - 3.0, BG)
			draw_circle(p, r - 5.5, START)
			if id == model.world.start:
				var font: Font = get_theme_default_font()
				var w: float = font.get_string_size("START", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
				draw_string(font, p + Vector2(-w / 2.0, -r - 5.0), "START", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, START)
		else:
			draw_circle(p, r + 1.5, BG)
			draw_circle(p, r, ENTRANCE)
		if _is_piece(id, "entrance", i):
			draw_arc(p, r + 4.0, 0.0, TAU, 24, SELECT, 2.5)


## Whether entrance i is its room's default entrance (in the start area: where a new game begins).
func is_start(id: StringName, i: int) -> bool:
	return i == model.default_entrance(id)


func _entrance_r(id: StringName, i: int) -> float:
	return START_R if is_start(id, i) else ENTRANCE_R


## Hovering with the Edge tool: the band on the nearest edge of the area under the pointer.
## While dragging with the Door or Edge tool: where each end will go (a door frame, or the edge's
## band) and a line between them, red while the pointer isn't over an area.
func _draw_connect() -> void:
	if not _drag.is_empty() and _drag.kind == "area":
		if _drag.moved:  # the new area's box, snapped, and its size
			var box: Dictionary = area_box(_drag.start, _mouse)
			var r: Rect2 = Rect2(to_screen(box.at), box.size * WorldModel.K * zoom)
			draw_rect(r, Color(SELECT, 0.15))
			for side: Array in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end], [r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]:
				draw_dashed_line(side[0], side[1], SELECT, 2.0, 6.0, true, true)
			draw_string(get_theme_default_font(), r.end + Vector2(8, 16), "%d × %d" % [box.size.x, box.size.y],
				HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, SELECT)
		return
	if _drag.is_empty() and tool == "edge" and _hovering and not _panning:
		var over: StringName = room_at(_mouse)  # hovering: the edge a drag from here starts on
		if over != &"":
			draw_circle(_end_preview(over, _room_point(over, _mouse), LINK), NODE_R, Color(LINK, 0.6))
		return
	if _drag.is_empty() or _drag.kind != "connect" or not _drag.moved:
		return
	var to: StringName = room_at(_mouse)
	var col: Color = LINK if to != &"" else LINK_BROKEN
	var a: Vector2 = _end_preview(_drag.id, _drag.from, col)
	var b: Vector2 = _mouse
	if to != &"":
		b = _end_preview(to, _room_point(to, _mouse), col)
	draw_line(a, b, Color(BG, 0.8), 5.0, true)
	draw_dashed_line(a, b, col, 2.0, 8.0, true, true)
	draw_circle(a, NODE_R, col)
	draw_circle(b, NODE_R, col)


## One end of the connection being dragged, drawn in room `id` at p (room units); returns where
## its node will be (screen).
func _end_preview(id: StringName, p: Vector2, col: Color) -> Vector2:
	var origin: Vector2 = to_screen(model.map_rect(id).position)
	var k: float = WorldModel.K * zoom
	var s: Vector2 = model.room(id).size
	if tool == "edge":
		var band: Rect2 = WorldModel.fit_edge(s, WorldModel.nearest_side(s, p))
		var r: Rect2 = Rect2(origin + band.position * k, band.size * k)
		draw_rect(r, Color(col, 0.35))
		draw_rect(r, col, false, 2.0)
		return r.get_center()
	var door: Rect2 = Rect2(origin + (p - Vector2(40, 70)) * k, Vector2(80, 140) * k)
	var c: Vector2 = door.get_center()
	door = Rect2(c - door.size.max(Vector2(7, 12)) / 2.0, door.size.max(Vector2(7, 12)))
	draw_rect(door, Color(Fx.INK, 0.9))
	draw_rect(door, col, false, 1.5)
	return c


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
func _curve(c: PackedVector2Array, col: Color, arrow_a: bool, arrow_b: bool, width: float = 2.0) -> void:
	var pts: PackedVector2Array = Router.sample(c, 32)
	for n: int in pts.size():
		pts[n] = to_screen(pts[n])
	draw_polyline(pts, Color(BG, 0.8), width + 3.0, true)
	draw_polyline(pts, col, width, true)
	var p0: Vector2 = pts[0]
	var p3: Vector2 = pts[pts.size() - 1]
	if arrow_b:
		_arrow(p3, (p3 - to_screen(c[2])).normalized(), col)
	if arrow_a:
		_arrow(p0, (p0 - to_screen(c[1])).normalized(), col)


func _arrow(tip: Vector2, dir: Vector2, col: Color) -> void:
	var side: Vector2 = Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([tip, tip - dir * 10.0 + side * 5.0, tip - dir * 10.0 - side * 5.0]), col)
