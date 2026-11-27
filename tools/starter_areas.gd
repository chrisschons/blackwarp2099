class_name StarterAreas
extends RefCounted
## The five test areas (plans/complete/area-template.md T2), each testing one core thing, built from the
## template with placeholder shapes, and the world that links them in a line:
##   rail ⇄ upper-atmosphere ⇄ wave ⇄ town ⇄ (door) room
## Run once: `godot --headless --path . res://tools/import.tscn -- starter_areas`. It overwrites
## these five areas and content/world.tres, so after hand edits, don't run it again.

const STONE: Color = Color("#3d3654")
const FAR: Color = Color("#4a4466")
const MID: Color = Color("#3a3352")
const NEAR: Color = Color("#2a2440")
const DARK: Color = Color("#110e1a")
const GAP: float = 80.0  ## between areas on the world map (map units)


static func run() -> void:
	var made: Array[Area] = [rail(), upper_atmosphere(), wave(), town(), room()]
	var world: WorldDef = WorldDef.new()
	world.start = &"rail"
	var x: float = 0.0
	for a: Area in made:
		world.order.append(a.id)
		var at: Vector2 = Vector2(x, 0.0)
		if a.id == &"room":  # under the town, by its door
			at = world.positions[&"town"] + Vector2(300.0, 140.0)
		else:
			x += a.size.x * 0.1 + GAP
		world.positions[a.id] = at
		for n: Node in a.find_children("*", "Exit", true, false):
			var e: Exit = n
			world.links.append({ "room": a.id, "to": e.to, "at": e.at })
		print(a.id, ": ", error_string(AreaTools.save(a, WorldDef.scene_path(a.id))))
		a.free()
	print("world: ", error_string(ResourceSaver.save(world, WorldDef.PATH)))


# ---------------- the five ----------------

## Long horizontal travel: parallax over distance, every layer at once. Several screens wide, low.
static func rail() -> Area:
	var a: Area = _start(&"rail", "Rail", Vector2(7200, 900))
	_box(a, 0.0, Rect2(0, 700, 7200, 30), STONE)  # the rail
	for i: int in range(0, 7200, 600):  # its supports
		_box(a, 0.0, Rect2(i + 280, 730, 40, 170), STONE)
	_row(a, -1000.0, 900, Vector2(520, 520), 380, FAR)  # far mountains
	_row(a, -600.0, 600, Vector2(160, 420), 480, FAR)  # towers
	_row(a, -300.0, 400, Vector2(60, 300), 600, MID)  # pylons
	_row(a, -100.0, 300, Vector2(30, 160), 740, MID)  # posts by the rail
	_row(a, 200.0, 500, Vector2(40, 200), 760, NEAR)  # posts in front
	_row(a, 600.0, 1400, Vector2(140, 500), 650, DARK)  # big pillars right in front
	_edge(a, &"start", false, 600.0, &"", &"")  # where a new game starts (no exit)
	_edge(a, &"from-upper-atmosphere", true, 600.0, &"upper-atmosphere", &"from-rail")
	return a


## Open sky: flying in open space, few solids, the atmosphere at its strongest.
static func upper_atmosphere() -> Area:
	var a: Area = _start(&"upper-atmosphere", "Upper atmosphere", Vector2(3600, 2400))
	a.atmosphere.background = Color("#d8e6f5")
	a.atmosphere.background_strength = 100
	a.atmosphere.foreground = Color("#ffffff")
	a.atmosphere.foreground_strength = 20
	(a.get_node(Backdrop.NAME) as Backdrop).color = Color("#c9dcf0")
	_drop_layers(a, [600.0])
	_box(a, 0.0, Rect2(900, 1500, 420, 60), STONE)  # two floating islands
	_box(a, 0.0, Rect2(2300, 900, 360, 60), STONE)
	for d: float in [-1000.0, -600.0, -300.0, -100.0]:  # clouds at every depth behind
		for i: int in 6:
			var c: Vector2 = Vector2(fmod(i * 690.0 + d * -0.37, 3600.0), 300.0 + fmod(i * 830.0 + d * -0.61, 1800.0))
			_cloud(a, d, c, 260.0 + float(i % 3) * 90.0, FAR)
	for i: int in 4:
		_cloud(a, 200.0, Vector2(500.0 + i * 900.0, 400.0 + float(i % 2) * 1300.0), 200.0, Color("#e8eef6"))
	_edge(a, &"from-rail", false, 1200.0, &"rail", &"from-upper-atmosphere")
	_edge(a, &"from-wave", true, 1200.0, &"wave", &"from-upper-atmosphere")
	return a


## A combat arena: the kit in a fight (the wave spawner, content/waves/starter.tres).
static func wave() -> Area:
	var a: Area = _start(&"wave", "Wave", Vector2(1920, 1080))
	_box(a, 0.0, Rect2(0, 0, 1920, 40), STONE)  # ceiling
	_box(a, 0.0, Rect2(0, 1020, 1920, 60), STONE)  # floor
	_box(a, 0.0, Rect2(360, 700, 300, 30), STONE)  # two ledges
	_box(a, 0.0, Rect2(1260, 700, 300, 30), STONE)
	_row(a, -1000.0, 640, Vector2(300, 700), 380, FAR)
	_row(a, -300.0, 320, Vector2(80, 500), 520, MID)
	_row(a, 200.0, 640, Vector2(60, 160), 920, NEAR)
	_drop_layers(a, [600.0])
	var w: WaveSpawner = WaveSpawner.new()
	w.name = "Waves"
	w.wave = load("res://content/waves/starter.tres")
	a.add_child(w)
	_edge(a, &"from-upper-atmosphere", false, 540.0, &"upper-atmosphere", &"from-wave")
	_edge(a, &"from-town", true, 540.0, &"town", &"from-wave")
	return a


## NPCs and talking, with a dense foreground over the play layer. A door leads into `room`.
static func town() -> Area:
	var a: Area = _start(&"town", "Town", Vector2(4800, 1200))
	_box(a, 0.0, Rect2(0, 1000, 4800, 200), STONE)  # the street
	for i: int in range(0, 4800, 520):  # houses behind, two rows
		_house(a, -300.0, Vector2(i + 60, 1000), Vector2(360, 420), MID)
		_house(a, -100.0, Vector2(i + 320, 1000), Vector2(220, 260), NEAR)
	_row(a, -1000.0, 800, Vector2(500, 600), 500, FAR)
	_row(a, -600.0, 400, Vector2(140, 520), 560, FAR)
	_row(a, 200.0, 240, Vector2(24, 300), 900, DARK)  # lamp posts, close together
	_row(a, 600.0, 700, Vector2(260, 360), 1000, DARK)  # big dark shapes along the bottom
	AreaTools.add_npc(a, &"merchant", Vector2(900, 960), "Merchant", Color("#e8b04a"),
		PackedStringArray(["Everything's for sale. Most of it is also for sale elsewhere.",
			"Come back when you have money. Or don't. I'm here either way."]),
		load("res://img/npc/npc-merchant.png") as Texture2D, "center")
	AreaTools.add_npc(a, &"heavy_momma", Vector2(1900, 960), "Heavy Momma", Color("#ff6f9c"),
		PackedStringArray(["You look hungry. Everyone looks hungry.",
			"The soup is the same as yesterday. It was fine yesterday."]),
		load("res://img/npc/npc-heavy-momma.png") as Texture2D, "bottom_left")
	AreaTools.add_npc(a, &"wanda", Vector2(3700, 960), "Wanda", Color("#7fd6c8"),
		PackedStringArray(["I'm waiting for something. I forget what.",
			"If it comes by, tell it I left."]),
		load("res://img/npc/npc-wanda.png") as Texture2D, "bottom_right")
	_door(a, &"from-room", Vector2(3000, 1000), &"room", &"from-town", "Go in")
	_edge(a, &"from-wave", false, 800.0, &"wave", &"from-town")
	return a


## An interior: one screen, `lock_camera` on, entered from `town` and left back to it.
static func room() -> Area:
	var a: Area = _start(&"room", "Room", Vector2(960, 540))
	a.lock_camera = true
	_drop_layers(a, [-1000.0, -600.0, -100.0, 600.0])
	_box(a, 0.0, Rect2(0, 0, 960, 30), STONE)  # ceiling, floor, walls
	_box(a, 0.0, Rect2(0, 490, 960, 50), STONE)
	_box(a, 0.0, Rect2(0, 0, 30, 540), STONE)
	_box(a, 0.0, Rect2(930, 0, 30, 540), STONE)
	_box(a, -300.0, Rect2(520, 120, 300, 220), MID)  # a shelf on the back wall
	_box(a, -300.0, Rect2(200, 140, 160, 120), FAR)  # a window
	_box(a, 200.0, Rect2(600, 420, 260, 30), DARK)  # a table edge in front
	_box(a, 200.0, Rect2(620, 450, 20, 40), DARK)
	_box(a, 200.0, Rect2(820, 450, 20, 40), DARK)
	_door(a, &"from-town", Vector2(120, 490), &"town", &"from-room", "Leave")
	return a


# ---------------- helpers ----------------

## A copy of the template, emptied: its layers kept (with nothing on them), entrances gone.
static func _start(id: StringName, title: String, size: Vector2) -> Area:
	var a: Area = AreaTools.from_template(id, title)
	a.size = size
	a.atmosphere = a.atmosphere.duplicate() if a.atmosphere != null else AtmosphereDef.new()
	for l: Node in a.get_node("Layers").get_children():
		for c: Node in l.get_children():
			l.remove_child(c)
			c.free()
	for p: Node in a.get_node("Pieces").get_children():
		a.get_node("Pieces").remove_child(p)
		p.free()
	return a


static func _drop_layers(a: Area, depths: Array) -> void:
	for l: Node in a.get_node("Layers").get_children():
		if depths.has((l as DepthLayer).depth):
			a.get_node("Layers").remove_child(l)
			l.free()


static func _box(a: Area, depth: float, r: Rect2, c: Color) -> void:
	AreaTools.add_shape(a, depth, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end,
		Vector2(r.position.x, r.end.y)]), c)


## Boxes `size` big every `step` across the area, their tops at `top`.
static func _row(a: Area, depth: float, step: int, size: Vector2, top: float, c: Color) -> void:
	for x: int in range(0, int(a.size.x) + step, step):
		_box(a, depth, Rect2(x, top, size.x, size.y), c)


## A house: a box standing on `foot` (bottom-left) with a pointed roof.
static func _house(a: Area, depth: float, foot: Vector2, size: Vector2, c: Color) -> void:
	_box(a, depth, Rect2(foot.x, foot.y - size.y, size.x, size.y), c)
	AreaTools.add_shape(a, depth, PackedVector2Array([Vector2(foot.x - 20, foot.y - size.y),
		Vector2(foot.x + size.x / 2.0, foot.y - size.y - size.x * 0.4), Vector2(foot.x + size.x + 20, foot.y - size.y)]), c)


## A rough cloud: an octagon around `c`, flattened.
static func _cloud(a: Area, depth: float, c: Vector2, r: float, col: Color) -> void:
	var pts: PackedVector2Array = []
	for i: int in 8:
		var t: float = TAU * i / 8.0
		pts.append(c + Vector2(cos(t) * r, sin(t) * r * 0.45))
	AreaTools.add_shape(a, depth, pts, col)


## An entrance just inside the left or right edge at height `y`, and (with `to`) an edge exit there.
static func _edge(a: Area, id: StringName, right: bool, y: float, to: StringName, at: StringName) -> void:
	var w: float = a.size.x
	AreaTools.add_entrance(a, id, Vector2(w - 120.0 if right else 120.0, y), -1 if right else 1)
	if to != &"":
		AreaTools.add_exit(a, Rect2(w - 20.0 if right else 0.0, y - 200.0, 20.0, 400.0), to, at, false)


## A door standing on `foot` (its bottom middle), and an entrance in front of it.
static func _door(a: Area, id: StringName, foot: Vector2, to: StringName, at: StringName, label: String) -> void:
	AreaTools.add_exit(a, Rect2(foot.x - 40.0, foot.y - 140.0, 80.0, 140.0), to, at, true, label)
	AreaTools.add_entrance(a, id, foot + Vector2(0.0, -40.0), 1)
