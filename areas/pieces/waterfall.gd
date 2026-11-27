@tool
class_name Waterfall
extends Node2D
## A waterfall (plans/waterfall.md): flat colour, cel shaded. The piece's position is the middle of
## the lip; the sheet leaves it `width` wide, arcs `lip_push` px out (+x; flip the piece with a
## negative x scale to fall the other way) in a short curve, then falls straight, `spread` px wider
## by the bottom. It ends at the water or terrain under it (with `find_bottom`), else `length` px
## down. Drawn as one strip with fx/fall.gdshader in its own space (it doesn't swim when the camera
## moves) and lit with its layer's look (Area.track_look) unless the look glows. Shows in the editor
## (ending at water there; terrain is found in play).
## Where it lands (WF2): its look's foam, mist and spray effects loop at the bottom (and a landing
## splash on terrain); on water, a foam band of flat patches spreads out on the surface and the water
## gets drawn-only ripples there (Water.stir: the springs are never pushed, so it stays calm).

const SHADER: Shader = preload("res://fx/fall.gdshader")
const SHADER_REFRACT: Shader = preload("res://fx/fall_refract.gdshader")
const WATER_LOOK: FallDef = preload("res://content/falls/water.tres")
## How far below it to look for water or terrain (px).
const FIND_RANGE: float = 3000.0
## The sheet runs this far under the water's surface, so its end hides under the water.
const SINK: float = 10.0
## The arc's drop: this many times lip_push, plus ARC_MIN.
const ARC_DROP_K: float = 2.5
const ARC_MIN: float = 12.0
const ARC_ROWS: int = 8
## Rows below the arc are about this far apart (px).
const ROW_STEP: float = 40.0

@export_range(2, 2000, 1, "suffix:px") var width: float = 60.0:
	set(v):
		width = v
		_reshape()
## How far it falls when nothing is found under it (or `find_bottom` is off).
@export_range(10, 4000, 1, "suffix:px") var length: float = 300.0:
	set(v):
		length = v
		_reshape()
## Ends at the water or terrain under it (water in the editor too; terrain once playing).
@export var find_bottom: bool = true:
	set(v):
		find_bottom = v
		_reshape()
## How much wider it is at the bottom (px).
@export_range(0, 1000, 1, "suffix:px") var spread: float = 20.0:
	set(v):
		spread = v
		_reshape()
## How far it arcs out from the lip before falling straight (px).
@export_range(0, 400, 1, "suffix:px") var lip_push: float = 18.0:
	set(v):
		lip_push = v
		_reshape()
## Its look: content/falls/water.tres (the default), lava later.
@export var look: FallDef:
	set(v):
		if look != null and look.changed.is_connected(_restyle):
			look.changed.disconnect(_restyle)
		look = v
		if look != null:
			look.changed.connect(_restyle)
		_restyle()

var _sheet: Node2D
var _mat: ShaderMaterial
var _area: Area
var _t: float = 0.0
## How far it falls as drawn (length, or to what's under it), and what it ends on.
var fall_length: float = 300.0
var lands_in: Water
var _ground_y: float = NAN  ## global y of the terrain under it (NAN: none found yet)
## The bottom (playing only): slot ("foam", "mist", "spray", "landing") → AmbientEffect.
var bottom: Dictionary = {}
var patches: Array[Dictionary] = []  ## the foam band on the water
var _band: Node2D
var _band_mat: ShaderMaterial
var _band_acc: float = 0.0
var _band_side: float = 1.0
var _stir_water: Water
var _stir_id: int = 0
var _built: bool = false
## Most foam band patches at once.
const MAX_PATCHES: int = 48
## The bottom's effects (and their rates) are for a fall this wide; wider ones get more.
const BOTTOM_WIDTH: float = 60.0
## Most particles each bottom effect keeps at once (for a BOTTOM_WIDTH fall; wider: more).
const BOTTOM_CAPS: Dictionary = { "foam": 80, "mist": 24, "spray": 40, "landing": 40 }


func _ready() -> void:
	_mat = ShaderMaterial.new()
	# The sheet is an internal child (never saved; the area's light leaves it alone, so it keeps
	# its own shader).
	_sheet = Node2D.new()
	_sheet.material = _mat
	_sheet.draw.connect(_draw_sheet)
	add_child(_sheet, false, INTERNAL_MODE_FRONT)
	_restyle()
	if Engine.is_editor_hint():
		set_physics_process(false)
		set_notify_transform(true)
		return
	_area = Area.current(self)
	if _area != null:
		_area.track_look(_mat, self)


func _exit_tree() -> void:
	if _area != null and _mat != null:
		_area.untrack_look(_mat)
	_clear_bottom()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_reshape()


func L() -> FallDef:
	return look if look != null else WATER_LOOK


func _process(delta: float) -> void:
	_t += delta
	_mat.set_shader_parameter(&"time", _t)
	if _band != null:
		_step_band(delta)


func _physics_process(_delta: float) -> void:
	# Terrain is found once the physics space is ready (the first physics frame).
	set_physics_process(false)
	if find_bottom:
		_ground_y = _find_ground()
		_reshape()
	_build_bottom()


## What it lands on: "water", "ground" or "" (nothing found: it ends in the air).
func lands() -> String:
	if lands_in != null:
		return "water"
	if find_bottom and not is_nan(_ground_y) and not is_nan(fall_to(global_position.y, NAN, _ground_y, NAN)):
		return "ground"
	return ""


## Where the bottom's effects sit (own space): at the water's surface or the ground under the end.
func bottom_point() -> Vector2:
	return Vector2(lip_push, fall_length - (SINK if lands_in != null else 0.0))


## The sheet's width at the bottom (px).
func bottom_width() -> float:
	return half_width(fall_length, width, spread, fall_length) * 2.0


func _clear_bottom() -> void:
	for ae: Node in bottom.values():
		if is_instance_valid(ae):
			ae.queue_free()
	bottom.clear()
	if is_instance_valid(_stir_water):
		_stir_water.unstir(_stir_id)
	_stir_water = null
	if _band != null:
		if _area != null and _band_mat != null:
			_area.untrack_look(_band_mat)
		_band.queue_free()
		_band = null
	patches.clear()


## Starts the bottom's effects for where it lands (again, when the look changes).
func _build_bottom() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	_clear_bottom()
	_built = true
	var l: FallDef = L()
	var where: String = lands()
	var bw: float = bottom_width()
	var at: Vector2 = bottom_point()
	var effects: Dictionary = l.bottom_effects(where)
	for slot: String in effects:
		var ae: AmbientEffect = AmbientEffect.new()
		ae.name = "Bottom_" + slot
		ae.effect = FallDef.fit_effect(effects[slot], bw)
		ae.position = at
		ae.rate_scale = maxf(bw / BOTTOM_WIDTH, 0.3)
		ae.margin = 200.0 + bw
		ae.cap = int(BOTTOM_CAPS.get(slot, 60) * maxf(bw / BOTTOM_WIDTH, 1.0))
		if slot == "mist":
			ae.modulate.a = l.mist_alpha
		if slot != "spray":  # (spray falls back behind the water and is gone)
			_over_water(ae)
		add_child(ae, false, INTERNAL_MODE_BACK)
		bottom[slot] = ae
	if where == "water":
		_stir_water = lands_in
		_stir_id = lands_in.stir(to_global(at).x, bw * 2.5, l.stir)
		_band = Node2D.new()
		_band.name = "FoamBand"
		_over_water(_band)
		if l.takes_light() and _area != null:
			_band_mat = ShaderMaterial.new()
			_band_mat.shader = load("res://fx/depth.gdshader")
			_band.material = _band_mat
			_area.track_look(_band_mat, self)
		_band.draw.connect(_draw_band)
		add_child(_band, false, INTERNAL_MODE_BACK)


## Draws `n` over the water it lands in.
func _over_water(n: CanvasItem) -> void:
	if lands_in == null:
		return
	n.z_as_relative = lands_in.z_as_relative
	n.z_index = lands_in.z_index + 1


func _step_band(delta: float) -> void:
	var l: FallDef = L()
	var bw: float = bottom_width()
	_band_acc += l.band_rate * bw / 100.0 * delta
	while _band_acc >= 1.0:
		_band_acc -= 1.0
		_band_side = -_band_side
		if patches.size() < MAX_PATCHES:
			patches.append(FallDef.new_patch(_band_side, l.band_speed * randf_range(0.6, 1.2), l.band_life * randf_range(0.7, 1.2),
				l.band_size * randf_range(0.6, 1.3), bw * 0.5 * randf_range(0.3, 1.0)))
	patches = patches.filter(func(p: Dictionary) -> bool: return FallDef.step_patch(p, delta))
	_band.queue_redraw()


## The foam band: flat ellipses riding the water's surface.
func _draw_band() -> void:
	if not is_instance_valid(lands_in):
		return
	var at: Vector2 = bottom_point()
	var c: Color = L().foam
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(10)
	for p: Dictionary in patches:
		var r: float = FallDef.patch_size(p)
		if r < 0.5:
			continue
		var gx: float = to_global(Vector2(at.x + p.x, at.y)).x
		var sy: float = lands_in.surface_global(gx)
		if is_nan(sy):
			continue
		var centre: Vector2 = to_local(Vector2(gx, sy))
		for i: int in 10:
			var a: float = TAU * i / 10.0
			pts[i] = centre + Vector2(cos(a) * r, sin(a) * r * 0.35)
		_band.draw_colored_polygon(pts, c)


## The sheet's centre line's x offset `y` px below the lip: starts moving out (level), ends
## `push` px out and falling straight at `drop`, straight below that. 0 when push is 0.
static func arc_x(y: float, push: float, drop: float) -> float:
	if push == 0.0 or drop <= 0.0:
		return 0.0
	var u: float = clampf(y / drop, 0.0, 1.0)
	return push * (2.0 * sqrt(u) - u)


## How far the arc drops for a lip_push.
static func arc_drop(push: float) -> float:
	return absf(push) * ARC_DROP_K + ARC_MIN


## Half the sheet's width `y` px below the lip (no wobble): `w` at the lip, `spread` wider at `len`.
static func half_width(y: float, w: float, spread_px: float, len: float) -> float:
	return w * 0.5 + spread_px * 0.5 * clampf(y / maxf(len, 1.0), 0.0, 1.0)


## How far it falls from global lip_y: to the nearest of the water's surface and the ground below it
## (global y's; NAN: not there), else `fallback`.
static func fall_to(lip_y: float, water_y: float, ground_y: float, fallback: float) -> float:
	var best: float = INF
	for y: float in [water_y, ground_y]:
		if not is_nan(y) and y > lip_y and y - lip_y < best:
			best = y - lip_y
	return best if best < INF else fallback


## The water under global x below global lip_y, or null.
func water_under(gx: float, lip_y: float) -> Water:
	if not is_inside_tree():
		return null
	var best: Water = null
	var best_y: float = INF
	for n: Node in get_tree().get_nodes_in_group(Water.GROUP):
		var w: Water = n as Water
		if w == null or not w.spans(gx):
			continue
		var s: float = w.surface_global(gx)
		if s > lip_y and s - lip_y < FIND_RANGE and s < best_y:
			best = w
			best_y = s
	return best


func _bottom_x_global() -> Vector2:
	return global_transform * Vector2(lip_push, 0.0)


func _find_ground() -> float:
	var from: Vector2 = global_transform * Vector2(lip_push, arc_drop(lip_push) * 0.5)
	var q: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, FIND_RANGE))
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector2).y if not hit.is_empty() else NAN


## Works out how far it falls and redraws.
func _reshape() -> void:
	if not is_node_ready():
		return
	lands_in = null
	var lip_y: float = global_position.y
	var water_y: float = NAN
	var scale_y: float = maxf(absf(global_scale.y), 0.0001)
	if find_bottom:
		var bx: float = _bottom_x_global().x
		var w: Water = water_under(bx, lip_y)
		if w != null:
			water_y = w.surface_global(bx)
		var to: float = fall_to(lip_y, water_y, _ground_y, NAN)
		if is_nan(to):
			fall_length = length
		else:
			fall_length = to / scale_y
			if w != null and is_equal_approx(to, water_y - lip_y):
				lands_in = w
				fall_length += SINK
	else:
		fall_length = length
	_mat.set_shader_parameter(&"width", width)
	_mat.set_shader_parameter(&"spread", spread)
	_mat.set_shader_parameter(&"fall_length", fall_length)
	_sheet.queue_redraw()


func _restyle() -> void:
	if _mat == null:
		return
	var l: FallDef = L()
	_mat.shader = SHADER_REFRACT if l.refract > 0.0 else SHADER
	l.apply(_mat)
	_reshape()
	if _built:
		_build_bottom()


func _draw_sheet() -> void:
	var l: FallDef = L()
	var pad: float = l.edge_wobble + l.edge_foam * 0.5 + 2.0  # (the ragged silhouette reaches past the side)
	var drop: float = arc_drop(lip_push)
	var end: float = fall_length + 8.0  # (the ragged bottom reaches a little past it)
	var ys: PackedFloat32Array = PackedFloat32Array()
	for i: int in ARC_ROWS + 1:
		var y: float = minf(drop * float(i) / ARC_ROWS, end)
		if ys.is_empty() or y > ys[ys.size() - 1]:
			ys.append(y)
	var rest: int = ceili(maxf(end - drop, 0.0) / ROW_STEP)
	for i: int in rest:
		ys.append(drop + (end - drop) * float(i + 1) / rest)
	var n: int = ys.size()
	if n < 2:
		return
	var pts: PackedVector2Array = PackedVector2Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var cols: PackedColorArray = PackedColorArray()
	pts.resize(n * 2)
	uvs.resize(n * 2)
	cols.resize(n * 2)
	cols.fill(Color.WHITE)
	for i: int in n:
		var y: float = ys[i]
		var c: float = arc_x(y, lip_push, drop)
		var h: float = half_width(y, width, spread, fall_length) + pad
		pts[i * 2] = Vector2(c - h, y)
		pts[i * 2 + 1] = Vector2(c + h, y)
		uvs[i * 2] = Vector2(-h, y)
		uvs[i * 2 + 1] = Vector2(h, y)
	var idx: PackedInt32Array = PackedInt32Array()
	idx.resize((n - 1) * 6)
	for i: int in n - 1:
		var a: int = i * 2
		idx[i * 6] = a
		idx[i * 6 + 1] = a + 1
		idx[i * 6 + 2] = a + 2
		idx[i * 6 + 3] = a + 1
		idx[i * 6 + 4] = a + 3
		idx[i * 6 + 5] = a + 2
	RenderingServer.canvas_item_add_triangle_array(_sheet.get_canvas_item(), idx, pts, cols, uvs)
