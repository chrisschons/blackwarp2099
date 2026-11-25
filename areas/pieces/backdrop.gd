@tool
class_name Backdrop
extends CanvasLayer
## A room's sky: its background colour, and a big picture behind everything that barely moves
## (port of draw.js drawBackdrop). The picture covers the screen with `scroll` to spare and pans
## across that spare as the camera crosses the room.
## Named by depth like a layer (`-1000 sky`, `-700 sky`); without a number it counts as -1000. The
## area's atmosphere tints the sky colour and the picture alike, as for any layer at that depth.

## The name new areas give it.
const NAME: String = "-1000 sky"
## The depth when the name has no number.
const DEFAULT_DEPTH: float = -1000.0

@export var color: Color = Color("#05040a"):
	set(v):
		color = v
		_paint()
@export var texture: Texture2D:
	set(v):
		texture = v
		if _pic != null:
			_pic.texture = v
## How much spare picture there is to pan across (0.2: 20%).
@export_range(0, 2, 0.05) var scroll: float = 0.2

var _fill: TextureRect  ## the sky: a vertical gradient (one colour when the air sets no sky)
var _grad: Gradient
var _sky: Array[Color] = []  ## [top, middle, horizon] from the area's air; empty: `color`
var _pic: Sprite2D
var _mat: ShaderMaterial

## The depth, from the name (DEFAULT_DEPTH without a number).
var depth: float:
	get:
		return depth_from_name(String(name))


## A backdrop's depth for a name: its number, else DEFAULT_DEPTH (`0 sky` is the play layer: 0).
static func depth_from_name(n: String) -> float:
	return DepthLayer.depth_from_name(n) if DepthLayer.has_depth_name(n) else DEFAULT_DEPTH


func _enter_tree() -> void:
	if Engine.is_editor_hint() and not renamed.is_connected(_on_renamed):
		renamed.connect(_on_renamed)


## In the editor: a new name is a new depth, so the area re-tints.
func _on_renamed() -> void:
	var a: Area = Area.current(self)
	if a != null:
		a.queue_air()


func _ready() -> void:
	layer = -10
	_build()
	tint(_mat)


## Draws the sky colour and the picture with `m` (null: as drawn).
func tint(m: ShaderMaterial) -> void:
	_mat = m
	_build()
	_fill.material = m
	_pic.material = m


## The sky from top to bottom of the screen (the area's AtmosphereDef.sky); empty: `color`.
func set_sky(colors: Array[Color]) -> void:
	_sky = colors
	_paint()


## The three colours the sky shows now: top, middle, horizon.
func sky_colors() -> Array[Color]:
	if _sky.size() == 3:
		return _sky
	var all: Array[Color] = [color, color, color]
	return all


func _paint() -> void:
	if _grad == null:
		return
	var c: Array[Color] = sky_colors()
	_grad.colors = PackedColorArray([c[0], c[1], c[2]])


func _build() -> void:
	if _fill != null:
		return
	_grad = Gradient.new()
	_grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = _grad
	tex.width = 4
	tex.height = 256
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	_paint()
	_fill = TextureRect.new()
	_fill.texture = tex
	_fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fill.stretch_mode = TextureRect.STRETCH_SCALE
	_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fill, false, INTERNAL_MODE_FRONT)
	_pic = Sprite2D.new()
	_pic.centered = false
	_pic.texture = texture
	add_child(_pic, false, INTERNAL_MODE_FRONT)


func _process(_delta: float) -> void:
	_pic.visible = texture != null
	if texture == null:
		return
	var vp: Vector2 = _screen()
	var spare: float = 1.0 + scroll
	var ts: Vector2 = texture.get_size()
	var k: float = maxf(vp.x * spare / ts.x, vp.y * spare / ts.y)
	var size: Vector2 = ts * k
	var f: Vector2 = Vector2(0.5, 0.5)
	var room: Area = get_parent() as Area
	if room != null and not Engine.is_editor_hint():  # the editor: as if the camera were at the centre
		var view: Rect2 = room.view_rect()
		if room.size.x > view.size.x:
			f.x = clampf(view.position.x / (room.size.x - view.size.x), 0.0, 1.0)
		if room.size.y > view.size.y:
			f.y = clampf(view.position.y / (room.size.y - view.size.y), 0.0, 1.0)
	_pic.scale = Vector2(k, k)
	_pic.position = -(size - vp) * f


## The screen it covers: the game's viewport; in the editor, the project's base size (where the
## editor draws a CanvasLayer, the same rectangle the sky colour fills there).
func _screen() -> Vector2:
	if Engine.is_editor_hint():
		return Vector2(ProjectSettings.get_setting("display/window/size/viewport_width"),
			ProjectSettings.get_setting("display/window/size/viewport_height"))
	return get_viewport().get_visible_rect().size
