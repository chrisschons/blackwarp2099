class_name SceneryTest
extends Node
## Seven biomes side by side, two screens wide each, to try out terrain edges built from small scenery bits.
## Open scenery_test.tscn, or _2, _3, _4 (dungeon interiors), _5 (from further out) or _6 (blends, three
## screens tall), and press F6. You can't die.
## N / B: the next or last biome. L: names on every bit (its file name). G: grow them all another way.

const CREAM: Color = Color("#ece4d0")
## The names stay up this long after you come into a biome.
const TITLE_TIME: float = 4.0

## The kits (content/scenery/), left to right. (Not a PackedStringArray: exported builds lose those from a scene.)
@export var kit_ids: Array[String] = ["snow", "crystal", "bone", "jungle", "swamp", "ruins", "seabed"]

## One biome's size: two screens wide (and three tall in _6).
@export var slice: Vector2 = Vector2(2560, 720)

var kits: Array[SceneryKit] = []
var names: bool = false
var at: int = -1
var _since: float = 0.0
var _hud: Control
var _was_god: bool = false


func _enter_tree() -> void:
	_was_god = Tune.god
	Tune.god = true


func _exit_tree() -> void:
	Tune.god = _was_god


func _ready() -> void:
	for id: String in kit_ids:
		kits.append(load(SceneryBitDef.CONTENT + id + ".tres"))
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 4  # with the HUD
	add_child(layer)
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.draw.connect(_draw_hud)
	layer.add_child(_hud)


## The biome at `x`, of `n`, each `wide`.
static func biome_at(x: float, n: int, wide: float) -> int:
	return clampi(floori(x / wide), 0, n - 1)


func _process(delta: float) -> void:
	var now: int = biome_at(Combat.current.player.position.x, kit_ids.size(), slice.x)
	_since = 0.0 if now != at else _since + delta
	at = now
	_hud.queue_redraw()


## To the first of biome `i`'s two screens.
func go(i: int) -> void:
	var p: Player = Combat.current.player
	p.position = open_spot(Vector2((posmod(i, kit_ids.size()) + 0.25) * slice.x, slice.y * 0.46))
	p.reset_physics_interpolation()
	get_viewport().get_camera_2d().call(&"snap")


## The nearest open air straight above or below `from`.
func open_spot(from: Vector2) -> Vector2:
	var walls: Array[PackedVector2Array] = []
	for n: Node in get_parent().find_children("*", "AreaShape"):
		if (n as AreaShape).solid:
			walls.append((n as AreaShape).global_transform * (n as AreaShape).polygon)
	for step: int in 24:
		for way: float in [-1.0, 1.0]:
			var p: Vector2 = from + Vector2(0, way * step * 25.0)
			var room: PackedVector2Array = [p + Vector2(-60, -50), p + Vector2(60, -50), p + Vector2(60, 50), p + Vector2(-60, 50)]
			if not walls.any(func(w: PackedVector2Array) -> bool: return not Geometry2D.intersect_polygons(w, room).is_empty()):
				return p
	return from


func edges() -> Array[SceneryEdge]:
	var out: Array[SceneryEdge] = []
	for n: Node in get_parent().find_children("*", "SceneryEdge"):
		out.append(n)
	return out


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.physical_keycode:
		KEY_N:
			go(at + 1)
		KEY_B:
			go(at - 1)
		KEY_L:
			names = not names
		KEY_G:
			for e: SceneryEdge in edges():
				e.seed = randi() % 100000


func _draw_hud() -> void:
	var mid: float = _hud.size.x / 2.0
	var show: float = 1.0 if names else clampf(TITLE_TIME - _since, 0.0, 1.0)
	if show > 0.0:
		DungeonRoom.label(_hud, kits[at].name, Vector2(mid, 52.0), 32, Color(CREAM, show))
	DungeonRoom.label(_hud, "%d / %d    N  next    B  back    L  names    G  grow them another way" % [at + 1, kit_ids.size()], Vector2(mid, _hud.size.y - 18.0), 15, Color(CREAM, 0.75))
	if not names:
		return
	var view: Rect2 = Rect2(Vector2.ZERO, _hud.size)
	var taken: Array[Rect2] = []
	for e: SceneryEdge in edges():
		if e.is_far():
			continue
		for b: SceneryBit in e.bits:
			var to: Transform2D = b.get_global_transform_with_canvas()
			var p: Vector2 = to * b.box().get_center()
			var r: Rect2 = Rect2(p - Vector2(44, 9), Vector2(88, 15))
			if not view.has_point(p) or taken.any(func(q: Rect2) -> bool: return q.intersects(r)):
				continue
			taken.append(r)
			DungeonRoom.label(_hud, b.def.resource_path.get_file().get_basename(), p, 13, CREAM)
