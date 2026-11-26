@tool
class_name TerrainPiece
extends StaticBody2D
## A terrain object (a rock, a ruin, a bone) as one scene: an optional `Back` sprite drawn behind
## the player, a solid `Base` you bump into, an optional `Front` sprite drawn over the player
## (and over shots, fx and enemies), and the collision. Place, move and duplicate it as one thing.
##
## How to make one: right-click `areas/pieces/terrain_piece.tscn` > New Inherited Scene, save it
## in `areas/terrain/`, drop art into the parts you need (delete or leave empty the others), press
## **Trace collision** for a first shape round `Base` and adjust its points by hand, then set
## `base_over` and `occlude` if needed. While the piece is selected in the editor, each part shows
## an outline and its name (Back blue, Base green, Front orange).
##
## Draw order is relative z inside the piece, so it works on whichever layer it sits in. Keep
## solid pieces on a depth-0 layer: scaled layers move the drawing but not the body.

## (The modes live on Occluder; this name stays for old code.)
const Occlude = Occluder.Mode

## z offsets relative to the piece's layer. On the play layer (z -60): Back -70 (over the play
## layer's other shapes, under the -100 layer at -199), Base -60 (behind the player at 0),
## Front +60 (over the player, shots, fx and enemies at -1..+1, under the first front layer at 200).
const BACK: int = -10
const BASE: int = 0
const FRONT: int = 120

const PARTS: Array[StringName] = [&"Back", &"Base", &"Front"]

## Draw `Base` over the player instead of behind (for art whose painted edges hang past its
## collision, such as overhangs).
@export var base_over: bool = false:
	set(v):
		base_over = v
		if is_node_ready():
			_apply()

## How the parts that hide characters (`Front`, and `Base` when `base_over`) show them behind
## (Occluder: OUTLINE, HALFTONE, BOTH, FADE). Leave `NONE` for see-through art (vines, lattices);
## `FADE` is for things that hide on entry. In game, anything but NONE adds an Occluder.
@export var occlude: Occluder.Mode = Occluder.Mode.NONE
## Radius of the halftone cut-out, in screen pixels (used by `HALFTONE` and `BOTH`).
@export var occlude_radius: float = 120.0

@export_group("Trace collision")
## Replace the `CollisionPolygon2D` with a shape traced from `Base`'s opaque pixels (undoable).
@export_tool_button("Trace collision from Base", "CollisionPolygon2D") var trace_button: Callable = trace_collision
## Pixels with more alpha than this count as solid.
@export_range(0.01, 1.0, 0.01) var trace_alpha: float = 0.5
## Grow the traced shape by this many texture pixels.
@export_range(0, 32) var trace_grow: int = 2
## Simplify: points may move this many texture pixels (more = fewer points).
@export_range(0.5, 32.0, 0.5) var trace_detail: float = 6.0
@export_group("")

## Per-part hint colours in the editor.
const HINT_COLORS: Dictionary = { &"Back": Color(0.4, 0.7, 1.0), &"Base": Color(0.4, 1.0, 0.5), &"Front": Color(1.0, 0.65, 0.3) }

var _hint: _Hint
var _occluder: Occluder
var _selected: bool = false


## The largest opaque outline of `img`, in image pixels: alpha over `alpha` counts, grown by `grow`
## pixels, simplified by `detail`. Empty when nothing is opaque.
static func trace(img: Image, alpha: float = 0.5, grow: int = 2, detail: float = 6.0) -> PackedVector2Array:
	var best: PackedVector2Array = PackedVector2Array()
	var best_area: float = 0.0
	for poly: PackedVector2Array in HostOutline.trace(img, grow, detail, alpha):
		var a: float = absf(_area(poly))
		if a > best_area:
			best_area = a
			best = poly
	return best


static func _area(poly: PackedVector2Array) -> float:
	var s: float = 0.0
	for i: int in poly.size():
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % poly.size()]
		s += p.x * q.y - q.x * p.y
	return s * 0.5


## Traces `Base` into the `CollisionPolygon2D` (with undo in the editor).
func trace_collision() -> void:
	var base: Sprite2D = get_node_or_null(^"Base") as Sprite2D
	var col: CollisionPolygon2D = get_node_or_null(^"CollisionPolygon2D") as CollisionPolygon2D
	if base == null or base.texture == null or col == null:
		push_warning("Trace collision: needs a Base with a texture and a CollisionPolygon2D.")
		return
	var src: Rect2 = base.region_rect if base.region_enabled else Rect2(Vector2.ZERO, base.texture.get_size())
	var img: Image = base.texture.get_image()
	if img == null:
		push_warning("Trace collision: Base's texture has no image data.")
		return
	if img.is_compressed():
		img.decompress()
	if base.region_enabled:
		img = img.get_region(Rect2i(src))
	var pts: PackedVector2Array = trace(img, trace_alpha, trace_grow, trace_detail)
	if pts.is_empty():
		push_warning("Trace collision: Base has no opaque pixels.")
		return
	# Image pixels → Base's local space (Sprite2D draws from its rect) → the polygon's local space.
	var to_col: Transform2D = col.transform.affine_inverse() * base.transform
	var origin: Vector2 = base.get_rect().position
	var out: PackedVector2Array = PackedVector2Array()
	var size: Vector2 = Vector2(img.get_size())
	for p: Vector2 in pts:
		var q: Vector2 = Vector2(size.x - p.x if base.flip_h else p.x, size.y - p.y if base.flip_v else p.y)
		out.append(to_col * (origin + q))
	var ur: Object = _undo_redo()
	if ur == null:
		col.polygon = out
		return
	ur.call(&"create_action", "Trace collision")
	ur.call(&"add_do_property", col, &"polygon", out)
	ur.call(&"add_undo_property", col, &"polygon", col.polygon)
	ur.call(&"commit_action")


## The editor's undo manager, or null in game. Looked up by name so the script also compiles in
## exported builds (EditorInterface doesn't exist there).
static func _editor() -> Object:
	if not Engine.is_editor_hint() or not Engine.has_singleton(&"EditorInterface"):
		return null
	return Engine.get_singleton(&"EditorInterface")


func _undo_redo() -> Object:
	var ei: Object = _editor()
	return ei.call(&"get_editor_undo_redo") if ei != null else null


func _is_selected() -> bool:
	var ei: Object = _editor()
	if ei == null:
		return false
	var sel: Object = ei.call(&"get_selection")
	for n: Node in sel.call(&"get_selected_nodes"):
		if n == self or (n.get_parent() == self and StringName(n.name) in PARTS):
			return true
	return false


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		set_process(false)
		return
	var s: bool = _is_selected()
	if s != _selected or s:
		_selected = s
		_hint.visible = s
		if s:
			_hint.queue_redraw()


## Outlines and names of the parts, drawn over everything while the piece is selected.
class _Hint extends Node2D:
	var piece: TerrainPiece

	func _draw() -> void:
		var font: Font = ThemeDB.fallback_font
		for p: StringName in TerrainPiece.PARTS:
			var s: Sprite2D = piece.get_node_or_null(NodePath(p)) as Sprite2D
			if s == null or s.texture == null:
				continue
			var c: Color = TerrainPiece.HINT_COLORS[p]
			var r: Rect2 = s.get_rect()
			var t: Transform2D = s.transform
			var pts: PackedVector2Array = [t * r.position, t * Vector2(r.end.x, r.position.y), t * r.end, t * Vector2(r.position.x, r.end.y)]
			pts.append(pts[0])
			draw_polyline(pts, c, 3.0)
			draw_string(font, pts[0] + Vector2(6, 26), String(p), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, c)


## The z offset for a part (`&"Back"`, `&"Base"` or `&"Front"`); 0 for anything else.
static func z_for(part: StringName, over: bool) -> int:
	match part:
		&"Back":
			return BACK
		&"Base":
			return FRONT if over else BASE
		&"Front":
			return FRONT
	return 0


func _ready() -> void:
	_apply()
	if Engine.is_editor_hint():
		_hint = _Hint.new()
		_hint.piece = self
		_hint.z_as_relative = false
		_hint.z_index = RenderingServer.CANVAS_ITEM_Z_MAX
		_hint.visible = false
		add_child(_hint, false, Node.INTERNAL_MODE_BACK)  # (no owner: never saved)
	else:
		set_process(false)
		if occlude != Occluder.Mode.NONE:
			_occluder = Occluder.new()
			_occluder.name = "Occluder"
			_occluder.mode = occlude
			_occluder.radius = occlude_radius
			_occluder.targets = occluding_parts()
			add_child(_occluder, false, Node.INTERNAL_MODE_BACK)  # (made in game, never saved)


func _apply() -> void:
	for p: StringName in PARTS:
		var n: CanvasItem = get_node_or_null(NodePath(p)) as CanvasItem
		if n != null:
			n.z_as_relative = true
			n.z_index = z_for(p, base_over)
	if _occluder != null:
		_occluder.targets = occluding_parts()
	update_configuration_warnings()


## The parts that draw over characters: `Front`, and `Base` when `base_over` (those with art).
func occluding_parts() -> Array[CanvasItem]:
	var out: Array[CanvasItem] = []
	for p: StringName in ([&"Front", &"Base"] if base_over else [&"Front"]):
		var s: Sprite2D = get_node_or_null(NodePath(p)) as Sprite2D
		if s != null and s.texture != null:
			out.append(s)
	return out


## The depth of the layer this piece sits in, or NAN when it isn't under one.
func layer_depth() -> float:
	var n: Node = get_parent()
	while n != null:
		if n is DepthLayer:
			return (n as DepthLayer).depth
		n = n.get_parent()
	return NAN


func _has_collision() -> bool:
	for c: Node in get_children():
		if c is CollisionPolygon2D and not (c as CollisionPolygon2D).polygon.is_empty():
			return true
		if c is CollisionShape2D and (c as CollisionShape2D).shape != null:
			return true
	return false


func _get_configuration_warnings() -> PackedStringArray:
	var w: PackedStringArray = []
	if get_node_or_null(^"Base") == null and get_node_or_null(^"Front") == null:
		w.append("No Base and no Front: there's nothing to see. Add a Base sprite (or a Front).")
	var d: float = layer_depth()
	if not is_nan(d) and d != 0.0 and _has_collision():
		w.append("Collision on a layer at depth %d: scaled layers move the drawing but not the body. Keep solid pieces on a depth-0 layer, or remove the collision." % int(d))
	return w
