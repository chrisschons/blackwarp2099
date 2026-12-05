extends Control

const STAGE_SIZE: Vector2i = Vector2i(1120, 540)
const SLASH: int = 6
const DRIPPING_SPLAT: int = 9
const FIRST_ATMOSPHERE: int = 10
const BREATHING_RUIN: int = 13
const ORBITING_INK: int = 14
const DARTING_INK: int = 15
const FIRST_WEAPON: int = 16
const DartingBlob = preload("res://tools/particles/darting_blob.gd")
const WeaponPreview = preload("res://tools/particles/weapon_preview.gd")
const INK_ORBITS: Array[Vector2] = [Vector2(190, 79), Vector2(146, 100), Vector2(116, 55)]
const REPLAY_INTERVALS: Dictionary[int, float] = {
	SLASH: 1.65,
	DRIPPING_SPLAT: 3.8,
	BREATHING_RUIN: 5.4,
}
const SLASH_TIME: float = 0.24
const SLASH_TRAVEL: Vector2 = Vector2(490, -122)
const DEMOS: Array[EffectDef] = [
	preload("res://tools/particles/motes.tres"),
	preload("res://tools/particles/ashfall.tres"),
	preload("res://tools/particles/dust_clouds.tres"),
	preload("res://tools/particles/odd_bubbles.tres"),
	preload("res://tools/particles/leaves.tres"),
	preload("res://tools/particles/ink_stream.tres"),
	preload("res://tools/particles/ink_slash.tres"),
	preload("res://tools/particles/ink_line.tres"),
	preload("res://tools/particles/ink_updraft.tres"),
	preload("res://tools/particles/ink_dripping_splat.tres"),
	preload("res://tools/particles/counterflow_rain.tres"),
	preload("res://tools/particles/newsprint_fog.tres"),
	preload("res://tools/particles/orbiting_residue.tres"),
	preload("res://tools/particles/breathing_ruin.tres"),
	preload("res://tools/particles/orbiting_ink.tres"),
	preload("res://tools/particles/darting_ink.tres"),
	preload("res://tools/particles/needle_impact.tres"),
	preload("res://tools/particles/ink_bolt_impact.tres"),
	preload("res://tools/particles/shell_impact.tres"),
]
const FLIPBOOKS: SpriteFrames = preload("res://tools/particles/flipbooks.tres")
const FLIPBOOK_NAMES: Array[StringName] = [
	&"Explosion puff", &"Ink splat", &"Electrical crackle", &"Explosion dome",
]
const FLIPBOOK_SCALES: Array[float] = [0.55, 0.75, 0.72, 2.3]
const FLAME_MATERIAL: ShaderMaterial = preload("res://tools/particles/stylized_flame_orange.tres")
const BLUE_FLAME_MATERIAL: ShaderMaterial = preload("res://tools/particles/stylized_flame_blue.tres")
const FlameOrbit = preload("res://tools/particles/flame_orbit.gd")
const FLAME_STYLES: Array[String] = ["Orange flame", "Blue flame", "Amber orbit", "Blue orbit"]
const FIRST_ORBIT: int = 2
const FLAME_SIZES: Dictionary[String, Vector2] = {
	"Full · 342 px": Vector2(342, 342),
	"Half · 171 px": Vector2(171, 171),
	"Quarter · 86 px": Vector2(86, 86),
	"Eighth · 43 px": Vector2(43, 43),
	"Narrow · 171 px": Vector2(110, 171),
	"Wide · 171 px": Vector2(240, 171),
}
const ORIGINS: Array[Vector2] = [
	Vector2(560, 270), Vector2(510, 116), Vector2(500, 280),
	Vector2(560, 430), Vector2(260, 208), Vector2(500, 368),
	Vector2(270, 320), Vector2(560, 260), Vector2(545, 420), Vector2(560, 175),
	Vector2(560, 130), Vector2(530, 355), Vector2(575, 318), Vector2(575, 408), Vector2(560, 327), DartingBlob.POINTS[0],
	Vector2(825, 245), Vector2(810, 212), Vector2(750, 278),
	Vector2(560, 270), Vector2(560, 270), Vector2(560, 270), Vector2(560, 470), Vector2(560, 470),
]
const LESSONS: Array[String] = [
	"A box emitter seeds two layers. Long lifetimes, flow and a little wind keep the dots and glints drifting.",
	"A wide spawn box feeds falling sprites. Gravity pulls down while flow, drag and spin break up the fall.",
	"Wide, low-opacity ink wisps overlap across the stage. Reverse the wind to send the dust back across the frame.",
	"Large sprites rise at different speeds. A lateral wave gives them a slow wobble as their opacity fades.",
	"Spin tumbles the leaf sprites. Wind moves the whole field while flow and waves vary individual paths.",
	"Drips stretch along their velocity. Metaball and outline stages merge overlapping drips into a continuous-looking stream.",
	"A fast stroke sweeps across the stage. The smaller flecks keep moving after the main stroke fades.",
	"Two overlapping layers of beads widen and pinch into a single globby line.",
	"Slow upward acceleration, sway, and a little wind carry blobs and specks away from the source.",
	"The impact leaves a stain. Slow runoff stretches below it while heavier drops accelerate and pull away.",
	"Fine rain falls in the distance while larger bright streaks climb from the ground. Compare the two layers' scale and direction.",
	"Soft particle banks set the envelope. Moving noise opens holes and a halftone stage turns the fog into printed dots.",
	"Two groups of counter-rotating ribbon tips shed fading trails. Drag the source and watch the trails stay where they were laid.",
	"A pair of flattened rings travels along the ground. A delayed puff of grit makes the air seem to move with the pulse.",
	"Thick ink lines circle on different paths. Blobs peel away from the moving tips and rise through the wake.",
	"The blob pauses and swells, stretches into a dart, then reforms at the next point. Detached ink keeps rising.",
	"A thin ribbon shows the fast shot. The impact flare is brief, while sparks and chips kick back along the incoming path.",
	"The trail sheds rising ink drops. On contact, a burst merges into a liquid stain and smaller drips fall from it.",
	"The slow shell has a heavy wake. On contact, a white flash, two pressure rings, fragments and smoke read in sequence.",
	"A sharp flash becomes a compact smoke puff. The wisps hold longer than the initial impact.",
	"A falling drop spreads into pointed fingers, throws off flecks, and settles into a dark shape.",
	"Short frame holds make the bolt snap. The last frame breaks into scattered sparks.",
	"A fast white cap expands along a fixed ground line. The wide dome holds, then breaks into smoke and shock lines.",
	"Rising cutouts carve tongues out of three heat bands. Change the wind to bend the flame.",
]

var _index: int = 0
var _fx: Fx
var _darting_blob: DartingBlob
var _weapon_preview: WeaponPreview
var _active_effect: EffectDef
var _origin: Vector2
var _replay_elapsed: float = 0.0
var _ink_heads: Array[Node2D] = []
var _orbit_time: float = 0.0
var _flipbook: AnimatedSprite2D
var _flame_style_picker: OptionButton
var _flame_orbit: FlameOrbit
var _flame_size_picker: OptionButton
var _flame: ColorRect
var _flame_material: ShaderMaterial
var _flame_time: float = 0.0
var _flame_wind: float = 0.0
var _particle_wind: float = 55.0
var _hint: Label
var _viewport: SubViewport
var _grid: Node2D
var _emitter: Marker2D
var _preview: TextureRect
var _picker: OptionButton
var _lesson: Label
var _wind: HSlider
var _wind_label: Label
var _pause: CheckButton
var _raw: CheckButton


func _ready() -> void:
	var background: ColorRect = ColorRect.new()
	background.color = Color("#11151f")
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin: MarginContainer = MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 26)
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override(&"separation", 12)
	margin.add_child(layout)
	_label(layout, "Particle lab", 34)
	_build_controls(layout)
	_build_stage(layout)
	_lesson = _label(layout, "", 20)
	_lesson.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint = _label(layout, "", 18)
	_select(0)


func _build_controls(layout: VBoxContainer) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	layout.add_child(row)
	_picker = OptionButton.new()
	_picker.custom_minimum_size.x = 190
	for demo: EffectDef in DEMOS:
		_picker.add_item(demo.name)
	for animation: StringName in FLIPBOOK_NAMES:
		_picker.add_item(animation)
	_picker.add_item("Stylized Flame")
	_picker.item_selected.connect(_select)
	row.add_child(_picker)
	var restart: Button = Button.new()
	restart.text = "Restart"
	restart.pressed.connect(_restart_at_origin)
	row.add_child(restart)
	_pause = CheckButton.new()
	_pause.text = "Pause"
	_pause.toggled.connect(_set_paused)
	row.add_child(_pause)
	_raw = CheckButton.new()
	_raw.text = "Show raw particles"
	_raw.toggled.connect(func(_pressed: bool) -> void: _restart())
	row.add_child(_raw)
	_flame_style_picker = OptionButton.new()
	_flame_style_picker.tooltip_text = "Flame variation"
	for style: String in FLAME_STYLES:
		_flame_style_picker.add_item(style)
	_flame_style_picker.item_selected.connect(_set_flame_style)
	row.add_child(_flame_style_picker)
	_flame_size_picker = OptionButton.new()
	_flame_size_picker.tooltip_text = "Flame size and width"
	for label: String in FLAME_SIZES:
		_flame_size_picker.add_item(label)
	_flame_size_picker.item_selected.connect(_set_flame_size)
	row.add_child(_flame_size_picker)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_wind_label = _label(row, "Wind: 55", 18)
	_wind = HSlider.new()
	_wind.min_value = -150.0
	_wind.max_value = 150.0
	_wind.value = _particle_wind
	_wind.custom_minimum_size.x = 155
	_wind.tooltip_text = "Horizontal wind strength. Negative values blow left."
	_wind.value_changed.connect(_set_wind)
	row.add_child(_wind)


func _build_stage(layout: VBoxContainer) -> void:
	_viewport = SubViewport.new()
	_viewport.size = STAGE_SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_grid = Node2D.new()
	_grid.z_index = -10
	_grid.draw.connect(_draw_stage)
	_viewport.add_child(_grid)
	_emitter = Marker2D.new()
	_viewport.add_child(_emitter)
	_flipbook = AnimatedSprite2D.new()
	_flipbook.sprite_frames = FLIPBOOKS
	_emitter.add_child(_flipbook)
	_flame_material = FLAME_MATERIAL.duplicate()
	_flame = ColorRect.new()
	_flame.material = _flame_material
	_flame.hide()
	_emitter.add_child(_flame)
	_flame_orbit = FlameOrbit.new()
	_flame_orbit.hide()
	_emitter.add_child(_flame_orbit)
	_set_flame_size(_flame_size_picker.selected)
	_preview = TextureRect.new()
	_preview.texture = _viewport.get_texture()
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview.gui_input.connect(_move_emitter)
	layout.add_child(_preview)


func _draw_stage() -> void:
	if _index >= FIRST_ATMOSPHERE and _index <= BREATHING_RUIN:
		_draw_ruin()
		return
	var light: bool = (
		_is_ink_preset() or _index == ORBITING_INK or _index == DARTING_INK
		or _index == FIRST_WEAPON + 1 or _index == DEMOS.size() + 1
	)
	var grid_color: Color = Color("#a9b0b0") if light else Color("#202d3d")
	_grid.draw_rect(Rect2(Vector2.ZERO, Vector2(STAGE_SIZE)), Color("#b6bcbc") if light else Color("#161e2b"))
	for x: int in range(0, STAGE_SIZE.x, 40):
		_grid.draw_line(Vector2(x, 0), Vector2(x, STAGE_SIZE.y), grid_color)
	for y: int in range(0, STAGE_SIZE.y, 40):
		_grid.draw_line(Vector2(0, y), Vector2(STAGE_SIZE.x, y), grid_color)
	_grid.draw_rect(Rect2(0, 470, STAGE_SIZE.x, 70), Color("#131a26"))
	_grid.draw_line(Vector2(0, 470), Vector2(STAGE_SIZE.x, 470), Color("#354658"), 2.0)
	if not _is_weapon() and _index != DARTING_INK:
		_grid.draw_arc(_origin if _index == SLASH else _emitter.position, 10.0, 0.0, TAU, 20, Color("#6a8595"), 1.0, true)


func _draw_ruin() -> void:
	_grid.draw_rect(Rect2(Vector2.ZERO, Vector2(STAGE_SIZE)), Color("#303c46"))
	_grid.draw_colored_polygon(PackedVector2Array([
		Vector2(0, 293), Vector2(165, 241), Vector2(318, 286), Vector2(535, 170),
		Vector2(755, 254), Vector2(920, 206), Vector2(1120, 247), Vector2(1120, 540), Vector2(0, 540),
	]), Color("#28343e"))
	_grid.draw_colored_polygon(PackedVector2Array([
		Vector2(105, 394), Vector2(134, 85), Vector2(275, 54), Vector2(305, 394),
	]), Color("#19252d"))
	_grid.draw_colored_polygon(PackedVector2Array([
		Vector2(792, 406), Vector2(828, 119), Vector2(1000, 151), Vector2(1043, 406),
	]), Color("#19252d"))
	_grid.draw_rect(Rect2(0, 410, STAGE_SIZE.x, 130), Color("#172128"))
	_grid.draw_line(Vector2(0, 410), Vector2(STAGE_SIZE.x, 410), Color("#43515a"))
	_grid.draw_rect(Rect2(552, 391, 11, 19), Color("#c1bba3"))


func _select(index: int) -> void:
	_index = index
	_wind.set_value_no_signal(_flame_wind if _is_flame() else _particle_wind)
	_picker.select(index)
	_flame_size_picker.visible = _is_flame()
	_flame_style_picker.visible = _is_flame()
	_lesson.text = LESSONS[index]
	var flipbook: bool = _is_flipbook()
	_raw.visible = index < DEMOS.size() and DEMOS[index].layers.any(
		func(layer: EffectLayer) -> bool: return layer.kind == EffectLayer.Kind.SHADER)
	_wind.visible = not flipbook
	_wind_label.visible = not flipbook
	var action: String = "Drag to move the emitter"
	if _is_weapon():
		action = "Click to fire at the cursor"
	elif _index == DARTING_INK:
		action = "Click to send the blob to a point"
	elif flipbook or _replays_effect():
		action = "Click to replay here"
	_hint.text = action + "   ·   Space pauses   ·   R restarts   ·   1–9 and 0 select"
	_restart_at_origin()


func _restart_at_origin() -> void:
	_origin = ORIGINS[_index]
	_emitter.position = _origin
	_grid.queue_redraw()
	_restart()


func _restart() -> void:
	_darting_blob = null
	_weapon_preview = null
	_ink_heads.clear()
	if is_instance_valid(_fx):
		_viewport.remove_child(_fx)
		_fx.queue_free()
		_fx = null
	_flame.hide()
	_flame_orbit.hide()
	if _is_flipbook():
		_replay_flipbook()
		return
	_flipbook.stop()
	_flipbook.hide()
	if _is_flame():
		_flame_time = 0.0
		_set_flame_style(_flame_style_picker.selected)
		return
	_fx = Fx.new()
	_viewport.add_child(_fx)
	_set_wind(_wind.value)
	_set_paused(_pause.button_pressed)
	_active_effect = DEMOS[_index]
	if _raw.visible and _raw.button_pressed:
		_active_effect = _active_effect.duplicate()
		_active_effect.layers = _active_effect.layers.filter(
			func(layer: EffectLayer) -> bool: return layer.kind != EffectLayer.Kind.SHADER)
	if _is_weapon():
		_weapon_preview = WeaponPreview.new()
		_fx.add_child(_weapon_preview)
		_weapon_preview.start(_fx, _index - FIRST_WEAPON, _active_effect, _emitter.position)
		_weapon_preview.set_physics_process(not _pause.button_pressed)
	elif _index == ORBITING_INK:
		_start_ink_orbits()
	elif _index == DARTING_INK:
		_darting_blob = DartingBlob.new()
		_fx.add_child(_darting_blob)
		_darting_blob.start(_active_effect.color)
		_darting_blob.set_physics_process(not _pause.button_pressed)
		_play_ink_trails([_darting_blob])
	elif _replays_effect():
		_play_pass()
	else:
		_fx.play(_active_effect, {"host": _emitter})


func _is_flipbook() -> bool:
	return _index >= DEMOS.size() and not _is_flame()


func _is_flame() -> bool:
	return _index == DEMOS.size() + FLIPBOOK_NAMES.size()


func _is_weapon() -> bool:
	return _index >= FIRST_WEAPON and _index < DEMOS.size()


func _is_ink_preset() -> bool:
	return _index >= SLASH and _index <= DRIPPING_SPLAT


func _replays_effect() -> bool:
	return REPLAY_INTERVALS.has(_index)


func _play_pass() -> void:
	_replay_elapsed = 0.0
	_emitter.position = _origin
	_fx.play(_active_effect, {"host": _emitter})


func _start_ink_orbits() -> void:
	_orbit_time = 0.0
	for i: int in INK_ORBITS.size():
		var head: Node2D = Node2D.new()
		_fx.add_child(head)
		_ink_heads.append(head)
	_place_ink_heads()
	_play_ink_trails(_ink_heads)


func _play_ink_trails(heads: Array[Node2D]) -> void:
	# Keep the ink lines crisp and apply the metaball shader to the detached drops.
	var line: EffectDef = _active_effect.duplicate()
	line.layers = _active_effect.layers.filter(
		func(layer: EffectLayer) -> bool: return layer.kind == EffectLayer.Kind.RIBBON)
	var residue: EffectDef = _active_effect.duplicate()
	residue.layers = _active_effect.layers.filter(
		func(layer: EffectLayer) -> bool: return layer.kind != EffectLayer.Kind.RIBBON)
	for head: Node2D in heads:
		_fx.play(line, {"host": head})
		_fx.play(residue, {"host": head})


func _place_ink_heads() -> void:
	for i: int in _ink_heads.size():
		var direction: float = -1.0 if i == 1 else 1.0
		var angle: float = _orbit_time * (0.85 + 0.13 * i) * direction + TAU * i / INK_ORBITS.size()
		var ellipse: Vector2 = Vector2.from_angle(angle) * INK_ORBITS[i]
		_ink_heads[i].position = _emitter.position + ellipse.rotated((i - 1) * 0.32)


func _physics_process(delta: float) -> void:
	if _pause.button_pressed:
		return
	if _is_flame():
		_flame_time += delta
		_update_flame()
		return
	if _index == ORBITING_INK:
		_orbit_time += delta
		_place_ink_heads()
		return
	if not _replays_effect():
		return
	_replay_elapsed += delta
	if _index == SLASH:
		var progress: float = minf(_replay_elapsed / SLASH_TIME, 1.0)
		_emitter.position = _origin + SLASH_TRAVEL * progress
	if _replay_elapsed >= REPLAY_INTERVALS[_index]:
		_play_pass()


func _replay_flipbook() -> void:
	var slot: int = _index - DEMOS.size()
	_flipbook.stop()
	_flipbook.scale = Vector2.ONE * FLIPBOOK_SCALES[slot]
	# The dome's painted baseline sits 73 px below the center of its atlas cell.
	_flipbook.offset.y = -73.0 if slot == FLIPBOOK_NAMES.size() - 1 else 0.0
	_flipbook.show()
	_flipbook.play(FLIPBOOK_NAMES[slot])
	if _pause.button_pressed:
		_flipbook.pause()


func _set_flame_style(index: int) -> void:
	var orbiting: bool = index >= FIRST_ORBIT
	_flame.visible = not orbiting
	_flame_orbit.visible = orbiting
	var blue: bool = index % 2 == 1
	var material: ShaderMaterial = BLUE_FLAME_MATERIAL if blue else FLAME_MATERIAL
	_flame_material.set_shader_parameter(&"ramp", material.get_shader_parameter(&"ramp"))
	_flame_material.set_shader_parameter(&"speed", material.get_shader_parameter(&"speed"))
	_flame_orbit.blue = blue
	_lesson.text = "Three flat bands taper behind a fast-moving ember. Drag to move the orbit." if orbiting else LESSONS[_index]
	_set_wind(_wind.value)
	_update_flame()


func _update_flame() -> void:
	if _flame_orbit.visible:
		_flame_orbit.elapsed = _flame_time
		_flame_orbit.queue_redraw()
	else:
		_flame_material.set_shader_parameter(&"elapsed", _flame_time)


func _set_flame_size(index: int) -> void:
	var flame_size: Vector2 = FLAME_SIZES[_flame_size_picker.get_item_text(index)]
	_flame.size = flame_size
	_flame.position = Vector2(-flame_size.x * 0.5, -flame_size.y)
	_flame_orbit.dimensions = flame_size
	_flame_orbit.queue_redraw()


func _set_wind(value: float) -> void:
	_wind_label.text = "Wind: %d" % roundi(value)
	if _is_flame():
		_flame_wind = value
		_flame_material.set_shader_parameter(&"wind", value / 150.0)
		_flame_orbit.wind = value / 150.0
		_flame_orbit.queue_redraw()
		return
	_particle_wind = value
	if is_instance_valid(_fx):
		_fx.wind = {
			"direction": 0.0 if value >= 0.0 else 180.0,
			"strength": absf(value),
			"gust": 0.5,
			"scale": 110.0,
			"speed": 65.0,
		}


func _set_paused(value: bool) -> void:
	if is_instance_valid(_darting_blob):
		_darting_blob.set_physics_process(not value)
	if is_instance_valid(_weapon_preview):
		_weapon_preview.set_physics_process(not value)
	if is_instance_valid(_fx):
		_fx.set_physics_process(not value)
	if _flipbook.visible and _is_flipbook():
		if value:
			_flipbook.pause()
		else:
			_flipbook.play()


func _move_emitter(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if not ((button != null and button.button_index == MOUSE_BUTTON_LEFT and button.pressed)
			or (motion != null and (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0)):
		return
	var stage: Vector2 = Vector2(STAGE_SIZE)
	var zoom: float = minf(_preview.size.x / stage.x, _preview.size.y / stage.y)
	if zoom <= 0.0:
		return
	var offset: Vector2 = (_preview.size - stage * zoom) / 2.0
	var mouse: InputEventMouse = event as InputEventMouse
	var point: Vector2 = (mouse.position - offset) / zoom
	var flipbook: bool = _is_flipbook()
	if not Rect2(Vector2.ZERO, stage).has_point(point) or ((flipbook or _replays_effect() or _is_weapon() or _index == DARTING_INK) and button == null):
		return
	_emitter.position = point
	if flipbook:
		_replay_flipbook()
	elif _is_weapon():
		_weapon_preview.fire_at(point)
	elif _index == DARTING_INK:
		var inset: Rect2 = Rect2(Vector2.ZERO, stage).grow(-32.0)
		_darting_blob.dart_to(point.clamp(inset.position, inset.end))
	elif _replays_effect():
		_origin = point
		_play_pass()
	_grid.queue_redraw()


func _shortcut_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode >= KEY_1 and key.physical_keycode <= KEY_6:
		_select(key.physical_keycode - KEY_1)
	elif key.physical_keycode >= KEY_7 and key.physical_keycode <= KEY_9:
		_select(DEMOS.size() + key.physical_keycode - KEY_7)
	elif key.physical_keycode == KEY_0:
		_select(DEMOS.size() + FLIPBOOK_NAMES.size() - 1)
	elif key.physical_keycode == KEY_R:
		_restart_at_origin()
	elif key.physical_keycode == KEY_SPACE and not _picker.get_popup().visible:
		_pause.button_pressed = not _pause.button_pressed
	else:
		return
	get_viewport().set_input_as_handled()


func _label(parent: Control, title: String, font_size: int) -> Label:
	var label: Label = Label.new()
	label.text = title
	label.add_theme_font_size_override(&"font_size", font_size)
	parent.add_child(label)
	return label
