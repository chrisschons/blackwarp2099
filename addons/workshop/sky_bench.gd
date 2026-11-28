@tool
extends "res://addons/workshop/workspace.gd"
## The Sky bench (plans/sky.md): the open sky as the ocean shows it, without an area. A sky
## gradient and the sky pass (fx/sky.gdshader: the sun and two moons, stars, the low glow) behind a few
## clouds in three stand-in depths (far, mid, near), all through the day cycle's look at the bench's
## hour on an open-ocean day (content/day_cycle.tres over the ocean's own base). Opened on a cloud
## (content/clouds/) the clouds are that def, edited live from the inspector beside this; opened on
## a body (content/sky/) the clouds are the three presets and the bodies come from content/sky/
## (that one edited live). Time and day sliders, Reroll, the wind side, a phase override and a
## Shooting star button. With "Aim light" the brightest body up aims the clouds' rims, as in game.
## Clouds (painted, plans/cloud-art.md) show at ART_K of the row scales, and the Channels menu shows
## one of their packed channels (ink, tone, rim, alpha) as grey for checking an image. The wheel zooms the
## clouds around the mouse (trackpad: pinch, or Cmd / Ctrl + two-finger scroll; two-finger scroll
## alone pans), dragging pans them, − / + zoom on the middle, "Reset view" puts them back (the sky
## stays put). Two rows of state buttons: Cloud (Settings: the cloud def; Day, Sunset, Night: its
## colours in that state) and Sky (Day, Sunset, Night: that state's atmosphere; Day is the ocean's
## own, edited in the open ocean scene and saved with it; Sunset and Night are the cycle's dusk and
## night files). Each jumps the hour to its state and puts what it edits in the inspector beside
## this. Play runs the hour on to watch the transitions.

const OCEAN: String = "res://areas/biome_ocean.tscn"
const PRESETS: PackedStringArray = ["res://content/clouds/cumulus_art.tres",
	"res://content/clouds/cumulus_art.tres", "res://content/clouds/cumulus_art.tres"]
const BODIES: PackedStringArray = ["res://content/sky/sun.tres", "res://content/sky/moon.tres",
	"res://content/sky/small_moon.tres"]
## Stand-in depths for the bench's three rows of clouds (their haze comes from the look at these).
const DEPTHS: Array[float] = [-1000.0, -600.0, -300.0]
const HORIZON: float = 0.78
## Painted clouds are big (a 2048 px image at art_scale 0.5): the bench shows them at this share.
const ART_K: float = 0.4
const ZOOM_MIN: float = 0.25
const ZOOM_MAX: float = 8.0
const CHANNELS: PackedStringArray = ["Normal", "Ink (R)", "Tone (G)", "Rim (B)", "Alpha"]

var _box: Control
var _grad: Gradient
var _fill: TextureRect
var _sky: ColorRect
var _sky_mat: ShaderMaterial
var _world: Node2D
var _clouds: Array[Cloud] = []
var _sliders: Dictionary = {}
var _label_t: Label
var _aim: CheckBox
var _phase: CheckBox
var _base: AtmosphereDef
var _bodies: Array[SkyBodyDef] = []
var _meteors: Dictionary = { "events": [], "next": -1.0, "n": 0, "seed": 3 }
var _clock: float = 0.0
var _seed: int = 1
var _zoom: float = 1.0
var _pan: Vector2 = Vector2.ZERO
var _zoom_label: Label
var _state: StringName = &"settings"
var _state_buttons: Dictionary = {}
var _play: Button
var _play_hour: float = 0.0
var _day_is_scene: bool = false  ## Day edits the open ocean scene's own atmosphere
## Play speed, hours per second.
const PLAY_SPEED: float = 1.5


func _ready() -> void:
	super()
	if view == null:
		return
	_seed = int(_opt("sky_seed", 1))
	_base = _ocean_air()
	view.connect(&"edited", _on_edited)
	for p: String in BODIES:
		var b: SkyBodyDef = load(p) as SkyBodyDef
		if p == path:
			b = load(path) as SkyBodyDef
		_bodies.append(b)
	_build()


func _opt(key: String, default: Variant) -> Variant:
	return (view.get(&"bench") as Dictionary).get(key, default)


func _put(key: String, value: Variant) -> void:
	(view.get(&"bench") as Dictionary)[key] = value
	view.call(&"save_bench")


## The ocean's own atmosphere (its day): the open ocean scene's (so edits land in it), else the
## saved one, else a default.
func _ocean_air() -> AtmosphereDef:
	_day_is_scene = false
	for root: Node in EditorInterface.get_open_scene_roots():
		if root.scene_file_path == OCEAN and root.get(&"atmosphere") is AtmosphereDef:
			_day_is_scene = true
			return root.get(&"atmosphere") as AtmosphereDef
	if ResourceLoader.exists(OCEAN):
		var st: SceneState = (load(OCEAN) as PackedScene).get_state()
		for i: int in st.get_node_property_count(0):
			if st.get_node_property_name(0, i) == &"atmosphere":
				return st.get_node_property_value(0, i) as AtmosphereDef
	return AtmosphereDef.new()


func fill_toolbar(bar: HBoxContainer) -> void:
	_button(bar, "Reroll", "", _reroll, "New seeds for the clouds")
	_button(bar, "Flip wind", "", func() -> void: _put("sky_wind", -int(_opt("sky_wind", 1))); _rebuild_clouds(), "Tails the other way")
	_button(bar, "−", "", func() -> void: _zoom_at(_box.size * 0.5, 1.0 / 1.25), "Zoom out")
	_button(bar, "+", "", func() -> void: _zoom_at(_box.size * 0.5, 1.25), "Zoom in")
	_button(bar, "Reset view", "", _reset_view,
		"Zoom 1, no pan (wheel or pinch zooms, two-finger scroll or drag pans)")
	_zoom_label = Label.new()
	_zoom_label.modulate = DIM
	_zoom_label.text = "100%"
	bar.add_child(_zoom_label)
	_button(bar, "Shooting star", "", _meteor, "One now (the night look's stars must be out)")
	var ch: OptionButton = OptionButton.new()
	for t: String in CHANNELS:
		ch.add_item(t)
	ch.tooltip_text = "Painted clouds: show one packed channel as grey"
	ch.selected = clampi(int(_opt("sky_channel", 0)), 0, CHANNELS.size() - 1) if view != null else 0
	ch.item_selected.connect(func(i: int) -> void: _put("sky_channel", i))
	bar.add_child(ch)
	super(bar)


func _build() -> void:
	var row: HBoxContainer = _row()
	_slider(row, "Hour", "sky_hour", 0.0, 24.0, 0.05, 15.0)
	_slider(row, "Day", "sky_day", 0.0, 32.0, 1.0, 0.0)
	_label_t = Label.new()
	_label_t.modulate = DIM
	_label_t.custom_minimum_size = Vector2(150, 0)
	row.add_child(_label_t)
	var group: ButtonGroup = ButtonGroup.new()
	var row_c: HBoxContainer = _row()
	_state_row(row_c, group, "Cloud", [[&"settings", "Settings", "The cloud's image and look settings"],
		[&"cloud_day", "Day", "The cloud's day colours, at noon"],
		[&"cloud_sunset", "Sunset", "The cloud's sunset colours, at the dusk key"],
		[&"cloud_night", "Night", "The cloud's night colours, at the night key"]])
	var row_s: HBoxContainer = _row()
	_state_row(row_s, group, "Sky", [[&"sky_day", "Day", "Noon on the ocean's own atmosphere"],
		[&"sky_sunset", "Sunset", "The cycle's dusk key: content/atmospheres/dusk"],
		[&"sky_night", "Night", "The cycle's night key: content/atmospheres/night"]])
	_play = Button.new()
	_play.text = "Play"
	_play.toggle_mode = true
	_play.tooltip_text = "Run the hour on (%.1f h a second) to watch the transitions" % PLAY_SPEED
	_play.toggled.connect(func(on: bool) -> void:
		var hs: HSlider = _sliders["sky_hour"]
		if on:
			_play_hour = hs.value
		else:
			_put("sky_hour", hs.value))
	row_s.add_child(_play)
	var row2: HBoxContainer = _row()
	_aim = CheckBox.new()
	_aim.text = "Aim light"
	_aim.tooltip_text = "The brightest body up aims the rims (as bodies_aim_light in an area)"
	_aim.button_pressed = bool(_opt("sky_aim", true))
	_aim.toggled.connect(func(on: bool) -> void: _put("sky_aim", on))
	row2.add_child(_aim)
	_phase = CheckBox.new()
	_phase.text = "Hold phase"
	_phase.tooltip_text = "The moons at the phase slider instead of the day's"
	_phase.button_pressed = bool(_opt("sky_hold_phase", false))
	_phase.toggled.connect(func(on: bool) -> void: _put("sky_hold_phase", on))
	row2.add_child(_phase)
	_slider(row2, "Phase", "sky_phase", 0.0, 1.0, 0.01, 0.5)
	_slider(row2, "Sun dir", "sky_sun", -180.0, 180.0, 1.0, 30.0)

	_box = Control.new()
	_box.custom_minimum_size = Vector2(0, 380)
	_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.clip_contents = true
	add_child(_box)
	_box.gui_input.connect(_on_box_input)
	_grad = Gradient.new()
	_grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = _grad
	tex.width = 4
	tex.height = 256
	tex.fill_to = Vector2(0, 1)
	_fill = TextureRect.new()
	_fill.texture = tex
	_fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fill.stretch_mode = TextureRect.STRETCH_SCALE
	_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_fill)
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = load("res://fx/sky.gdshader")
	_sky = ColorRect.new()
	_sky.material = _sky_mat
	_sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_sky)
	_world = Node2D.new()
	_box.add_child(_world)
	_rebuild_clouds()


func _defs() -> Array[CloudDef]:
	var out: Array[CloudDef] = []
	if WorkshopLibrary.kind_of(path) == &"clouds":
		var d: CloudDef = load(path) as CloudDef
		out = [d, d, d]
	else:
		for p: String in PRESETS:
			out.append(load(p) as CloudDef)
	return out


## Three rows: far (small, no ink), mid, near (big).
func _rebuild_clouds() -> void:
	if _world == null:
		return
	for c: Cloud in _clouds:
		c.queue_free()
	_clouds.clear()
	var defs: Array[CloudDef] = _defs()
	var rows: Array = [[0.22, 0.45, 3], [0.42, 0.7, 2], [0.66, 1.0, 2]]
	for r: int in rows.size():
		for i: int in int(rows[r][2]):
			var c: Cloud = Cloud.new()
			c.def = defs[r]
			c.seed = _seed * 101 + r * 13 + i
			c.wind_side = int(_opt("sky_wind", 1))
			var k: float = float(rows[r][1]) * ART_K
			c.scale = Vector2(k, k)
			c.set_meta(&"row", r)
			c.set_meta(&"spot", Vector2((float(i) + 0.5 + 0.15 * float(r)) / float(rows[r][2]), float(rows[r][0])))
			_world.add_child(c)
			_clouds.append(c)


## Wheel: zoom around the mouse. Drag (any button): pan.
func _on_box_input(e: InputEvent) -> void:
	var mb: InputEventMouseButton = e as InputEventMouseButton
	if mb != null and mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		_zoom_at(mb.position, 1.15 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15)
		_box.accept_event()
		return
	# Trackpad: pinch zooms; two-finger scroll pans, or zooms with Cmd / Ctrl held.
	var mg: InputEventMagnifyGesture = e as InputEventMagnifyGesture
	if mg != null:
		_zoom_at(mg.position, mg.factor)
		_box.accept_event()
		return
	var pg: InputEventPanGesture = e as InputEventPanGesture
	if pg != null:
		if pg.meta_pressed or pg.ctrl_pressed:
			_zoom_at(pg.position, pow(1.1, -pg.delta.y))
		else:
			_pan -= pg.delta * 12.0
		_box.accept_event()
		return
	var mm: InputEventMouseMotion = e as InputEventMouseMotion
	if mm != null and mm.button_mask != 0:
		_pan += mm.relative
		_box.accept_event()


## Zooms by `f` keeping the point `at` (box px) still.
func _zoom_at(at: Vector2, f: float) -> void:
	var z: float = clampf(_zoom * f, ZOOM_MIN, ZOOM_MAX)
	var w: Vector2 = (at - _pan) / _zoom
	_zoom = z
	_pan = at - w * z


func _reset_view() -> void:
	_zoom = 1.0
	_pan = Vector2.ZERO


## The day cycle's keys for a state: [hour, atmosphere]. Day: the middle of the longest span between
## two base keys (noon-ish) on the ocean's own; Sunset and Night: the first and second evening keys
## (12:00 on) with an atmosphere and no mirrored sun.
func _state_key(st: StringName) -> Array:
	var cyc: DayCycleDef = DayCycleDef.main()
	if st == &"day" or cyc == null:
		var best: Array = [12.0, 0.0]
		if cyc != null:
			var base_hours: Array[float] = []
			for k: DayKey in cyc.keys:
				if k != null and k.atmosphere == null:
					base_hours.append(k.hour)
			base_hours.sort()
			for i: int in range(1, base_hours.size()):
				var span: float = base_hours[i] - base_hours[i - 1]
				if span > float(best[1]):
					best = [(base_hours[i] + base_hours[i - 1]) * 0.5, span]
		return [float(best[0]), _base]
	var evening: Array[DayKey] = []
	for k: DayKey in cyc.keys:
		if k != null and k.atmosphere != null and not k.mirror_sun and k.hour >= 12.0:
			evening.append(k)
	evening.sort_custom(func(a: DayKey, b: DayKey) -> bool: return a.hour < b.hour)
	var i: int = 0 if st == &"sunset" else 1
	if i >= evening.size():
		return []
	return [evening[i].hour, evening[i].atmosphere]


## A labelled row of state buttons, all in one group (one state at a time).
func _state_row(row: HBoxContainer, group: ButtonGroup, text: String, states: Array) -> void:
	var l: Label = Label.new()
	l.text = text
	l.modulate = DIM
	l.custom_minimum_size = Vector2(40, 0)
	row.add_child(l)
	for st: Array in states:
		var b: Button = Button.new()
		b.text = st[1]
		b.tooltip_text = st[2]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = st[0] == _state
		var id: StringName = st[0]
		b.pressed.connect(func() -> void: _set_state(id))
		row.add_child(b)
		_state_buttons[id] = b


## The cloud the Cloud row edits: the open one, else the bench's first preset.
func _cloud_def() -> CloudDef:
	if WorkshopLibrary.kind_of(path) == &"clouds":
		return load(path) as CloudDef
	return load(PRESETS[0]) as CloudDef


func _set_state(st: StringName) -> void:
	_state = st
	var d: CloudDef = _cloud_def()
	if st == &"settings":
		view.call(&"inspect", d, d.resource_path.get_file())
		return
	var which: StringName = StringName(String(st).get_slice("_", 1))  # day, sunset, night
	if st == &"sky_day":
		_base = _ocean_air()
	var k: Array = _state_key(which)
	if k.is_empty():
		view.call(&"say", "No %s key in content/day_cycle.tres" % which)
		return
	_play.button_pressed = false
	(_sliders["sky_hour"] as HSlider).value = float(k[0])
	if String(st).begins_with("cloud_"):
		view.call(&"inspect", d.state(which), "%s: %s" % [d.resource_path.get_file(), String(which).capitalize()])
		return
	var atmo: AtmosphereDef = k[1]
	var title: String = atmo.resource_path.get_file()
	if st == &"sky_day":
		title = "Day: the ocean's atmosphere" + ("" if _day_is_scene else " (open the ocean scene to keep edits)")
	view.call(&"inspect", atmo, title)


## Day edits live in the open ocean scene: the scene saves them (Cmd+S), not the Workshop.
func _on_edited() -> void:
	if _state != &"sky_day":
		return
	view.call(&"forget_dirty", OCEAN)
	var cur: Node = EditorInterface.get_edited_scene_root()
	if _day_is_scene and cur != null and cur.scene_file_path == OCEAN:
		EditorInterface.mark_scene_as_unsaved()
		view.call(&"say", "Day edits are in the ocean scene: save it (Cmd+S)")
	elif _day_is_scene:
		view.call(&"say", "Day edits are in the ocean scene: switch to it and save (Cmd+S)")


func _reroll() -> void:
	_seed = randi() % 10000
	_put("sky_seed", _seed)
	_rebuild_clouds()


func _meteor() -> void:
	var n: int = int(_meteors.n) + 1
	_meteors.n = n
	var aspect: float = _box.size.x / maxf(_box.size.y, 1.0)
	var evs: Array = _meteors.events
	if evs.size() >= ShootingStars.MAX:
		evs.pop_front()
	evs.append(ShootingStars.make(n * 31 + _seed, _clock, aspect, 35.0, 0.3))


func _process(delta: float) -> void:
	if _box == null or not is_visible_in_tree():
		return
	_clock += delta
	if _play != null and _play.button_pressed:
		# Its own float (the slider snaps to its step), shown without saving the bench each frame.
		_play_hour = fmod(_play_hour + PLAY_SPEED * delta, 24.0)
		(_sliders["sky_hour"] as HSlider).set_value_no_signal(_play_hour)
	var hour: float = _value("sky_hour")
	var day: int = int(_value("sky_day"))
	var cyc: DayCycleDef = DayCycleDef.main()
	var look: AtmosphereDef = cyc.look_at(hour, _base) if cyc != null else _base
	var aspect: float = _box.size.x / maxf(_box.size.y, 1.0)
	if _aim.button_pressed:
		look = SkyBody.aim(look, _bodies, hour, day, HORIZON, aspect)
	else:
		look = look.duplicate()
		look.sun_direction = _value("sky_sun")
		look.sun_strength = maxf(look.sun_strength, 0.6)
	var sky: Array[Color] = look.sky(Color("#85b8eb"))
	_grad.colors = PackedColorArray(sky)
	_label_t.text = "%02d:%02d  day %d" % [int(hour), int(fmod(hour, 1.0) * 60.0), day]
	# The sky pass.
	var m: ShaderMaterial = _sky_mat
	m.set_shader_parameter(&"screen", _box.size)
	m.set_shader_parameter(&"horizon", HORIZON)
	m.set_shader_parameter(&"stars", look.stars)
	m.set_shader_parameter(&"star_fade", look.star_fade)
	m.set_shader_parameter(&"glow_color", look.sky_glow)
	m.set_shader_parameter(&"glow_height", look.sky_glow_height)
	var u: Dictionary = SkyBody.uniforms(_bodies, hour, day, HORIZON, clampf(look.stars * 1.6, 0.0, 1.0))
	if _phase.button_pressed:
		var info: Array = u.body_info
		for i: int in info.size():
			var v: Vector4 = info[i]
			info[i] = Vector4(v.x, _value("sky_phase"), v.z, v.w)
	for k: String in u:
		m.set_shader_parameter(StringName(k), u[k])
	ShootingStars.step(_meteors, _clock, 0.0, aspect)
	var mu: Dictionary = ShootingStars.uniforms(_meteors.events, _clock, aspect)
	for k: String in mu:
		m.set_shader_parameter(StringName(k), mu[k])
	# The brightest body for the clouds' silver linings, in the editor's screen uv.
	var b: Dictionary = SkyBody.brightest(_bodies, hour, day, HORIZON)
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if b.is_empty() or not _aim.button_pressed:
		RenderingServer.global_shader_parameter_set(&"sky_light", Vector4(0.5, 0.0, 0.0, 0.0))
	else:
		var p: Vector2 = (_box.global_position + (b.at.uv as Vector2) * _box.size) / vp
		RenderingServer.global_shader_parameter_set(&"sky_light",
			Vector4(p.x, p.y, (b.def as SkyBodyDef).size / 540.0 * _box.size.y / vp.y, float(b.strength)))
		RenderingServer.global_shader_parameter_set(&"sky_light_color", (b.def as SkyBodyDef).light_color)
	# The clouds at their spots (zoomed and panned), lit by the look at their stand-in depth.
	_world.position = _pan
	_world.scale = Vector2(_zoom, _zoom)
	if _zoom_label != null:
		_zoom_label.text = "%d%%" % roundi(_zoom * 100.0)
	for c: Cloud in _clouds:
		var spot: Vector2 = c.get_meta(&"spot")
		c.position = spot * _box.size
		var mat: ShaderMaterial = c.material_of()
		if mat != null:
			AtmosphereDef.set_look(mat, look.look(DEPTHS[int(c.get_meta(&"row"))]))
			mat.set_shader_parameter(&"channel", int(_opt("sky_channel", 0)))


func _row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	add_child(row)
	return row


func _slider(row: HBoxContainer, text: String, key: String, lo: float, hi: float, step: float, default: float) -> void:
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
	s.value_changed.connect(func(v: float) -> void: _put(key, v))
	row.add_child(s)
	_sliders[key] = s


func _value(key: String) -> float:
	return (_sliders[key] as HSlider).value
