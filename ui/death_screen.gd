extends CanvasLayer
## Autoload `DeathScreen`. When the player dies: the world fades out (a placeholder for Pon's pull-back), then Retry or
## Return. Either ends the run. Retry reloads this room; Return goes to the main scene. In a wave
## room (one with a WaveSpawner), Retry keeps the loadout (primaries, specials, heavy), so the wave
## starts over with the same kit. In a dungeon the whole chain is over: Retry (New run) starts a fresh
## one from dungeon 1.
## Pauses the game meanwhile.

const FADE: float = 0.6

var _shade: ColorRect
var _box: VBoxContainer
var _title: Label
## It was a dungeon run that ended.
var _dungeon: bool = false


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.color = Color(0.03, 0.02, 0.05, 0.0)
	add_child(_shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_box = VBoxContainer.new()
	_box.modulate.a = 0.0
	center.add_child(_box)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(_title)
	_box.add_child(_button("Retry", _retry))
	_box.add_child(_button("Return", _return))
	Events.player_died.connect(_on_died)


func _button(text: String, on_press: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.pressed.connect(on_press)
	return b


func _on_died() -> void:
	# (Dungeon hears it too, and ends the run; so ask the room, not Dungeon.active.)
	var scene: Node = get_tree().current_scene
	_dungeon = scene != null and not scene.find_children("*", "DungeonRoom", true, false).is_empty()
	_title.text = "You fell in dungeon %d." % Dungeon.number if _dungeon else "You fell."
	(_box.get_child(1) as Button).text = "New run" if _dungeon else "Retry"
	visible = true
	get_tree().paused = true
	var t: Tween = create_tween()
	t.tween_property(_shade, "color:a", 0.85, FADE)
	t.tween_property(_box, "modulate:a", 1.0, 0.25)
	t.tween_callback(func() -> void: (_box.get_child(1) as Button).grab_focus())


func _retry() -> void:
	if _dungeon:
		_leave()
		Dungeon.start()
		return
	var keep: bool = _wave_room()
	var kit: Dictionary = Run.to_save()
	_leave()
	if keep:
		kit.relics = {}
		kit.surge = 0.0
		Run.from_save(kit)
	get_tree().reload_current_scene()


func _wave_room() -> bool:
	var scene: Node = get_tree().current_scene
	return scene != null and not scene.find_children("*", "WaveSpawner", true, false).is_empty()


func _return() -> void:
	_leave()
	get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))


func _leave() -> void:
	visible = false  # (an autoload: it outlives the room, so it resets itself)
	_shade.color.a = 0.0
	_box.modulate.a = 0.0
	get_tree().paused = false
	Run.end()
	Progress.save_file()
