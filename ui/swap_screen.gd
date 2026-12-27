extends CanvasLayer
## Autoload `SwapScreen`: you're taking a weapon or summon and its slots are full. The game pauses
## and shows the new one over the three you hold; pick the one it replaces (its whole stack goes),
## or keep what you have. Mouse, keys (arrows and Enter, Escape to keep) or a pad (A, B).

const INK: Color = Color("#0b0a12")
const CREAM: Color = Color("#ece4d0")
const DIM: Color = Color("#9a92ae")
const SUPER_CLASS: String = "SuperRecipe"

var _root: Control
var _box: VBoxContainer


func _ready() -> void:
	layer = 7  # over everything, like the P screen
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_open() -> bool:
	return _root != null


## Ask what `w` (n copies) replaces. `on_pick` gets the one to give up; it isn't called if you
## keep what you have.
func open(w: WeaponDef, n: int, on_pick: Callable) -> void:
	if is_open():
		return
	get_tree().paused = true
	Sfx.play(&"ui_open")
	_build(w, n, on_pick)


func close() -> void:
	if not is_open():
		return
	_root.queue_free()
	_root = null
	get_tree().set_deferred(&"paused", false)  # (the press that closed it mustn't reach the room)


func _input(event: InputEvent) -> void:
	if is_open() and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("back")):
		Sfx.play(&"ui_close")
		close()
		get_viewport().set_input_as_handled()


## The super these summons make, or "" while the game has none (SuperRecipe, plans/super-attacks.md).
static func super_title(specials: Array[WeaponDef], copies: Array[int]) -> String:
	for c: Dictionary in ProjectSettings.get_global_class_list():
		if c["class"] == SUPER_CLASS:
			var recipe: Variant = (load(c["path"]) as Script).call(&"of", specials, copies)
			return str(recipe.call(&"title")) if recipe != null else "Surge"
	return ""


## The super you'd have with `w` (n copies) in place of `old`.
static func super_after(old: WeaponDef, w: WeaponDef, n: int) -> String:
	var specials: Array[WeaponDef] = []
	var copies: Array[int] = []
	for s: WeaponDef in Run.specials:
		if s != old:
			specials.append(s)
			copies.append(Run.copies(s))
	specials.append(w)
	copies.append(n)
	return super_title(specials, copies)


func _build(w: WeaponDef, n: int, on_pick: Callable) -> void:
	var summon: bool = w.slot == WeaponDef.Slot.SPECIAL
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(INK, 0.82)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 22)
	center.add_child(_box)
	_label("NEW %s" % DungeonOffer.kind(w), 16, DIM)
	_label(DungeonOffer.label(w, n), 40, w.main_color().lerp(Color.WHITE, 0.25))
	_label("Your %s slots are full. Which one does it replace?" % ("summon" if summon else "weapon"), 20, CREAM)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	_box.add_child(row)
	var first: Button
	for old: WeaponDef in Run.slots_for(w):
		var b: Button = _card(old, super_after(old, w, n) if summon else "")
		b.pressed.connect(func() -> void:
			close()
			on_pick.call(old))
		row.add_child(b)
		if first == null:
			first = b
	var keep: Button = Button.new()
	keep.text = "Keep what I have"
	keep.custom_minimum_size = Vector2(260, 48)
	keep.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	keep.add_theme_font_size_override("font_size", 18)
	keep.pressed.connect(func() -> void:
		Sfx.play(&"ui_close")
		close())
	_box.add_child(keep)
	_label("The one you give up stays here until you leave the dungeon.", 14, DIM)
	first.grab_focus()


func _label(text: String, size: int, color: Color, into: Control = null) -> void:
	var l: Label = Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if into != null else TextServer.AUTOWRAP_OFF
	(into if into != null else _box).add_child(l)


## One you hold: its name and stack, what giving it up costs, and the super you'd be left with.
func _card(old: WeaponDef, super_name: String) -> Button:
	var had: int = Run.copies(old)
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(270, 190)
	for s: String in ["normal", "hover", "focus", "pressed"]:
		var bg: StyleBoxFlat = StyleBoxFlat.new()
		bg.bg_color = Color("#1d1930") if s == "normal" else Color("#2c2648")
		bg.draw_center = s != "focus"
		bg.border_color = old.main_color() if s == "normal" else CREAM
		bg.set_border_width_all(2 if s == "normal" else 4)
		bg.set_corner_radius_all(6)
		b.add_theme_stylebox_override(s, bg)
	var col: VBoxContainer = VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(col)
	_label(DungeonOffer.label(old, had), 23, CREAM, col)
	_label("Lose it" if had == 1 else "Lose all %d" % had, 15, Color("#ff7a8a"), col)
	if super_name != "":
		_label("Super: " + super_name, 15, DIM, col)
	return b
