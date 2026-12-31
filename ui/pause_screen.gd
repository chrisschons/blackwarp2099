extends CanvasLayer
## The P screen (autoload `Pause`; replaces the JS debug panel's loadout and relic sections):
## P pauses and shows it, P or Resume closes it. From here: pick the primaries and specials you
## carry (up to Tune.primaries_max / specials_max kinds, copies stacking), the Beast attack, how many of each relic, your level
## and health, god mode; respawn, save, or start a new game. Changes apply at once. The last column goes
## straight to what the title screen has on its right (TitleScreen.TESTS).

const WEAPONS_DIR: String = "res://content/weapons"
const RELICS_DIR: String = "res://content/relics"
const BEASTS_DIR: String = "res://content/beasts"
const INK: Color = Color("#0b0a12")
const CREAM: Color = Color("#ece4d0")
const DIM: Color = Color("#9a92ae")

var _root: Control
var _weapon_boxes: Dictionary = {}  ## path → CheckBox
var _weapon_counts: Dictionary = {}  ## path → { "n": Label, "less": Button, "more": Button }
var _relic_counts: Dictionary = {}  ## relic id → Label
var _beast: OptionButton
var _beast_paths: Array[String] = []
var _combos: Dictionary[String, CheckBox] = {}  ## combo id → its box
var _level: Label
var _hp: Label
var _where: Label
var _rooms: OptionButton
var _god: CheckBox
var _volume: Dictionary = {}  ## bus → its HSlider
var _mute: CheckBox
var _trigger_facing: CheckBox
var _new_game_armed: bool = false
var _new_game: Button
var _links: Array[Button] = []  ## one per TitleScreen.TESTS


func _ready() -> void:
	layer = 7  # over everything
	TriggerFacing.load_settings()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


func is_open() -> bool:
	return _root.visible


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause") or event.is_echo():
		return
	if is_open():
		close()
	elif _can_open():
		open()
	get_viewport().set_input_as_handled()


## Not over the death screen, a conversation, a room change or the F8 list (those pause too).
func _can_open() -> bool:
	var p: Player = _player()
	return p != null and not p.dead and not get_tree().paused


func open() -> void:
	_new_game_armed = false
	_new_game.text = "New game"
	_refresh()
	_root.visible = true
	get_tree().paused = true
	Sfx.play(&"ui_open")
	(_root.find_child("Resume", true, false) as Button).grab_focus()


func close() -> void:
	if _root.visible:
		Sfx.play(&"ui_close")
	_root.visible = false
	get_tree().paused = false


func _player() -> Player:
	return Combat.current.player if Combat.current != null else null


# ---------------- what it shows ----------------

func _refresh() -> void:
	for path: String in _weapon_boxes:
		var w: WeaponDef = load(path)
		var box: CheckBox = _weapon_boxes[path]
		var n: int = Run.copies(w)
		box.set_pressed_no_signal(n > 0)
		box.disabled = Run.would_take(w) == Run.Took.FULL  # take one out first
		var count: Dictionary = _weapon_counts[path]
		count.n.text = str(n) if n > 0 else ""
		count.less.disabled = n == 0
		count.more.disabled = box.disabled or (w.legendary and n > 0)
	for id: StringName in _relic_counts:
		var n: int = int(Run.relics.get(id, 0))
		var l: Label = _relic_counts[id]
		l.text = str(n)
		(l.get_parent() as Control).modulate = Color.WHITE if n > 0 else Color(1, 1, 1, 0.55)
	_beast.select(_beast_paths.find(Run.beast.resource_path) if Run.beast != null else -1)
	for id: String in _combos:
		_combos[id].set_pressed_no_signal(id in Progress.unlocked_combos)
	var p: Player = _player()
	_level.text = str(Progress.level)
	_hp.text = "%d / %d" % [p.hp, p.max_hp] if p != null else "-"
	_god.set_pressed_no_signal(Tune.god)
	for bus: StringName in _volume:
		(_volume[bus] as HSlider).set_value_no_signal(float(Sfx.volumes.get(bus, 1.0)))
	_mute.set_pressed_no_signal(Sfx.muted)
	_trigger_facing.set_pressed_no_signal(TriggerFacing.on)
	var room: Area = Area.current(p) if p != null else null
	_rooms.select(Areas.world.order.find(room.id) if room != null else -1)
	_where.text = "%s  (%s)" % [room.title if room.title != "" else String(room.id), Progress.at] if room != null else ""
	if room != null and DungeonRun.holds(room):
		_where.text = "Dungeon %d, seed %d: %s" % [DungeonRun.number, DungeonRun.layout.run_seed, room.title]


# ---------------- what it changes ----------------

func _set_copies(path: String, n: int) -> void:
	var w: WeaponDef = load(path)
	if n > 0 or Run.slots_for(w).size() > 1:  # keep at least one primary and one special
		Run.set_copies(w, n)
	_refresh()


func _set_combo(id: String, on: bool) -> void:
	Progress.unlocked_combos.erase(id)
	if on:
		Progress.unlocked_combos.append(id)


func _add_relic(id: StringName, by: int) -> void:
	var n: int = clampi(int(Run.relics.get(id, 0)) + by, 0, 9)
	if n > 0:
		Run.relics[id] = n
	else:
		Run.relics.erase(id)
	Run.changed.emit()
	_refresh()


func _set_level(lv: int) -> void:
	Progress.level = clampi(lv, 1, 50)
	Progress.ink = 0
	var p: Player = _player()
	if p != null:
		p.max_hp = Progress.max_hp_for(Progress.level)
		p.hp = p.max_hp
	Progress.changed.emit()
	_refresh()


func _heal() -> void:
	var p: Player = _player()
	if p != null:
		p.hp = p.max_hp
	_refresh()


func _go_to_room() -> void:
	var i: int = _rooms.selected
	if i < 0:
		return
	close()
	Areas.go(Areas.world.order[i])


func _dungeon_run() -> void:
	close()
	DungeonRun.begin()


func _respawn() -> void:
	close()
	get_tree().reload_current_scene()


func _save() -> void:
	Progress.save_file()


## Asks once (the button says so), then clears the save and starts over in the start room.
func _start_over() -> void:
	if not _new_game_armed:
		_new_game_armed = true
		_new_game.text = "Sure? Clears the save"
		return
	close()
	DungeonRun.leave()
	Run.end()
	Progress.reset()
	Progress.save_file()
	Areas.start()


## Saves first. A dungeon run waits there under Continue, from the start of its dungeon.
func _title_screen() -> void:
	close()
	Progress.save_file()
	get_tree().change_scene_to_file(TitleScreen.SCENE)


## Straight to one of the title screen's scenes to try, with the weapons you carry.
func _go_to_link(path: String) -> void:
	close()
	Progress.save_file()
	Areas.go_scene(load(path) as PackedScene, _put_run_aside)


## A dungeon run stays saved from the start of its dungeon, as when you leave by the title screen.
func _put_run_aside() -> void:
	if DungeonRun.active():
		DungeonRun.set_aside()
		Run.end()


# ---------------- building it ----------------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(INK, 0.8)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)

	var outer: MarginContainer = MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		outer.add_theme_constant_override("margin_" + side, 32)
	_root.add_child(outer)
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	outer.add_child(page)

	var top: HBoxContainer = HBoxContainer.new()
	var title: Label = Label.new()
	title.text = "PAUSED"
	title.add_theme_font_size_override("font_size", 26)
	top.add_child(title)
	_where = Label.new()
	_where.modulate = DIM
	_where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_where.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_where)
	var hint: Label = Label.new()
	hint.text = "P to resume"
	hint.modulate = DIM
	top.add_child(hint)
	page.add_child(top)

	var cols: HBoxContainer = HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	page.add_child(cols)
	_build_loadout(_column(cols, "Loadout"))
	_build_relics(_column(cols, "Relics"))
	_build_you(_column(cols, "You"))
	_build_links(_column(cols, "Go to"))
	_click_sounds(_root)


## Every button clicks (Resume and close have their own sound).
func _click_sounds(n: Node) -> void:
	for c: Node in n.get_children():
		if c is BaseButton and c.name != &"Resume":
			(c as BaseButton).pressed.connect(func() -> void: Sfx.play(&"ui_select"))
		_click_sounds(c)


func _column(cols: HBoxContainer, heading: String) -> VBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(INK, 0.95)
	bg.border_color = Color(CREAM, 0.5)
	bg.set_border_width_all(1)
	bg.set_content_margin_all(12)
	panel.add_theme_stylebox_override(&"panel", bg)
	cols.add_child(panel)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var h: Label = Label.new()
	h.text = heading.to_upper()
	h.add_theme_font_size_override("font_size", 18)
	box.add_child(h)
	return box


func _sub(box: VBoxContainer, text: String) -> void:
	var l: Label = Label.new()
	l.text = text
	l.modulate = DIM
	box.add_child(l)


func _build_loadout(box: VBoxContainer) -> void:
	_sub(box, "Beast")
	_beast = OptionButton.new()
	_beast_paths = BeastDef.paths()
	for path: String in _beast_paths:
		_beast.add_item((load(path) as BeastDef).name)
	_beast.item_selected.connect(func(i: int) -> void:
		Run.beast = load(_beast_paths[i])
		Run.changed.emit())
	box.add_child(_beast)
	_sub(box, "Punch combos found")
	for c: BeastDef in (load(BEASTS_DIR + "/punch.tres") as BeastDef).chain:
		var cb: CheckBox = CheckBox.new()
		cb.text = c.name
		cb.tooltip_text = c.caption
		cb.toggled.connect(func(on: bool) -> void: _set_combo(c.id(), on))
		box.add_child(cb)
		_combos[c.id()] = cb
	var paths: Array[String] = _tres_in(WEAPONS_DIR)
	for slot: int in [WeaponDef.Slot.PRIMARY, WeaponDef.Slot.SPECIAL]:
		_sub(box, "Fast (max %d)" % Tune.primaries_max if slot == WeaponDef.Slot.PRIMARY
			else "Heavy (max %d)" % Tune.specials_max)
		for path: String in paths:
			var w: WeaponDef = load(path)
			if w.slot != slot:
				continue
			var cb: CheckBox = CheckBox.new()
			cb.text = w.name
			if w.legendary:  # gold, with its caption
				cb.tooltip_text = w.caption
				for c: StringName in [&"font_color", &"font_pressed_color", &"font_hover_color", &"font_hover_pressed_color"]:
					cb.add_theme_color_override(c, WeaponDef.LEGENDARY_COLOR)
			cb.toggled.connect(func(on: bool) -> void: _set_copies(path, 1 if on else 0))
			cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var row: HBoxContainer = HBoxContainer.new()
			row.add_child(cb)
			var less: Button = _small("−", func() -> void: _set_copies(path, Run.copies(w) - 1))
			row.add_child(less)
			var n: Label = Label.new()
			n.custom_minimum_size.x = 22
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(n)
			var more: Button = _small("+", func() -> void: _set_copies(path, Run.copies(w) + 1))
			row.add_child(more)
			box.add_child(row)
			_weapon_boxes[path] = cb
			_weapon_counts[path] = { "n": n, "less": less, "more": more }


func _build_relics(box: VBoxContainer) -> void:
	var none: Button = Button.new()
	none.text = "None"
	none.pressed.connect(func() -> void:
		Run.relics.clear()
		Run.changed.emit()
		_refresh())
	box.add_child(none)
	for path: String in _tres_in(RELICS_DIR):
		var r: RelicDef = load(path)
		var id: StringName = StringName(path.get_file().get_basename())
		var row: HBoxContainer = HBoxContainer.new()
		row.tooltip_text = r.caption
		var name_l: Label = Label.new()
		name_l.text = r.name
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(name_l)
		row.add_child(_small("−", func() -> void: _add_relic(id, -1)))
		var n: Label = Label.new()
		n.custom_minimum_size.x = 22
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(n)
		row.add_child(_small("+", func() -> void: _add_relic(id, 1)))
		_relic_counts[id] = n
		box.add_child(row)


func _build_you(box: VBoxContainer) -> void:
	var lv: HBoxContainer = HBoxContainer.new()
	var l: Label = Label.new()
	l.text = "Level"
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_child(l)
	lv.add_child(_small("−", func() -> void: _set_level(Progress.level - 1)))
	_level = Label.new()
	_level.custom_minimum_size.x = 28
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(_level)
	lv.add_child(_small("+", func() -> void: _set_level(Progress.level + 1)))
	box.add_child(lv)
	var hp: HBoxContainer = HBoxContainer.new()
	var hl: Label = Label.new()
	hl.text = "Health"
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp.add_child(hl)
	_hp = Label.new()
	hp.add_child(_hp)
	hp.add_child(_small("Fill", _heal))
	box.add_child(hp)
	_god = CheckBox.new()
	_god.text = "Can't be hurt"
	_god.toggled.connect(func(on: bool) -> void: Tune.god = on)
	box.add_child(_god)

	_sub(box, "Level")
	var go: HBoxContainer = HBoxContainer.new()
	_rooms = OptionButton.new()
	_rooms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rooms.clip_text = true
	for id: StringName in Areas.world.order:
		_rooms.add_item(String(id))
	go.add_child(_rooms)
	go.add_child(_small("Go", _go_to_room))
	box.add_child(go)

	_sub(box, "Controller")
	_trigger_facing = CheckBox.new()
	_trigger_facing.text = "Triggers set facing"
	_trigger_facing.tooltip_text = "On: LT faces left, RT faces right; hold to boost too. Off: LT boosts, RT flips."
	_trigger_facing.toggled.connect(func(on: bool) -> void: TriggerFacing.choose(on))
	box.add_child(_trigger_facing)

	_sub(box, "Sound")
	for bus: StringName in [&"SFX", &"Music", &"UI"]:
		var row: HBoxContainer = HBoxContainer.new()
		var name_l: Label = Label.new()
		name_l.text = {&"SFX": "Effects", &"Music": "Music", &"UI": "Menus"}[bus]
		name_l.custom_minimum_size.x = 70
		row.add_child(name_l)
		var s: HSlider = HSlider.new()
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.05
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.value_changed.connect(func(v: float) -> void: Sfx.set_volume(bus, v))
		if bus == &"UI":
			s.drag_ended.connect(func(_changed: bool) -> void: Sfx.play(&"ui_select"))
		row.add_child(s)
		_volume[bus] = s
		box.add_child(row)
	_mute = CheckBox.new()
	_mute.text = "Mute (M)"
	_mute.toggled.connect(func(on: bool) -> void: Sfx.set_muted(on))
	box.add_child(_mute)

	box.add_child(HSeparator.new())
	var resume: Button = Button.new()
	resume.name = "Resume"
	resume.text = "Resume"
	resume.pressed.connect(close)
	box.add_child(resume)
	for item: Array in [["New dungeon run", _dungeon_run], ["Respawn", _respawn], ["Save", _save],
			["Title screen", _title_screen]]:
		var b: Button = Button.new()
		b.text = item[0]
		b.pressed.connect(item[1])
		box.add_child(b)
	_new_game = Button.new()
	_new_game.text = "New game"
	_new_game.pressed.connect(_start_over)
	box.add_child(_new_game)
	var keys: Label = Label.new()
	keys.text = "F1 readout · F3 halftone · F7 fill super · F8 areas · 1 day · 2 sunset · 3 night · 4 5 rain · 6 7 wind · 0 reset · F10 core crossings"
	keys.modulate = DIM
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(keys)


func _build_links(box: VBoxContainer) -> void:
	for text: String in TitleScreen.TESTS:
		var b: Button = Button.new()
		b.text = text
		b.pressed.connect(_go_to_link.bind(TitleScreen.TESTS[text]))
		box.add_child(b)
		_links.append(b)


func _small(text: String, fn: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size.x = 30
	b.pressed.connect(fn)
	return b


static func _tres_in(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".tres") or f.ends_with(".tres.remap"):
			out.append(dir.path_join(f.trim_suffix(".remap")))
	return out
