extends CanvasLayer
## "LEVEL n" across the top when a level is gained; fades out (port of progress.js drawBanner).

const SHOW: float = 1.8

var _label: Label
var _t: float = 0.0


func _ready() -> void:
	layer = 4
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_label.position.y = 50.0
	_label.add_theme_font_size_override("font_size", 28)
	_label.add_theme_color_override("font_color", Color("#ffd447"))
	_label.add_theme_color_override("font_outline_color", Fx.INK)
	_label.add_theme_constant_override("outline_size", 8)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.visible = false
	add_child(_label)
	Progress.leveled.connect(func(level: int) -> void:
		_label.text = "LEVEL %d" % level
		_t = SHOW)
	Events.relic_found.connect(func(id: StringName) -> void:
		var r: RelicDef = RelicDef.find(id)
		_label.text = "RELIC: %s" % (r.name if r != null else String(id)).to_upper()
		_t = SHOW)
	Events.room_cleared.connect(func() -> void:
		_label.text = "CLEAR"
		_t = SHOW)
	Events.weapon_found.connect(func(w: WeaponDef) -> void:
		_label.text = "%s: %s" % ["WEAPON" if w.slot == WeaponDef.Slot.PRIMARY else "SUMMON", w.name.to_upper()]
		_t = SHOW)


func _process(delta: float) -> void:
	_t = maxf(0.0, _t - delta)
	_label.visible = _t > 0.0
	_label.modulate.a = minf(1.0, _t / 0.4)
	_label.position.y = 50.0 - (1.0 - _label.modulate.a) * 10.0
