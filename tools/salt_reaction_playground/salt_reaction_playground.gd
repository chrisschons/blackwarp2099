extends Control

const Sample := preload("res://tools/salt_reaction_playground/salt_reaction_sample.gd")
const SALT_CLIFF: Texture2D = preload("res://img/salt-cliff-1.png")
const BLUE_SALT: Texture2D = preload("res://img/blue-salt.png")
const STUDY_ART: Array[Texture2D] = [SALT_CLIFF, BLUE_SALT, BLUE_SALT, SALT_CLIFF, SALT_CLIFF, SALT_CLIFF]
const TITLES: Array[String] = [
	"Surface bloom", "Active interior", "Vein chain",
	"Rind rings", "Salt spall", "Dust wicking",
]
const DETAILS: Array[String] = [
	"Slow crystals grow on the face and pop into dust.",
	"Dense pockets grow and collapse behind the salt.",
	"Reactions race along internal seams. Surface bursts lift chips into the wind.",
	"Thin crystal rings spread from active pockets.",
	"Surface blooms throw chips that fall through dust.",
	"Fine grains creep upward in small drifting fans.",
]

var _samples: Array[Sample] = []
var _sections: Array[ColorRect] = []
var _speed: float = 1.0
var _paused: bool = false


func _ready() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color("#171419")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var frame := AspectRatioContainer.new()
	frame.ratio = 1280.0 / 720.0
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var canvas := Control.new()
	frame.add_child(canvas)
	var bench := Control.new()
	bench.name = "Bench"
	add_child(bench)
	var fit_bench := func() -> void:
		bench.position = canvas.position
		bench.scale = Vector2.ONE * canvas.size.x / 1280.0
	canvas.resized.connect(fit_bench)
	fit_bench.call()
	var heading := _label(bench, "Salt reactions", Vector2(30, 19), 32)
	heading.add_theme_color_override("font_color", Color("#fff1db"))
	_label(bench, "Salt Flats effect playground", Vector2(32, 61), 16)

	var controls := HBoxContainer.new()
	controls.position = Vector2(32, 104)
	controls.add_theme_constant_override("separation", 12)
	bench.add_child(controls)

	var pause := CheckButton.new()
	pause.text = "Pause"
	pause.toggled.connect(func(on: bool) -> void: _paused = on)
	controls.add_child(pause)
	var reset := Button.new()
	reset.text = "Reset"
	reset.pressed.connect(func() -> void:
		for sample: Sample in _samples:
			sample.reset()
	)
	controls.add_child(reset)

	var speed_label := Label.new()
	speed_label.text = "Speed  1.00×"
	speed_label.custom_minimum_size.x = 112
	controls.add_child(speed_label)
	var speed := _slider(controls, 0.25, 2.0, 1.0)
	speed.value_changed.connect(func(value: float) -> void:
		_speed = value
		speed_label.text = "Speed  %.2f×" % value
	)

	var opacity := Label.new()
	opacity.text = "Salt opacity"
	controls.add_child(opacity)
	var alpha := _slider(controls, 0.15, 1.0, 0.66)
	alpha.value_changed.connect(func(value: float) -> void:
		for sample: Sample in _samples:
			sample.salt_opacity = value
			sample.queue_redraw()
	)

	var tabs := HBoxContainer.new()
	tabs.name = "EffectTabs"
	tabs.position = Vector2(32, 146)
	tabs.add_theme_constant_override("separation", 8)
	bench.add_child(tabs)
	var selection := ButtonGroup.new()
	for index: int in TITLES.size():
		var tab := Button.new()
		tab.text = TITLES[index]
		tab.toggle_mode = true
		tab.button_group = selection
		tab.button_pressed = index == 0
		tab.pressed.connect(_show_effect.bind(index))
		tabs.add_child(tab)

		var section := ColorRect.new()
		section.position = Vector2(32, 186)
		section.size = Vector2(1216, 501)
		section.clip_contents = true
		section.color = Color("#242026")
		section.visible = index == 0
		bench.add_child(section)
		_sections.append(section)
		_label(section, TITLES[index], Vector2(24, 14), 24)
		_label(section, DETAILS[index], Vector2(24, 48), 16)

		var sample := Sample.new()
		sample.position = Vector2(608, 280)
		sample.scale = Vector2.ONE * 2.5
		section.add_child(sample)
		sample.setup(STUDY_ART[index], index, index == Sample.Study.SURFACE)
		_samples.append(sample)


func _show_effect(index: int) -> void:
	for section_index: int in _sections.size():
		_sections[section_index].visible = section_index == index


func _process(delta: float) -> void:
	if _paused:
		return
	for sample: Sample in _samples:
		sample.advance(delta * _speed)


func _label(parent: Control, wording: String, at: Vector2, font_size: int) -> Label:
	var label := Label.new()
	label.text = wording
	label.position = at
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("#ded1c8"))
	parent.add_child(label)
	return label


func _slider(parent: Control, minimum: float, maximum: float, initial: float) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = 0.01
	slider.value = initial
	slider.custom_minimum_size.x = 142
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(slider)
	return slider
