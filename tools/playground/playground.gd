class_name Playground
extends Room
## The weapon playground: the player sits in the middle firing `weapon`; click to place enemies.
## When the weapon's .tres (or a projectile .tres it links to) is saved, it reloads within half a
## second, so inspector changes show while it keeps firing. Run it with F6.

const WATCH_EVERY: float = 0.5
const WEAPONS_DIR: String = "res://content/weapons"
const ENEMIES_DIR: String = "res://content/enemies"
const CHARGES: Array[float] = [0.0, 0.5, 1.0]

## The weapon to try. Drop any weapon .tres here (or pick one in the overlay while it runs).
@export var weapon: WeaponDef
@export var auto_fire: bool = true
## Special release charge for auto-fire: 0 tap, 1 half, 2 full.
@export_range(0, 2) var charge_choice: int = 2

var _watch: Dictionary = {}  ## path → modified time
var _watch_t: float = 0.0
var _place: EnemyDef
var _enemy_defs: Array[EnemyDef] = []
var _weapon_paths: Array[String] = []
var _status: Label
var _title: Label
var _charge_row: Control
var _pick: OptionButton

@onready var player: Player = $Player
@onready var primary: PrimarySlot = $Player/PrimarySlot
@onready var special: SpecialSlot = $Player/SpecialSlot
@onready var enemies: Node2D = $Enemies
@onready var trajectory: Node2D = $Trajectory


func _ready() -> void:
	show_hud = false
	super._ready()
	player.position = size / 2.0
	player._fixed_at = player.position
	trajectory.player = player
	for path: String in _tres_in(ENEMIES_DIR):
		_enemy_defs.append(load(path))
	_weapon_paths = _tres_in(WEAPONS_DIR)
	_place = _enemy_defs[0] if not _enemy_defs.is_empty() else null
	_build_overlay()
	_use(weapon)


func _process(delta: float) -> void:
	_watch_t += delta
	if _watch_t < WATCH_EVERY or weapon == null:
		return
	_watch_t = 0.0
	for path: String in _watch:
		if FileAccess.get_modified_time(path) != _watch[path]:
			var fresh: WeaponDef = ResourceLoader.load(weapon.resource_path, "", ResourceLoader.CACHE_MODE_REPLACE_DEEP)
			_use(fresh)
			_status.text = "Reloaded %s at %s" % [path.get_file(), Time.get_time_string_from_system()]
			return


## Put a weapon in its slot, set auto-fire, and watch its files.
func _use(w: WeaponDef) -> void:
	weapon = w
	primary.weapons = []
	special.weapons = []
	trajectory.weapon = w
	if w == null:
		return
	if w.slot == WeaponDef.Slot.PRIMARY:
		primary.weapons = [w]
	else:
		special.weapons = [w]
	_apply_auto()
	_title.text = "%s   (%s)" % [w.name, w.resource_path.get_file()]
	_charge_row.visible = w.slot == WeaponDef.Slot.SPECIAL
	_pick.select(_weapon_paths.find(w.resource_path))
	_watch.clear()
	for path: String in _files_of(w):
		_watch[path] = FileAccess.get_modified_time(path)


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


## Click on the playground (not the overlay): place the chosen enemy there.
func _unhandled_input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT or _place == null:
		return
	var e: Enemy = Enemy.new()
	e.def = _place
	e.position = get_viewport().get_canvas_transform().affine_inverse() * mb.position
	enemies.add_child(e)
	get_viewport().set_input_as_handled()


func _clear_enemies() -> void:
	for e: Node in enemies.get_children():
		e.queue_free()


static func _tres_in(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".tres"):
			out.append(dir.path_join(f))
	return out


# ---------------- overlay ----------------

func _build_overlay() -> void:
	var box: VBoxContainer = $Overlay/Panel/Margin/Box
	_title = Label.new()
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

	var place: OptionButton = OptionButton.new()
	for d: EnemyDef in _enemy_defs:
		place.add_item(d.name)
	place.item_selected.connect(func(i: int) -> void: _place = _enemy_defs[i])
	box.add_child(_row("Click places", place))

	var clear: Button = Button.new()
	clear.text = "Clear enemies"
	clear.pressed.connect(_clear_enemies)
	box.add_child(clear)

	_status = Label.new()
	_status.text = "Save the weapon's .tres to reload it here."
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
