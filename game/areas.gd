extends CanvasLayer
## Travel between rooms (autoload `Areas`; port of the JS loadScene, game.js go/fade and
## interact.js). Standing in an exit, or near an NPC or a thing you can use, shows a prompt; Use
## goes, talks (the talk box, the world holding still) or uses the thing.
## Going fades out, loads the room's scene, puts you at the entrance the exit names (or the room's
## first), then fades in. Your health comes along; Progress remembers the room and entrance and
## saves on every room change. F8 opens a list of every room (a debug picker).

## A room was entered (after its pieces are ready and the player is placed).
signal entered(room: Area)

const FADE_OUT: float = 0.18
const FADE_IN: float = 0.25
## The prompt fades in over 0.2 s and out over 0.1 s, like the old balloon.
const PROMPT_IN: float = 0.2
const PROMPT_OUT: float = 0.1
## Opened when the world has no rooms yet.
const PLAYGROUND: String = "res://tools/playground/playground.tscn"

var world: WorldDef
## Something you can use right now: { kind: "door" / "edge" / "npc" / "thing" / "use", node, label }.
var focus: Dictionary = {}
## Use has a target this frame (an exit, NPC or thing in reach, or the talk box open).
var can_use: bool = false
var _going: bool = false
var _hp: int = -1  ## health carried into the next room (-1: none)
var _prompt_alpha: float = 0.0
var _shade: ColorRect
var _bubble: Node2D
var _picker: ItemList
var _talk: TalkBox


func _ready() -> void:
	layer = 6  # over the HUD and the death screen
	process_mode = Node.PROCESS_MODE_ALWAYS
	world = WorldDef.load_world()
	_shade = ColorRect.new()
	_shade.color = Color(0, 0, 0, 0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_bubble = Node2D.new()
	_bubble.draw.connect(_draw_prompt)
	add_child(_bubble)
	_talk = TalkBox.new()
	# Deferred: the press that closed it (pad A is also special, B also beast) mustn't reach the
	# room, which would otherwise unpause and read it as just pressed this same tick.
	_talk.closed.connect(func() -> void: get_tree().set_deferred(&"paused", false))
	add_child(_talk)


## Open the talk box: who = { id, name, color, lines, at, and
## optionally portrait, portrait_align, portrait_scale }. Remembers that you talked
## ("talked:<room>:<id>" in Progress.flags). `after` runs once when the box closes (after the
## unpause).
func talk(who: Dictionary, after: Callable = Callable()) -> void:
	var p: Player = _player()
	var room: Area = Area.current(p) if p != null else null
	if room != null:
		Progress.flags["talked:%s:%s" % [room.id, who.id]] = true
	var side: StringName = &"right" if p == null or (who.at as Vector2).x >= p.position.x else &"left"
	get_tree().paused = true
	if after.is_valid():
		_talk.closed.connect(func() -> void: after.call_deferred(), CONNECT_ONE_SHOT)
	_talk.start(who, side)


func talking() -> bool:
	return _talk.is_open()


## Into the world: the saved room, else the world's start, else its first room. An old save naming a
## room that's gone lands there too. With no rooms at all (a fresh world) it opens the playground.
## You arrive with full health. A saved dungeon run stays saved.
func start() -> void:
	if _going:
		return
	DungeonRun.leave()
	var id: StringName = start_room(world, StringName(Progress.room))
	if id != StringName(Progress.room):
		Progress.at = ""
	Progress.room = String(id)
	var path: String = WorldDef.scene_path(id) if id != &"" else PLAYGROUND
	if id == &"":
		push_warning("Areas: the world has no areas yet; opening the playground")
	_travel(func() -> Error: return get_tree().change_scene_to_file(path), Callable(), false)


## Where to start: `saved` if the world has it, else the world's start, else its first room, else
## none (&"").
static func start_room(w: WorldDef, saved: StringName) -> StringName:
	if saved != &"" and w.has_room(saved):
		return saved
	if w.has_room(w.start):
		return w.start
	return w.order[0] if not w.order.is_empty() else &""


## Go to a room, arriving at entrance `at` (empty: its first).
func go(to: StringName, at: StringName = &"") -> void:
	if _going:
		return
	if not world.has_room(to):
		push_warning("Areas: no area \"%s\"" % to)
		return
	_travel(func() -> Error: return get_tree().change_scene_to_file(WorldDef.scene_path(to)), func() -> void:
		DungeonRun.leave()
		Progress.room = String(to)
		Progress.at = String(at))


## Go to a scene that isn't one of the world's areas (a dungeon room): the same fade, and your health
## comes along, but your place in the world stays what it was. `changed` runs once this one is left.
func go_scene(scene: PackedScene, changed: Callable = Callable()) -> void:
	if not _going:
		_travel(func() -> Error: return get_tree().change_scene_to_packed(scene), changed)


## Between two areas now.
func going() -> bool:
	return _going


## Fade out, `change` the scene, fade in. `changed` runs once the change is under way: the new area
## reads Progress during arrival, before scene_changed fires. Your health comes along if `keep_hp`.
func _travel(change: Callable, changed: Callable, keep_hp: bool = true) -> void:
	_going = true
	Sfx.play(&"travel")
	var p: Player = _player()
	var carried_hp: int = p.hp if p != null and keep_hp else -1
	var tree: SceneTree = get_tree()
	var was_paused: bool = tree.paused
	tree.paused = true
	var t: Tween = create_tween()
	t.tween_property(_shade, "color:a", 1.0, FADE_OUT)
	await t.finished
	var error: Error = change.call()
	if error == OK:
		if changed.is_valid():
			changed.call()
		_hp = carried_hp
		await tree.scene_changed
		tree.paused = false
	else:
		push_warning("Areas: couldn't open the next area (%s)" % error_string(error))
		tree.paused = was_paused
	t = create_tween()
	t.tween_property(_shade, "color:a", 0.0, FADE_IN)
	await t.finished
	_going = false


## A room asks where its player arrives: the entrance Progress names if this is the room it's
## going to, else the room's first. Also brings the carried health along, marks the room visited
## and saves.
func arrive(room: Area, p: Player) -> Entrance:
	var want: StringName = StringName(Progress.at) if Progress.room == String(room.id) else &""
	var e: Entrance = DungeonRun.arrival(room) if DungeonRun.holds(room) else room.entrance(want)
	if room.id != &"" and world.has_room(room.id):
		Progress.room = String(room.id)
		Progress.at = String(e.id) if e != null else ""
		if not Progress.visited.has(String(room.id)):
			Progress.visited.append(String(room.id))
		Progress.save_file()
	if _hp > 0 and p != null:
		p.hp = mini(_hp, p.max_hp)
	_hp = -1
	focus = {}
	_prompt_alpha = 0.0
	entered.emit.call_deferred(room)
	return e


func _player() -> Player:
	return Combat.current.player if Combat.current != null else null


func _physics_process(delta: float) -> void:
	if _talk.is_open():  # (all Use presses come through here, so one press does one thing)
		can_use = true
		# confirm (pad A / Enter) or Use: next line; back (pad B / Escape): leave.
		if Input.is_action_just_pressed("confirm") or Input.is_action_just_pressed("use"):
			_talk.advance()
		elif Input.is_action_just_pressed("back"):
			_talk.close()
		_prompt_alpha = 0.0
		Redraw.once(_bubble)
		return
	var p: Player = _player()
	var room: Area = Area.current(p) if p != null else null
	var now: Dictionary = {}
	if room != null and not _going and not get_tree().paused and not p.dead and not _talk.is_open():
		now = _find_focus(room, p)
	can_use = not now.is_empty() or _going
	if not now.is_empty():
		focus = now
	_prompt_alpha = move_toward(_prompt_alpha, 1.0 if not now.is_empty() else 0.0,
		delta / (PROMPT_IN if not now.is_empty() else PROMPT_OUT))
	if now.is_empty() and _prompt_alpha == 0.0:
		focus = {}
	Redraw.once(_bubble)
	if not now.is_empty() and Input.is_action_just_pressed("use") and get_tree().paused == false:
		_use(now)


## What you could use from here: an exit you're standing in, else the nearest NPC or usable thing
## in range.
func _find_focus(room: Area, p: Player) -> Dictionary:
	var exit: Exit
	var exit_priority: int = 0
	for n: Node in room.get_tree().get_nodes_in_group(&"exit"):
		var candidate: Exit = n
		if Area.current(candidate) != room or not candidate.touches(p.global_position, p.radius()):
			continue
		var priority: int = candidate.focus_priority()
		if priority > exit_priority:
			exit = candidate
			exit_priority = priority
	if exit != null:
		return { "kind": "door" if exit.door else "edge", "node": exit, "label": exit.prompt() }
	var best: Dictionary = {}
	var best_d: float = INF
	for n: Node in room.get_tree().get_nodes_in_group(&"npc"):
		var d: float = (n as Node2D).global_position.distance_to(p.position)
		if d < Npc.RANGE and d < best_d:
			best_d = d
			best = { "kind": "npc", "node": n, "label": "Talk" }
	for n: Node in room.get_tree().get_nodes_in_group(&"usable"):  # rest spots (anything with use_range / prompt / use)
		var d: float = (n as Node2D).global_position.distance_to(p.position)
		if d < float(n.call(&"use_range")) and d < best_d:
			best_d = d
			best = { "kind": "use", "node": n, "label": str(n.call(&"prompt")) }
	if Combat.current != null:
		for t: Thing in Combat.current.things:
			var d: float = t.global_position.distance_to(p.position)
			if t.usable() and d < t.def.prompt_range and d < best_d:
				best_d = d
				best = { "kind": "thing", "node": t, "label": t.def.prompt }
	return best


func _use(f: Dictionary) -> void:
	if f.kind == "door" or f.kind == "edge":
		var x: Exit = f.node
		go(x.to, x.at)
	elif f.kind == "npc":
		(f.node as Npc).talk()
	elif f.kind == "thing":
		(f.node as Thing).use()
	elif f.kind == "use":
		f.node.call(&"use")


# ---------------- the prompt bubble ("E  Go"), a fixed size on screen ----------------

func _draw_prompt() -> void:
	if focus.is_empty() or _prompt_alpha <= 0.0 or not is_instance_valid(focus.node):
		return
	var p: Player = _player()
	if p == null:
		return
	var ct: Transform2D = get_viewport().get_canvas_transform()
	var node: Node2D = focus.node
	var anchor: Vector2
	if focus.kind == "door":  # above the door
		var x: Exit = node
		anchor = ct * (x.global_position + Vector2(x.size.x / 2.0, 0.0)) - Vector2(0, 8)
	elif focus.kind == "edge":  # above the player
		anchor = ct * p.global_position - Vector2(0, 3.0 * p.radius() * ct.get_scale().y + 6.0)
	else:  # over its head
		anchor = ct * node.global_position - Vector2(0, 30.0 * ct.get_scale().y)
	anchor.y -= (1.0 - _prompt_alpha) * 6.0
	var font: Font = ThemeDB.fallback_font
	var size: int = 14
	var text: String = String(focus.label)
	var key: String = _use_key()
	var tw: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var kw: float = font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 8.0
	var pad: float = 7.0
	var h: float = 26.0
	var w: float = kw + pad * 3.0 + tw
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var bx: float = clampf(anchor.x - w / 2.0, 8.0, vp.x - 8.0 - w)
	var by: float = maxf(anchor.y - h, 8.0)
	var a: float = _prompt_alpha
	var cream: Color = Color("#ece4d0")
	_bubble.draw_rect(Rect2(bx, by, w, h), Color(0.043, 0.039, 0.07, 0.92 * a))
	_bubble.draw_rect(Rect2(bx, by, w, h), Color(cream, a), false, 1.5)
	var tx: float = clampf(anchor.x, bx + 8.0, bx + w - 8.0)
	_bubble.draw_colored_polygon(PackedVector2Array([Vector2(tx - 5, by + h), Vector2(tx, by + h + 6), Vector2(tx + 5, by + h)]), Color(cream, a))
	_bubble.draw_rect(Rect2(bx + pad, by + 4.0, kw, h - 8.0), Color(cream, a))
	_bubble.draw_string(font, Vector2(bx + pad + 4.0, by + h / 2.0 + 5.0), key, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.043, 0.039, 0.07, a))
	_bubble.draw_string(font, Vector2(bx + pad * 2.0 + kw, by + h / 2.0 + 5.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(cream, a))


## The key shown in the prompt (its button on a pad).
func _use_key() -> String:
	return InputNames.short(&"use")


func _input(event: InputEvent) -> void:
	InputNames.note(event)


# ---------------- F8: every room (a debug picker) ----------------

func _unhandled_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F8:
		_toggle_picker()
		get_viewport().set_input_as_handled()


func _toggle_picker() -> void:
	if _picker != null:
		_close_picker()
		return
	_picker = ItemList.new()
	_picker.position = Vector2(40, 60)
	_picker.size = Vector2(360, 560)
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.043, 0.039, 0.07, 0.96)
	bg.border_color = Color("#ece4d0")
	bg.set_border_width_all(1)
	bg.set_content_margin_all(6)
	_picker.add_theme_stylebox_override(&"panel", bg)
	_picker.add_item("  >> New dungeon run")
	for id: StringName in world.order:
		var visited: bool = Progress.visited.has(String(id))
		_picker.add_item(("• " if visited else "  ") + String(id))
	_picker.item_activated.connect(func(i: int) -> void:
		_close_picker()
		if i == 0:
			DungeonRun.begin()
		else:
			go(world.order[i - 1]))
	add_child(_picker)
	_picker.grab_focus()
	_picker.select(world.order.find(StringName(Progress.room)) + 1)
	get_tree().paused = true


func _close_picker() -> void:
	_picker.queue_free()
	_picker = null
	get_tree().paused = false
