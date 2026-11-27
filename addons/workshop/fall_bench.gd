@tool
extends "res://addons/workshop/workspace.gd"
## The Falls bench: the open FallDef on a real Waterfall piece (the same code as in the areas) over a
## backdrop, so a see-through fall can be judged against something. The look's settings are in the
## inspector beside this; every edit there shows here at once (and on falls in open scenes: an edit
## sends the look's `changed`, which Waterfall restyles on). The sliders are the piece's shape
## (width, length, spread, lip push) and the view's zoom; they're bench settings, not saved in the look.
## Not here (play only): the bottom's foam/mist/spray particles, the gap a body cuts, the light.

const ART: String = "res://img/backdrops/art8.png"
const BACKDROPS: PackedStringArray = ["Light sky", "Dark sky", "Rail's art", "Checker"]
const SKIES: Array[Color] = [Color("#d9dbe0"), Color("#15131c")]
const CHECK_A: Color = Color("#8a8494")
const CHECK_B: Color = Color("#5d5868")
const CHECK: float = 16.0

var _def: FallDef
var _box: Control
var _sky: ColorRect
var _art: TextureRect
var _check: Control
var _vp: SubViewport
var _root: Node2D
var _fall: Waterfall
var _back: OptionButton
var _far: CheckBox
var _readout: Label
var _sliders: Dictionary = {}  ## key → HSlider


func _ready() -> void:
	super()
	_def = load(path) as FallDef if ResourceLoader.exists(path) else null
	if _def == null or view == null:
		return
	_build()
	if view.has_signal(&"edited") and not view.is_connected(&"edited", _on_edited):
		view.connect(&"edited", _on_edited)


func _exit_tree() -> void:
	if view != null and view.has_signal(&"edited") and view.is_connected(&"edited", _on_edited):
		view.disconnect(&"edited", _on_edited)


## An inspector edit: the look tells everything using it (this fall, and falls in open scenes).
func _on_edited() -> void:
	if _def != null:
		_def.emit_changed()


func _opt(key: String, default: Variant) -> Variant:
	return (view.get(&"bench") as Dictionary).get(key, default)


func _put(key: String, value: Variant) -> void:
	(view.get(&"bench") as Dictionary)[key] = value
	view.call(&"save_bench")


func fill_toolbar(bar: HBoxContainer) -> void:
	_back = OptionButton.new()
	for b: String in BACKDROPS:
		_back.add_item(b)
	_back.tooltip_text = "What the fall is in front of (the base is see-through)"
	_back.selected = clampi(int(_opt("fall_backdrop", 2)), 0, BACKDROPS.size() - 1)
	_back.item_selected.connect(_on_backdrop)
	bar.add_child(_back)
	_far = CheckBox.new()
	_far.text = "Far"
	_far.tooltip_text = "Draw it as a far fall (shader only, its mist in the shader)"
	_far.button_pressed = bool(_opt("fall_far", false))
	_far.toggled.connect(_on_far)
	bar.add_child(_far)
	_button(bar, "Restart", "", _rebuild_fall, "Start the fall over (its clock from 0)")
	super(bar)
	_show_backdrop()
	_shape()


func _on_backdrop(i: int) -> void:
	_put("fall_backdrop", i)
	_show_backdrop()


func _on_far(on: bool) -> void:
	_put("fall_far", on)
	_shape()


func _on_slider(v: float, key: String) -> void:
	_put(key, v)
	_shape()


# ---------------- layout ----------------

func _build() -> void:
	var row: HBoxContainer = _row()
	_slider(row, "Width", "fall_width", 4.0, 400.0, 1.0, 46.0, "At the lip (px). Rail's fall is 46.")
	_slider(row, "Length", "fall_length", 40.0, 1200.0, 1.0, 225.0, "How far it falls (px). Rail's is ~225.")
	var row2: HBoxContainer = _row()
	_slider(row2, "Spread", "fall_spread", 0.0, 300.0, 1.0, 20.0, "Wider by this at the bottom (px)")
	_slider(row2, "Lip push", "fall_lip_push", 0.0, 120.0, 1.0, 18.0, "How far it arcs out before falling straight (px)")
	_slider(row2, "Zoom", "fall_zoom", 0.5, 4.0, 0.25, 2.0, "View zoom (the fall's own size doesn't change)")

	_box = Control.new()
	_box.custom_minimum_size = Vector2(0, 380)
	_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.clip_contents = true
	_box.resized.connect(_shape)
	add_child(_box)
	_sky = ColorRect.new()
	_sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_sky)
	_art = TextureRect.new()
	_art.texture = load(ART) as Texture2D if ResourceLoader.exists(ART) else null
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_art)
	_check = Control.new()
	_check.set_anchors_preset(Control.PRESET_FULL_RECT)
	_check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_check.draw.connect(_draw_check)
	_box.add_child(_check)

	var holder: SubViewportContainer = SubViewportContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(holder)
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	holder.add_child(_vp)
	_root = Node2D.new()
	_vp.add_child(_root)
	_rebuild_fall()

	_readout = _label("")
	_readout.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_readout)


func _rebuild_fall() -> void:
	if _root == null:
		return
	if _fall != null:
		_fall.queue_free()
	_fall = Waterfall.new()
	_fall.find_bottom = false
	_fall.detail = Waterfall.Detail.FULL
	_fall.look = _def
	_root.add_child(_fall)
	_shape()


func _row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	add_child(row)
	return row


func _slider(row: HBoxContainer, text: String, key: String, lo: float, hi: float, step: float, default: float,
		tip: String) -> void:
	row.add_child(_label(text))
	var s: HSlider = HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(_opt(key, default))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.tooltip_text = tip
	s.value_changed.connect(_on_slider.bind(key))
	row.add_child(s)
	_sliders[key] = s


func _label(text: String) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.modulate = DIM
	return l


func _value(key: String) -> float:
	return (_sliders[key] as HSlider).value


# ---------------- the fall ----------------

func _show_backdrop() -> void:
	if _box == null or _back == null:
		return
	var b: int = _back.selected
	_sky.color = SKIES[clampi(b, 0, 1)]
	_art.visible = b == 2 and _art.texture != null
	_check.visible = b == 3
	_check.queue_redraw()


func _draw_check() -> void:
	var s: Vector2 = _check.size
	_check.draw_rect(Rect2(Vector2.ZERO, s), CHECK_B)
	for iy: int in ceili(s.y / CHECK):
		for ix: int in ceili(s.x / CHECK):
			if (ix + iy) % 2 == 0:
				_check.draw_rect(Rect2(ix * CHECK, iy * CHECK, CHECK, CHECK), CHECK_A)


## The piece's shape from the sliders, and the view: the lip near the top, centred, zoomed.
func _shape() -> void:
	if _fall == null or _box == null or _sliders.is_empty():
		return
	_fall.width = _value("fall_width")
	_fall.length = _value("fall_length")
	_fall.spread = _value("fall_spread")
	_fall.lip_push = _value("fall_lip_push")
	_fall.detail = Waterfall.Detail.FAR if _far != null and _far.button_pressed else Waterfall.Detail.FULL
	var z: float = _value("fall_zoom")
	_root.scale = Vector2(z, z)
	var top: float = 24.0
	_root.position = Vector2(_box.size.x * 0.5 - _value("fall_lip_push") * z * 0.5, top)
	_check.queue_redraw()
	if _readout == null:
		return
	_readout.text = "Width %d, length %d, spread %d, lip push %d (bench only: set these on the piece in the area).   Edits in the inspector show here and on falls in open scenes; Save writes the look.   Particles at the bottom, the gap a body cuts and the area's light are only in play." % [
		roundi(_fall.width), roundi(_fall.length), roundi(_fall.spread), roundi(_fall.lip_push)]
