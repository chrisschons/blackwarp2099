class_name Playground
extends Area
## The weapon playground: the player sits in the middle firing its loadout; click to place enemies
## or put statuses on them. The left panel picks one weapon quickly; the Loadout panel on the right
## picks the heavy, any primaries and specials together, and relics with how many copies. When a weapon's
## .tres (or a projectile .tres it links to) is saved, it reloads within half a second, so
## inspector changes show while it keeps firing. Run it with F6.

const WATCH_EVERY: float = 0.5
const WEAPONS_DIR: String = "res://content/weapons"
const ENEMIES_DIR: String = "res://content/enemies"
const STATUSES_DIR: String = "res://content/statuses"
const RELICS_DIR: String = "res://content/relics"
const EFFECTS_DIR: String = "res://content/effects"
const CHARGES: Array[float] = [0.0, 0.5, 1.0]

## The weapon to start with. Drop any weapon .tres here (or pick in the overlay while it runs).
@export var weapon: WeaponDef
@export var auto_fire: bool = true
## Special release charge for auto-fire: 0 tap, 1 half, 2 full.
@export_range(0, 2) var charge_choice: int = 2

var _primaries: Array[WeaponDef] = []
var _specials: Array[WeaponDef] = []
var _watch: Dictionary = {}  ## path → modified time
var _watch_t: float = 0.0
var _click: int = 0  ## index into _click_items
var _click_items: Array[Dictionary] = []  ## { "enemy": EnemyDef }, { "status": StringName } or { "effect": EffectDef }
var _weapon_paths: Array[String] = []
var _boxes: Dictionary = {}  ## weapon path → its CheckBox in the Loadout panel
var _status: Label
var _title: Label
var _charge_row: Control
var _pick: OptionButton

@onready var player: Player = $Player
@onready var primary: PrimarySlot = $Player/PrimarySlot
@onready var special: SpecialSlot = $Player/SpecialSlot
@onready var heavy: HeavySlot = $Player/HeavySlot
@onready var enemies: Node2D = $Enemies
@onready var trajectory: Node2D = $Trajectory


func _ready() -> void:
	show_hud = false
	super._ready()
	player.position = size / 2.0
	player._fixed_at = player.position
	trajectory.player = player
	for path: String in _tres_in(ENEMIES_DIR):
		_click_items.append({ "enemy": load(path), "label": "Place %s" % (load(path) as EnemyDef).name })
	for path: String in _tres_in(STATUSES_DIR):
		var s: StatusDef = load(path)
		_click_items.append({ "status": StringName(path.get_file().get_basename()), "label": "Status: %s" % s.name })
	for path: String in _tres_in(EFFECTS_DIR):
		var fx: EffectDef = load(path)
		_click_items.append({ "effect": fx, "label": "Effect: %s" % fx.name })
	_weapon_paths = _tres_in(WEAPONS_DIR)
	_build_overlay()
	_build_loadout()
	_use(weapon)


func _process(delta: float) -> void:
	super._process(delta)  # the depth layers
	_watch_t += delta
	if _watch_t < WATCH_EVERY:
		return
	_watch_t = 0.0
	for path: String in _watch:
		if FileAccess.get_modified_time(path) != _watch[path]:
			_reload()
			_status.text = "Reloaded %s at %s" % [path.get_file(), Time.get_time_string_from_system()]
			return


## Reload every weapon in the loadout from disk (and what they link to), keeping the selection.
func _reload() -> void:
	var fresh: Callable = func(w: WeaponDef) -> WeaponDef:
		return ResourceLoader.load(w.resource_path, "", ResourceLoader.CACHE_MODE_REPLACE_DEEP)
	_primaries.assign(_primaries.map(fresh))
	_specials.assign(_specials.map(fresh))
	if weapon != null:
		weapon = fresh.call(weapon)
	_apply()


## The quick pick: this weapon alone in its slot.
func _use(w: WeaponDef) -> void:
	weapon = w
	if w == null:
		return
	if w.slot == WeaponDef.Slot.PRIMARY:
		_primaries = [w]
	else:
		_specials = [w]
	_apply()


## Put the loadout in the slots, set auto-fire, sync the panels, watch the files.
func _apply() -> void:
	primary.weapons = _primaries.slice(0, Tune.primaries_max)
	special.weapons = _specials.slice(0, Tune.specials_max)
	_apply_auto()
	var shown: WeaponDef = weapon if weapon != null else (_primaries[0] if not _primaries.is_empty() else null)
	trajectory.weapon = shown
	var names: PackedStringArray = []
	for w: WeaponDef in _primaries + _specials:
		names.append(w.name)
	_title.text = " + ".join(names) if not names.is_empty() else "(nothing carried)"
	_charge_row.visible = not _specials.is_empty()
	if weapon != null:
		_pick.select(_weapon_paths.find(weapon.resource_path))
	for path: String in _boxes:
		var box: CheckBox = _boxes[path]
		box.set_pressed_no_signal(_has(_primaries + _specials, path))
	_watch.clear()
	for w: WeaponDef in _primaries + _specials:
		for path: String in _files_of(w):
			_watch[path] = FileAccess.get_modified_time(path)


static func _has(ws: Array[WeaponDef], path: String) -> bool:
	return ws.any(func(w: WeaponDef) -> bool: return w.resource_path == path)


func _apply_auto() -> void:
	primary.auto_fire = auto_fire
	special.auto_charge = CHARGES[charge_choice] if auto_fire else -1.0


## The weapon's own file and every projectile file it links to.
func _files_of(w: WeaponDef) -> Array[String]:
	var out: Array[String] = [w.resource_path]
	var linked: Array[Resource] = []
	linked.append_array(w.on_fire)
	if w.full_charge != null:
		linked.append(w.full_charge.split_into)
	for r: Resource in linked:
		if r != null and r.resource_path.begins_with("res://") and not r.resource_path.contains("::"):
			if not out.has(r.resource_path):
				out.append(r.resource_path)
	return out


## Click on the playground (not the overlay): place the chosen enemy, put the chosen status on the
## enemy under the cursor, or play the chosen effect there.
func _unhandled_input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT or _click_items.is_empty():
		return
	var at: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * mb.position
	var item: Dictionary = _click_items[_click]
	if item.has("effect"):
		Combat.current.fx.play(item.effect, { "at": at, "dir": Vector2.from_angle(randf() * TAU), "radius": 80.0 })
	elif item.has("enemy"):
		var e: Enemy = Enemy.new()
		e.def = item.enemy
		e.position = at
		enemies.add_child(e)
	else:
		var target: Enemy = _enemy_at(at)
		if target != null:
			Combat.current.apply_status(target, item.status)
	get_viewport().set_input_as_handled()


func _enemy_at(at: Vector2) -> Enemy:
	var best: Enemy = null
	var bd: float = 12.0
	for e: Node in enemies.get_children():
		var en: Enemy = e as Enemy
		if en != null and en.alive():
			var d: float = at.distance_to(en.position) - en.def.radius
			if d < bd:
				bd = d
				best = en
	return best


func _clear_enemies() -> void:
	for e: Node in enemies.get_children():
		e.queue_free()


static func _tres_in(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".tres"):
			out.append(dir.path_join(f))
	return out


# ---------------- the left panel ----------------

func _build_overlay() -> void:
	var box: VBoxContainer = $Overlay/Panel/Margin/Box
	_title = Label.new()
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.custom_minimum_size.x = 300
	box.add_child(_title)

	_pick = OptionButton.new()
	for path: String in _weapon_paths:
		_pick.add_item(path.get_file().get_basename())
	_pick.item_selected.connect(func(i: int) -> void: _use(load(_weapon_paths[i])))
	box.add_child(_row("Weapon", _pick))

	var auto: CheckBox = CheckBox.new()
	auto.text = "Auto-fire"
	auto.button_pressed = auto_fire
	auto.toggled.connect(func(on: bool) -> void:
		auto_fire = on
		_apply_auto())
	box.add_child(auto)

	var mw: CheckBox = CheckBox.new()
	mw.text = "Music weapons"
	mw.tooltip_text = "On: the music-based weapon sounds (MW). Off: each weapon's own."
	mw.button_pressed = Tune.music_weapons
	mw.toggled.connect(func(on: bool) -> void:
		Tune.music_weapons = on
		Sfx.stop_all())
	box.add_child(mw)

	var charge: OptionButton = OptionButton.new()
	for label: String in ["Tap", "Half charge", "Full charge"]:
		charge.add_item(label)
	charge.select(charge_choice)
	charge.item_selected.connect(func(i: int) -> void:
		charge_choice = i
		_apply_auto())
	_charge_row = _row("Release", charge)
	box.add_child(_charge_row)

	var path: CheckBox = CheckBox.new()
	path.text = "Trajectory"
	path.button_pressed = true
	path.toggled.connect(func(on: bool) -> void: trajectory.visible = on)
	box.add_child(path)

	var fly: CheckBox = CheckBox.new()
	fly.text = "Fly"
	fly.tooltip_text = "Free the player to fly about (the occlusion spot is down to the right); off: it stays where it is."
	fly.toggled.connect(func(on: bool) -> void:
		player.fixed = not on
		player._fixed_at = player.position)
	box.add_child(fly)

	var click: OptionButton = OptionButton.new()
	for item: Dictionary in _click_items:
		click.add_item(item.label)
	click.item_selected.connect(func(i: int) -> void: _click = i)
	box.add_child(_row("Click", click))

	var buttons: HBoxContainer = HBoxContainer.new()
	var clear: Button = Button.new()
	clear.text = "Clear enemies"
	clear.pressed.connect(_clear_enemies)
	buttons.add_child(clear)
	var surge: Button = Button.new()
	surge.text = "Surge now"
	surge.pressed.connect(func() -> void: Combat.current.surge.start())
	buttons.add_child(surge)
	box.add_child(buttons)

	_status = Label.new()
	_status.text = "Save a weapon's .tres to reload it here."
	_status.modulate = Color(1, 1, 1, 0.6)
	box.add_child(_status)


func _row(label: String, control: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var l: Label = Label.new()
	l.text = label
	l.custom_minimum_size.x = 96
	row.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row


# ---------------- the Loadout panel (right) ----------------

func _build_loadout() -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -250.0
	panel.offset_right = -12.0
	panel.offset_top = 12.0
	panel.offset_bottom = -12.0
	$Overlay.add_child(panel)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)

	_header(box, "Heavy (L)")
	var heavies: OptionButton = OptionButton.new()
	var heavy_paths: Array[String] = HeavyDef.paths()
	for path: String in heavy_paths:
		heavies.add_item((load(path) as HeavyDef).name)
	heavies.select(heavy_paths.find(heavy.heavy.resource_path) if heavy.heavy != null else -1)
	heavies.item_selected.connect(func(i: int) -> void: heavy.heavy = load(heavy_paths[i]))
	box.add_child(heavies)

	for slot: int in [WeaponDef.Slot.PRIMARY, WeaponDef.Slot.SPECIAL]:
		_header(box, "Primaries (up to %d)" % Tune.primaries_max if slot == WeaponDef.Slot.PRIMARY
			else "Specials (up to %d)" % Tune.specials_max)
		for path: String in _weapon_paths:
			var w: WeaponDef = load(path)
			if w.slot != slot:
				continue
			var cb: CheckBox = CheckBox.new()
			cb.text = w.name
			cb.toggled.connect(func(on: bool) -> void: _toggle(path, on))
			box.add_child(cb)
			_boxes[path] = cb

	_header(box, "Relics (copies)")
	for path: String in _tres_in(RELICS_DIR):
		var r: RelicDef = load(path)
		var id: StringName = StringName(path.get_file().get_basename())
		var row: HBoxContainer = HBoxContainer.new()
		var l: Label = Label.new()
		l.text = r.name
		l.tooltip_text = r.caption
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var n: SpinBox = SpinBox.new()
		n.max_value = 9
		n.value = Run.relics.get(id, 0)
		n.value_changed.connect(func(v: float) -> void:
			if v > 0:
				Run.relics[id] = int(v)
			else:
				Run.relics.erase(id))
		row.add_child(n)
		box.add_child(row)


func _header(box: VBoxContainer, text: String) -> void:
	var l: Label = Label.new()
	l.text = text
	l.modulate = Color(1, 1, 1, 0.6)
	box.add_child(l)


func _toggle(path: String, on: bool) -> void:
	var w: WeaponDef = load(path)
	var list: Array[WeaponDef] = _primaries if w.slot == WeaponDef.Slot.PRIMARY else _specials
	if on and not _has(list, path):
		list.append(w)
	elif not on:
		list.assign(list.filter(func(x: WeaponDef) -> bool: return x.resource_path != path))
	weapon = null
	_apply()
