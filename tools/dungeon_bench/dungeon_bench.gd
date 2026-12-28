extends Control
## Bench for dungeon layouts (plans/dungeons.md DG1). Open dungeon_bench.tscn and press F6.
## Left / Right: the last or next seed. R: a random one. G: many at once (click one to open it).
## 1 to 5: straight to that dungeon's guardian. C: copy the seed. Enter: fly this layout (Backspace comes back here). T: test 1,000 seeds. Edit content/dungeon.tres to change rooms and rules.

const BG: Color = Color("#17171a")
const INK: Color = Color("#0c0c0e")
const TEXT: Color = Color("#d8d8d8")
const DIM: Color = Color("#8c8c92")
const PATH_LINE: Color = Color("#ffffff")
const LOOP_LINE: Color = Color("#7fc8ff")
const PANEL: float = 430.0
const COLUMNS: int = 5
const ROWS: int = 4
## Greys by kind, with the three you go looking for picked out.
const FILL: Dictionary = {
	DungeonRoomDef.Kind.ENTRY: Color("#5f8a6b"), DungeonRoomDef.Kind.SMALL: Color("#56565e"),
	DungeonRoomDef.Kind.MEDIUM: Color("#62626b"), DungeonRoomDef.Kind.LONG: Color("#74747e"),
	DungeonRoomDef.Kind.TALL: Color("#74747e"), DungeonRoomDef.Kind.ARENA: Color("#8a8a95"),
	DungeonRoomDef.Kind.VAULT: Color("#b08c3e"), DungeonRoomDef.Kind.REST: Color("#4f86a8"),
	DungeonRoomDef.Kind.GUARDIAN: Color("#a34a4a"),
}

static var _last_seed: int = 1  ## the layout you flew last, shown again when you come back

var seed_now: int = _last_seed
var gallery: bool = false
var _def: DungeonDef
var _layout: DungeonLayout
var _many: Array[DungeonLayout] = []
var _result: String = ""
var _font: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = ThemeDB.fallback_font
	_def = DungeonDef.main()
	resized.connect(queue_redraw)
	show_seed(seed_now)


func show_seed(s: int) -> void:
	seed_now = maxi(0, s)
	if gallery:
		_many.clear()
		for i: int in COLUMNS * ROWS:
			_many.append(DungeonLayout.make(_def, seed_now + i))
	else:
		_layout = DungeonLayout.make(_def, seed_now)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	var step: int = COLUMNS * ROWS if gallery else 1
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed:
		match k.physical_keycode:
			KEY_RIGHT:
				show_seed(seed_now + step)
			KEY_LEFT:
				show_seed(seed_now - step)
			KEY_R:
				show_seed(randi() % 1000000)
			KEY_G:
				gallery = not gallery
				show_seed(seed_now)
			KEY_C:
				DisplayServer.clipboard_set(str(seed_now))
			KEY_ENTER, KEY_KP_ENTER:
				if not gallery and _layout != null:
					DungeonRun.back_to = scene_file_path
					_last_seed = seed_now
					DungeonRun.begin(_layout)
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				if not gallery and _layout != null:
					DungeonRun.back_to = scene_file_path
					_last_seed = seed_now
					DungeonRun.practise(k.physical_keycode - KEY_0, _layout)
			KEY_T:
				_result = test_seeds(1000)
				queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var m: InputEventMouseButton = event as InputEventMouseButton
	if m == null or not m.pressed or m.button_index != MOUSE_BUTTON_LEFT or not gallery:
		return
	for i: int in _many.size():
		if _tile(i).has_point(m.position):
			gallery = false
			show_seed(seed_now + i)
			return


## Makes this many layouts and sums them up.
func test_seeds(n: int) -> String:
	var t0: int = Time.get_ticks_msec()
	var failed: int = 0
	var wrong: int = 0
	var looped: int = 0
	var direct: Array[float] = []
	var full: Array[float] = []
	for s: int in n:
		var l: DungeonLayout = DungeonLayout.make(_def, s)
		if l == null:
			failed += 1
			continue
		wrong += 0 if l.problems().is_empty() else 1
		looped += 1 if l.loop_count() > 0 else 0
		direct.append(l.seconds_direct())
		full.append(l.seconds_full())
	var ms: float = float(Time.get_ticks_msec() - t0) / n
	if full.is_empty():
		return "%d seeds: no layouts" % n
	direct.sort()
	full.sort()
	return "%d seeds\nno layout: %d\nwith problems: %d\nwith a loop: %d%%\nto the guardian: %s\nevery room: %s\n%.1f ms each" % [
		n, failed, wrong, roundi(100.0 * looped / full.size()), _range(direct), _range(full), ms]


static func _range(v: Array[float]) -> String:
	return "%s (%s to %s)" % [_clock(v[v.size() / 2]), _clock(v[0]), _clock(v[-1])]


static func _clock(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]


# ---------------- drawing ----------------

func _tile(i: int) -> Rect2:
	var cell: Vector2 = Vector2(size.x / COLUMNS, size.y / ROWS)
	return Rect2(Vector2(i % COLUMNS, i / COLUMNS) * cell, cell)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	if gallery:
		for i: int in _many.size():
			var r: Rect2 = _tile(i)
			draw_rect(r, INK, false, 2.0)
			if _many[i] != null:
				_draw_layout(_many[i], r.grow_individual(-18, -34, -18, -14), false)
				_text(r.position + Vector2(12, 24), "%d    %s" % [seed_now + i, _clock(_many[i].seconds_full())], DIM, 16)
		return
	if _layout == null:
		_text(Vector2(40, 60), "Seed %d: nothing fits. Check the rooms and rules in %s" % [seed_now, DungeonDef.PATH], TEXT, 20)
		return
	_draw_layout(_layout, Rect2(PANEL, 40, size.x - PANEL - 40, size.y - 80), true)
	_draw_panel()


func _draw_panel() -> void:
	var y: float = 64.0
	y = _text(Vector2(36, y), "Seed %d" % seed_now, TEXT, 34) + 12
	y = _text(Vector2(36, y), "%d rooms, %d on the main path" % [_layout.rooms.size(), _layout.path.size()], TEXT, 18)
	y = _text(Vector2(36, y), "%d loop%s" % [_layout.loop_count(), "" if _layout.loop_count() == 1 else "s"], TEXT, 18)
	y = _text(Vector2(36, y), "To the guardian: about %s" % _clock(_layout.seconds_direct()), TEXT, 18)
	y = _text(Vector2(36, y), "Every room: about %s" % _clock(_layout.seconds_full()), TEXT, 18) + 20
	for kind: int in FILL:
		draw_rect(Rect2(36, y - 14, 18, 18), FILL[kind])
		y = _text(Vector2(66, y), (DungeonRoomDef.Kind.keys()[kind] as String).capitalize(), DIM, 16)
	y += 8
	draw_line(Vector2(36, y - 6), Vector2(54, y - 6), PATH_LINE, 3.0)
	y = _text(Vector2(66, y), "Main path", DIM, 16)
	draw_line(Vector2(36, y - 6), Vector2(54, y - 6), LOOP_LINE, 3.0)
	y = _text(Vector2(66, y), "Loop", DIM, 16) + 20
	for line: String in ["Left / Right: seed", "R: random seed", "G: many at once", "Enter: fly it (Backspace: back)", "1 to 5: fight that dungeon's guardian", "C: copy the seed", "T: test 1,000 seeds"]:
		y = _text(Vector2(36, y), line, DIM, 16)
	y += 20
	for line: String in _result.split("\n", false):
		y = _text(Vector2(36, y), line, TEXT, 16)


func _draw_layout(l: DungeonLayout, box: Rect2, big: bool) -> void:
	var b: Rect2 = Rect2(l.bounds())
	var ratio: float = DungeonRoomDef.CELL.y / DungeonRoomDef.CELL.x
	var w: float = minf(box.size.x / b.size.x, box.size.y / (b.size.y * ratio))
	if big:
		w = minf(w, 150.0)
	var cell: Vector2 = Vector2(w, w * ratio)
	var origin: Vector2 = box.get_center() - (b.position + b.size / 2.0) * cell
	var wall: float = 4.0 if big else 2.0
	for r: DungeonLayout.Placed in l.rooms:
		var rect: Rect2 = Rect2(origin + Vector2(r.at) * cell, Vector2(r.def.cells) * cell)
		draw_rect(rect, FILL[r.def.kind])
		draw_rect(rect, INK, false, wall)
	for link: DungeonLayout.Link in l.links:  # a gap in the wall at each door
		var at: Vector2 = _door_at(l, link, origin, cell)
		var flat: bool = DungeonRoomDef.side(link.a_door) in ["T", "B"]
		var gap: Vector2 = Vector2(cell.x * 0.2, wall * 2.0) if flat else Vector2(wall * 2.0, cell.y * 0.35)
		draw_rect(Rect2(at - gap / 2.0, gap), LOOP_LINE if link.loop else TEXT)
	for i: int in range(1, l.path.size()):
		var a: DungeonLayout.Placed = l.rooms[l.path[i - 1]]
		var c: DungeonLayout.Placed = l.rooms[l.path[i]]
		for link: DungeonLayout.Link in l.links:
			if not link.loop and link.a == l.path[i - 1] and link.b == l.path[i]:
				var door: Vector2 = _door_at(l, link, origin, cell)
				draw_polyline(PackedVector2Array([origin + _middle(a) * cell, door, origin + _middle(c) * cell]),
					Color(PATH_LINE, 0.45), 3.0 if big else 1.5, true)
	if not big:
		return
	for i: int in l.rooms.size():
		var r: DungeonLayout.Placed = l.rooms[i]
		var corner: Vector2 = origin + Vector2(r.at) * cell + Vector2(9, 21)
		_text(corner, String(r.def.id), Color(TEXT, 0.9), 14)


static func _middle(r: DungeonLayout.Placed) -> Vector2:
	return Vector2(r.at) + Vector2(r.def.cells) / 2.0


## Where a link's doors meet, on screen.
static func _door_at(l: DungeonLayout, link: DungeonLayout.Link, origin: Vector2, cell: Vector2) -> Vector2:
	var r: DungeonLayout.Placed = l.rooms[link.a]
	var here: Vector2 = Vector2(r.at + r.def.door_cell(link.a_door)) + Vector2(0.5, 0.5)
	return origin + (here + Vector2(DungeonRoomDef.STEP[DungeonRoomDef.side(link.a_door)]) * 0.5) * cell


func _text(at: Vector2, s: String, color: Color, font_size: int) -> float:
	draw_string(_font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	return at.y + font_size * 1.5
