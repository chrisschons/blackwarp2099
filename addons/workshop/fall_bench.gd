@tool
extends "res://addons/workshop/stage_bench.gd"
## The Falls bench: the open FallDef on real Waterfall pieces (the same code as in the areas) in the
## stage (stage.gd: place, resize, duplicate; add tears, other falls and water beside them). The
## look's settings are in the inspector beside this; every edit there shows here at once (and on
## falls in open scenes: an edit sends the look's `changed`, which Waterfall restyles on). Spread
## and lip push (the sliders) and Far apply to this bench's own falls; like their sizes and places
## they're bench settings, not saved in the look.
## Not here (play only): the bottom's foam/mist/spray particles, the gap a body cuts, the light.

var _def: FallDef
var _far: CheckBox
var _sliders: Dictionary = {}  ## key → HSlider


func _setup() -> Dictionary:
	_def = load(path) as FallDef if ResourceLoader.exists(path) else null
	if _def == null:
		return {}
	return { "kind": "waterfall", "label": "Fall (%s)" % path.get_file().get_basename(),
		"looks": { "waterfall": _def }, "prefix": "fall_" }


func _ready() -> void:
	super()
	if stage == null:
		return
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	add_child(row)
	move_child(row, stage.get_index())  # above the stage
	_slider(row, "Spread", "fall_spread", 0.0, 300.0, 1.0, 20.0, "Wider by this at the bottom (px)")
	_slider(row, "Lip push", "fall_lip_push", 0.0, 120.0, 1.0, 18.0, "How far it arcs out before falling straight (px)")
	stage.connect(&"changed", _shape)
	_shape()


## An inspector edit: the look tells everything using it (these falls, and falls in open scenes).
func _restyle() -> void:
	_def.emit_changed()


func _fill_extra(bar: HBoxContainer) -> void:
	_far = CheckBox.new()
	_far.text = "Far"
	_far.tooltip_text = "Draw this bench's falls as far falls (shader only, their mist in the shader)"
	_far.button_pressed = bool(_opt("fall_far", false))
	_far.toggled.connect(func(on: bool) -> void:
		_put("fall_far", on)
		_shape())
	bar.add_child(_far)
	_button(bar, "Restart", "", func() -> void: stage.call(&"remake", "waterfall"), "Start the falls over (their clock from 0)")
	_shape()


func _opt(key: String, default: Variant) -> Variant:
	return (view.get(&"bench") as Dictionary).get(key, default)


func _put(key: String, value: Variant) -> void:
	(view.get(&"bench") as Dictionary)[key] = value
	view.call(&"save_bench")


func _slider(row: HBoxContainer, text: String, key: String, lo: float, hi: float, step: float, default: float,
		tip: String) -> void:
	var l: Label = Label.new()
	l.text = text
	l.modulate = DIM
	row.add_child(l)
	var s: HSlider = HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(_opt(key, default))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.tooltip_text = tip
	s.value_changed.connect(func(v: float) -> void:
		_put(key, v)
		_shape())
	row.add_child(s)
	_sliders[key] = s


## Spread, lip push and Far on this bench's falls (new ones too: the stage says when it changes).
func _shape() -> void:
	if _sliders.is_empty():
		return
	for n: Node2D in own_pieces():
		var f: Waterfall = n as Waterfall
		f.spread = (_sliders["fall_spread"] as HSlider).value
		f.lip_push = (_sliders["fall_lip_push"] as HSlider).value
		f.detail = Waterfall.Detail.FAR if _far != null and _far.button_pressed else Waterfall.Detail.FULL
