class_name TalkBox
extends Control
## The talk screen: a halftone backdrop over the whole screen, the NPC's drawing on it (placed by
## their portrait_align, full screen height × portrait_scale, aspect kept), and a full-width
## semi-transparent bar along the bottom with their name and one line, centred. On open the
## drawing fades in and settles from 1.08× to 1× round its anchor (bottom centre / left / right).
## advance() shows the next line (past the last, it closes). Areas opens it, feeds it
## confirm / Use (advance) and back (close), and holds the world still while it's open.

signal closed

const INK: Color = Color("#0b0a12")
const CREAM: Color = Color("#ece4d0")
const HINT: Color = Color("#9a92ae")
const BACKDROP_SHADER: Shader = preload("res://fx/halftone_gradient.gdshader")
const OPEN_TIME: float = 0.35
const OPEN_SCALE: float = 1.08
const LINE_SIZE: int = 26
const NAME_SIZE: int = 18
const HINT_SIZE: int = 20
const PAD: float = 28.0  ## top and bottom padding inside the bar
const GAP: float = 10.0  ## between the name and the line
const TEXT_W_MAX: float = 1000.0  ## the line wraps at this (or the screen less margins)

@export var backdrop_top: Color = Color("#15121f"):
	set(v):
		backdrop_top = v
		_apply_backdrop()
@export var backdrop_bottom: Color = Color("#2b1a2c"):
	set(v):
		backdrop_bottom = v
		_apply_backdrop()
@export var backdrop_dots: Color = INK:
	set(v):
		backdrop_dots = v
		_apply_backdrop()
@export_range(4.0, 80.0, 0.5) var backdrop_dot_size: float = 12.0:
	set(v):
		backdrop_dot_size = v
		_apply_backdrop()
@export_range(0.0, 1.0, 0.01) var bar_alpha: float = 0.7

var who: Dictionary = {}
var line: int = 0
var npc_side: StringName = &"right"  ## (kept for Areas; the layout no longer uses it)
var _t: float = 0.0  ## seconds since opening

var _backdrop: ColorRect
var _portrait: TextureRect
var _bar: Control


func _init() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = BACKDROP_SHADER
	_backdrop.material = mat
	add_child(_backdrop)
	_portrait = TextureRect.new()
	_portrait.name = "Portrait"
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_SCALE
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_portrait)
	_bar = Control.new()
	_bar.name = "Bar"
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	_apply_backdrop()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func is_open() -> bool:
	return not who.is_empty()


## who: { name, color, lines, portrait, portrait_align, portrait_scale }. side: where they stand
## ("left" or "right" of you).
func start(talker: Dictionary, side: StringName) -> void:
	who = talker
	line = 0
	npc_side = side
	_t = 0.0
	_portrait.texture = talker.get("portrait") as Texture2D
	_portrait.visible = _portrait.texture != null
	visible = true
	Sfx.play(&"talk")
	_layout()


func advance() -> void:
	line += 1
	if line >= (who.lines as PackedStringArray).size():
		close()
	else:
		Sfx.play(&"talk")
	_bar.queue_redraw()


func close() -> void:
	who = {}
	_portrait.texture = null
	visible = false
	closed.emit()


func _process(delta: float) -> void:
	if not is_open():
		return
	step(delta)


## Moves the open animation on by delta seconds and lays everything out.
func step(delta: float) -> void:
	_t = minf(OPEN_TIME, _t + delta)
	_layout()


## Where the drawing goes at full size: height is view height × scale, aspect kept.
## align: "center" (centred), "bottom_left" or "bottom_right" (on that corner); bottom on the
## screen bottom in each case.
static func portrait_rect(tex_size: Vector2, view: Vector2, align: String, scale: float = 1.0) -> Rect2:
	var h: float = view.y * scale
	var w: float = h * tex_size.x / maxf(1.0, tex_size.y)
	var x: float
	match align:
		"bottom_left":
			x = 0.0
		"bottom_right":
			x = view.x - w
		_:
			x = (view.x - w) / 2.0
	return Rect2(x, view.y - h, w, h)


## The point the open scale grows round, relative to the portrait rect: its bottom centre,
## bottom left or bottom right.
static func portrait_pivot(rect_size: Vector2, align: String) -> Vector2:
	match align:
		"bottom_left":
			return Vector2(0.0, rect_size.y)
		"bottom_right":
			return Vector2(rect_size.x, rect_size.y)
	return Vector2(rect_size.x / 2.0, rect_size.y)


## The open animation at t seconds: { scale, alpha }. Eased out (cubic), done at OPEN_TIME.
static func open_look(t: float) -> Dictionary:
	var k: float = clampf(t / OPEN_TIME, 0.0, 1.0)
	var e: float = 1.0 - pow(1.0 - k, 3.0)
	return { "scale": lerpf(OPEN_SCALE, 1.0, e), "alpha": e }


func portrait_scale_now() -> float:
	return _portrait.scale.x


func alpha_now() -> float:
	return modulate.a


func portrait_rect_now() -> Rect2:
	return Rect2(_portrait.position, _portrait.size)


func _layout() -> void:
	var look: Dictionary = open_look(_t)
	modulate.a = look.alpha  # the backdrop, drawing and bar fade in together
	var tex: Texture2D = _portrait.texture
	if tex != null:
		var align: String = String(who.get("portrait_align", "center"))
		var r: Rect2 = portrait_rect(tex.get_size(), size, align, float(who.get("portrait_scale", 1.0)))
		_portrait.position = r.position
		_portrait.size = r.size
		_portrait.pivot_offset = portrait_pivot(r.size, align)
		_portrait.scale = Vector2.ONE * float(look.scale)
	_bar.queue_redraw()


func _apply_backdrop() -> void:
	if _backdrop == null:
		return
	var mat: ShaderMaterial = _backdrop.material as ShaderMaterial
	mat.set_shader_parameter(&"screen_space", true)
	mat.set_shader_parameter(&"top_color", backdrop_top)
	mat.set_shader_parameter(&"bottom_color", backdrop_bottom)
	mat.set_shader_parameter(&"dot_color", backdrop_dots)
	mat.set_shader_parameter(&"size", backdrop_dot_size)
	mat.set_shader_parameter(&"dot_min", 0.05)
	mat.set_shader_parameter(&"dot_max", 0.55)
	mat.set_shader_parameter(&"from", 0.0)
	mat.set_shader_parameter(&"to", 1.0)


func _draw_bar() -> void:
	if not is_open():
		return
	var vp: Vector2 = size
	var font: Font = ThemeDB.fallback_font
	var text_w: float = minf(TEXT_W_MAX, vp.x - 2.0 * 48.0)
	var x0: float = (vp.x - text_w) / 2.0
	var text: String = (who.lines as PackedStringArray)[line]
	var lines_h: float = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, text_w, LINE_SIZE).y
	var name_h: float = font.get_height(NAME_SIZE)
	var h: float = PAD + name_h + GAP + lines_h + PAD
	var top: float = vp.y - h
	_bar.draw_rect(Rect2(0.0, top, vp.x, h), Color(0, 0, 0, bar_alpha))
	var y: float = top + PAD + font.get_ascent(NAME_SIZE)
	_bar.draw_string(font, Vector2(x0, y), String(who.name).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, text_w,
		NAME_SIZE, who.get("color", CREAM) as Color)
	y = top + PAD + name_h + GAP + font.get_ascent(LINE_SIZE)
	_bar.draw_multiline_string(font, Vector2(x0, y), text, HORIZONTAL_ALIGNMENT_CENTER, text_w, LINE_SIZE, -1,
		CREAM)
	_bar.draw_string(font, Vector2(x0, vp.y - PAD * 0.6), "▸", HORIZONTAL_ALIGNMENT_RIGHT, text_w + 24.0,
		HINT_SIZE, HINT)
