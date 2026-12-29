class_name WorkshopDemo
extends Area
## Demo: the Workshop's running half (WS2: the weapons bench, grown from the playground; WS-R1: walls,
## a free camera, pause, dragging). A fixed player fires at a row of dummies inside four walls. The
## arena is the view at its fit zoom, so the walls sit on the view's edges; it follows the window (or
## the embedded Game view) as it resizes, rebuilding the walls and the camera's limits.
## The Workshop tab launches it (play_custom_scene) and drives it over the debugger
## ("workshop:<name>" messages; the tab's end is addons/workshop/bridge.gd):
##   setup { weapon, extras[], beast, relics{}, auto, charge, enemy, count, shape, distance, time_scale,
##           paused, surge, trajectory, click{kind, path}, rows, brains, trace }   (all at once; resets the numbers)
##   pause [on], step, surge [on], fit, reset, ping, mute [on], music_weapons [on],
##   effect { path, args }  (the saved file, at the row)
##   spawn { path, n }, clear, tune { path, def{}, brain{} }  (the enemy workspace: its enemies,
##   tuned live from the tab's unsaved values)
## and sends back hello, pong, state { paused, surge } (on every change) and stats { bench{},
## frame_ms, fps } four times a second.
## Surge is on only while the Workshop says so (no meter, no pickups, no 6 s limit).
## In Demo: wheel or pinch zooms toward the cursor, middle-drag, Space-drag or two-finger scroll pans,
## 0 / Home fits the walls again, P pauses, . steps one physics frame while paused, and the player
## and the enemies can be dragged (paused or not). The player can't die here.
## Saved weapon files (and the projectiles they use) reload within half a second.
## Run on its own (F6), it benches the Spread.

const CHARGES: Array[float] = [0.0, 0.5, 1.0]
const STATS_EVERY: float = 0.25
const WATCH_EVERY: float = 0.5
const RESPAWN_AFTER: float = 0.6
## World units per view pixel at fit (1280 × 720 → 2400 × 1350, the bench's old size).
const UNITS: float = 1.875
const WALL: float = 24.0  ## wall thickness, world units
const WALL_COLOR: Color = Color(0.85, 0.82, 0.92, 0.18)
const PICK_PX: float = 10.0  ## how close (in screen pixels) a press must be to grab a body
const DEFAULT: Dictionary = {
	"weapon": "", "extras": [], "beast": "", "relics": {}, "auto": true, "charge": 2,
	"enemy": "res://content/enemies/dummy.tres", "count": 5, "shape": "wall", "distance": 450.0, "time_scale": 1.0,
	"paused": false, "surge": false, "trajectory": true, "click": {}, "rows": true, "brains": true, "trace": true,
}
const TRACE_POINTS: int = 90

var _config: Dictionary = DEFAULT.duplicate(true)
## The bench: { player, trajectory, row: Array[Enemy], stats, weapons, next_row, shots0 }
var _lane: Dictionary = {}
var _t: float = 0.0
var _stats_t: float = 0.0
var _watch: Dictionary = {}  ## path → modified time
var _watch_t: float = 0.0
var _label: Label
var _lab: Array = []  ## enemies the enemy workspace spawned (some may be freed)
var _trails: Dictionary = {}  ## Enemy → PackedVector2Array (the trace)
var _trace: Node2D
var _walls: Node2D
var _laid_out: bool = false
var _drag: Node2D  ## the player or an enemy being dragged
var _drag_off: Vector2
var _drag_to: Vector2
var _drag_moved: bool = false
var _press_at: Vector2
var _panning: bool = false
var _space: bool = false
var _surge_drop: float = 0.0  ## Tune's, while Demo has it at 0

@onready var enemies: Node2D = $Enemies
@onready var cam: DemoView = $Camera


func _ready() -> void:
	show_hud = false
	super._ready()
	_surge_drop = Tune.surge_drop
	Tune.surge_drop = 0.0  # no Surge pickups: the Workshop's toggle is the only Surge (put back on exit)
	var p: Player = $Player
	p._fixed_at = p.position
	var tr: Node2D = $Trajectory
	tr.set(&"player", p)
	_lane = { "player": p, "trajectory": tr, "row": [], "stats": BenchStats.new(), "weapons": [], "next_row": 0.0,
		"shots0": 0 }
	_walls = Node2D.new()
	_walls.z_index = 40
	_walls.draw.connect(_draw_walls)
	add_child(_walls)
	_label = Label.new()
	_label.position = Vector2(16, 12)
	$Overlay.add_child(_label)
	_trace = Node2D.new()
	_trace.z_index = 50
	_trace.draw.connect(_draw_trace)
	add_child(_trace)
	Events.hit.connect(_on_hit)
	Events.kill.connect(_on_kill)
	get_viewport().size_changed.connect(_layout)
	_layout()
	if EngineDebugger.is_active():
		EngineDebugger.register_message_capture("workshop", _on_message)
		EngineDebugger.send_message("workshop:hello", [OS.get_name()])
	else:
		_config.weapon = "res://content/weapons/spread.tres"
	_apply()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	Tune.surge_drop = _surge_drop
	if EngineDebugger.is_active() and EngineDebugger.has_capture("workshop"):
		EngineDebugger.unregister_message_capture("workshop")


# ---------------- messages ----------------

func _on_message(message: String, data: Array) -> bool:
	# (only the toggles carry a bool; setup's first item is a Dictionary, which bool() can't take)
	var on: bool = not data.is_empty() and data[0] is bool and data[0]
	match message.trim_prefix("workshop:"):
		"ping":
			EngineDebugger.send_message("workshop:pong", [data[0] if not data.is_empty() else 0, _frame_ms(),
				Engine.get_frames_per_second()])
		"setup":
			if not data.is_empty() and data[0] is Dictionary:
				var c: Dictionary = DEFAULT.duplicate(true)
				c.merge(data[0], true)
				_config = c
				_apply()
		"pause":
			set_paused(on)
		"step":
			step()
		"surge":
			set_surge(on)
		"fit":
			cam.fit()
		"reset":
			_reset()
		"open":
			pass  # what the tab has open; nothing to do yet
		"effect":
			if not data.is_empty() and data[0] is Dictionary:
				_play_effect(data[0])
		"spawn":
			if not data.is_empty() and data[0] is Dictionary:
				_spawn_lab(str(data[0].get("path", "")), int(data[0].get("n", 1)))
		"clear":
			_clear_lab()
		"mute":
			if not data.is_empty():  # the tab's toggle; not saved, so the game's setting stays
				Sfx.muted = on
				AudioServer.set_bus_mute(0, Sfx.muted)
		"music_weapons":
			if not data.is_empty():  # the tab's toggle (old/new weapon sounds); not saved
				Tune.music_weapons = on
				Sfx.stop_all()
		"tune":
			if not data.is_empty() and data[0] is Dictionary:
				_tune(data[0])
		_:
			return false
	return true


func _send_stats() -> void:
	var out: Dictionary = { "frame_ms": _frame_ms(), "fps": Engine.get_frames_per_second() }
	var s: BenchStats = _lane.stats
	var p: Player = _lane.player
	s.shots = p.primary.shots + p.special.shots - int(_lane.shots0)
	out["bench"] = s.summary(_t)
	EngineDebugger.send_message("workshop:stats", [out])


## Pause and Surge, back to the tab (its toggles follow Demo, so they're right after a relaunch).
func _send_state() -> void:
	if EngineDebugger.is_active():
		EngineDebugger.send_message("workshop:state", [{ "paused": bool(_config.paused), "surge": bool(_config.surge) }])


static func _frame_ms() -> float:
	return (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0


# ---------------- pause, step, Surge ----------------

func set_paused(on: bool) -> void:
	_config.paused = on
	_apply_time()
	_send_state()
	_say()


func _apply_time() -> void:
	Engine.time_scale = 0.0 if _config.paused else clampf(float(_config.time_scale), 0.05, 4.0)


## One physics frame forward, then paused again (only while paused).
func step() -> void:
	if not _config.paused:
		return
	Engine.time_scale = 1.0
	await get_tree().physics_frame
	if is_inside_tree():
		_apply_time()


## Surge on holds it for as long as it's on; off ends it at once.
func set_surge(on: bool) -> void:
	_config.surge = on
	_hold_surge()
	_send_state()


func _hold_surge() -> void:
	var s: Surge = Combat.current.surge if Combat.current != null else null
	if s == null:
		return
	if _config.surge:
		if not Run.surging:
			s.start()
		s.time_left = Tune.surge_time * (1.0 + Run.stat(&"surge_time"))  # never runs out
	else:
		if Run.surging:  # Surge's own hard stop
			Run.surging = false
			s.time_left = 0.0
			Events.surge_end.emit()
		Run.surge = 0.0  # the meter never fills here


# ---------------- the arena ----------------

## The arena is the view at fit: walls on its edges, the camera's limits, the bodies kept inside.
func _layout() -> void:
	var s: Vector2 = DemoView.arena_for(get_viewport().get_visible_rect().size, UNITS)
	size = s
	solids = Solids.new()
	for r: Rect2 in DemoView.wall_rects(s, WALL):
		solids.add(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]))
	solids.bake(s)
	$Grid.set(&"size", s)
	_walls.queue_redraw()
	cam.set_arena(s)
	var p: Player = _lane.player
	if not _laid_out:
		p.position = Vector2(s.x * 0.2, s.y * 0.5)
		_laid_out = true
	_move_body(p, p.position)
	for n: Node in enemies.get_children():
		var e: Enemy = n as Enemy
		if e != null and e.def != null:
			_move_body(e, e.position)


func _draw_walls() -> void:
	for r: Rect2 in DemoView.wall_rects(size, WALL):
		_walls.draw_rect(r, WALL_COLOR)


func _radius(body: Node2D) -> float:
	if body is Enemy:
		return (body as Enemy).def.radius if (body as Enemy).def != null else 8.0
	return 12.0


## Put a body somewhere inside the walls, still: no velocity, and an enemy's home moves with it.
func _move_body(body: Node2D, at: Vector2) -> void:
	var p: Vector2 = DemoView.inside(at, _radius(body), size, WALL)
	body.position = p
	if body is Player:
		(body as Player)._fixed_at = p
		(body as Player).velocity = Vector2.ZERO
	elif body is Enemy:
		(body as Enemy).vel = Vector2.ZERO
		(body as Enemy).home = p
	body.reset_physics_interpolation()


## Every enemy stays inside the walls (brains that steer themselves ignore the walls otherwise).
func _keep_inside() -> void:
	for n: Node in enemies.get_children():
		var e: Enemy = n as Enemy
		if e == null or e == _drag or e.def == null:
			continue
		var p: Vector2 = DemoView.inside(e.position, e.def.radius, size, WALL)
		if p != e.position:
			e.position = p


# ---------------- setup ----------------

## Put the config in place: weapons, Beast attack, relics, auto-fire, time, Surge; rebuild the row; zero the numbers.
func _apply() -> void:
	var c: Dictionary = _config
	_apply_time()
	Run.relics.clear()
	for id: Variant in c.relics:
		if int(c.relics[id]) > 0:
			Run.relics[StringName(id)] = int(c.relics[id])
	var beast: BeastDef = _load(c.beast) as BeastDef
	var main: WeaponDef = _load(c.weapon) as WeaponDef
	var ws: Array[WeaponDef] = []
	if main != null:
		ws.append(main)
	for path: Variant in c.extras:
		var w: WeaponDef = _load(str(path)) as WeaponDef
		if w != null and not ws.has(w) and WeaponDef.can_add(ws, w):
			ws.append(w)
	_lane.weapons = ws
	var p: Player = _lane.player
	var prim: Array[WeaponDef] = []
	var spec: Array[WeaponDef] = []
	for w: WeaponDef in ws:
		(prim if w.slot == WeaponDef.Slot.PRIMARY else spec).append(w)
	p.primary.weapons = prim.slice(0, Tune.primaries_max)
	p.special.weapons = spec.slice(0, Tune.specials_max)
	p.primary.auto_fire = c.auto
	p.special.auto_charge = CHARGES[clampi(int(c.charge), 0, 2)] if c.auto else -1.0
	if beast != null:
		p.beast.beast = beast
	var tr: Node2D = _lane.trajectory
	tr.visible = c.trajectory
	tr.set(&"weapon", main)
	_hold_surge()
	_watch_files()
	_reset()
	_send_state()


func _reset() -> void:
	for e: Variant in _lane.row:  # (untyped: some are freed)
		if is_instance_valid(e):
			(e as Node).queue_free()
	_lane.row = []
	_lane.stats = BenchStats.new(_t)
	_lane.shots0 = (_lane.player as Player).primary.shots + (_lane.player as Player).special.shots
	_lane.next_row = _t
	_say()


## Where the row (and the workspaces' spawns and effects) goes: `distance` ahead of the player.
func _ahead() -> Vector2:
	var p: Player = _lane.player
	return DemoView.inside(p.position + Vector2(clampf(float(_config.distance), 60.0, 1800.0), 0.0), 0.0, size, WALL)


## The row: `count` enemies of the chosen kind, as a wall across or a line along the aim.
## Copies of the def that don't respawn: the bench brings the whole row back itself.
func _spawn_row() -> void:
	var def: EnemyDef = _load(_config.enemy) as EnemyDef
	if def == null:
		return
	var d: EnemyDef = def.duplicate()
	var n: int = clampi(int(_config.count), 1, 20)
	var at: Vector2 = _ahead()
	var gap: float = d.radius * 2.6
	var row: Array[Enemy] = []
	for i: int in n:
		var e: Enemy = Enemy.new()
		e.def = d
		e.respawns = false
		var k: float = i - (n - 1) / 2.0
		e.position = DemoView.inside(at + (Vector2(k * gap, 0.0) if _config.shape == "line" else Vector2(0.0, k * gap)),
			d.radius, size, WALL)
		enemies.add_child(e)
		row.append(e)
	_lane.row = row
	(_lane.stats as BenchStats).start_round(_t)


static func _load(path: String) -> Resource:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path)


func _say() -> void:
	if _label == null or _lane.is_empty():
		return
	var ws: PackedStringArray = []
	for w: WeaponDef in _lane.weapons:
		ws.append(w.name)
	var text: String = " + ".join(ws) if not ws.is_empty() else "(nothing)"
	if _config.paused:
		text += "   PAUSED (P: go on, .: one frame)"
	if not EngineDebugger.is_active():
		text += "   (no Workshop link: launch Demo from the Workshop tab)"
	_label.text = text + "\nwheel: zoom   middle / Space drag: pan   0: fit   drag the player or an enemy to move it"


# ---------------- every step ----------------

func _physics_process(delta: float) -> void:
	_t += delta
	var p: Player = _lane.player  # no dying on the bench
	p.hp = p.max_hp
	p.dead = false
	_hold_surge()
	if _drag != null:
		_move_body(_drag, _drag_to)
	_keep_inside()
	_step_lab()
	if not _config.rows:
		for e: Variant in _lane.row:
			if is_instance_valid(e):
				(e as Node).queue_free()
		_lane.row = []
		return
	var stats: BenchStats = _lane.stats
	if stats.in_round():
		var alive: int = 0
		for e: Variant in _lane.row:  # (untyped: the dead are freed)
			if is_instance_valid(e) and (e as Enemy).alive():
				alive += 1
		if alive == 0:
			stats.end_round(_t)
			_lane.next_row = _t + RESPAWN_AFTER
	elif _t >= float(_lane.next_row):
		_spawn_row()


func _process(delta: float) -> void:
	super(delta)
	if _drag != null:
		if is_instance_valid(_drag):
			_move_body(_drag, _drag_to)  # (after the brains: it holds still under the cursor)
		else:
			_drag = null
	var real: float = delta / maxf(Engine.time_scale, 0.0001) if Engine.time_scale > 0.0 else get_process_delta_time()
	if Engine.time_scale <= 0.0:
		real = 1.0 / maxf(1.0, Engine.get_frames_per_second())
	_stats_t += real
	if _stats_t >= STATS_EVERY and EngineDebugger.is_active():
		_stats_t = 0.0
		_send_stats()
	_watch_t += real
	if _watch_t >= WATCH_EVERY:
		_watch_t = 0.0
		for path: String in _watch:
			if FileAccess.get_modified_time(path) != _watch[path]:
				_reload()
				return


func _on_hit(source: HitSource, target: Enemy, info: Dictionary) -> void:
	if (_lane.row as Array).has(target):
		(_lane.stats as BenchStats).hit(_t, float(info.get("damage", 0.0)), source.relic if source != null else &"")


func _on_kill(_source: HitSource, target: Enemy) -> void:
	if (_lane.row as Array).has(target):
		(_lane.stats as BenchStats).kills += 1


# ---------------- hot reload ----------------

## Every weapon file carried, and the projectile files they link to.
func _watch_files() -> void:
	_watch.clear()
	for w: WeaponDef in _lane.weapons:
		for path: String in _files_of(w):
			_watch[path] = FileAccess.get_modified_time(path)


static func _files_of(w: WeaponDef) -> Array[String]:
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


func _reload() -> void:
	for path: String in _watch:
		ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE_DEEP)
	_apply()


## The effect workspace's Send to Demo: the saved file (fresh from disk), at the row.
func _play_effect(d: Dictionary) -> void:
	var path: String = str(d.get("path", ""))
	if not ResourceLoader.exists(path):
		return
	var def: EffectDef = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE_DEEP) as EffectDef
	var args: Dictionary = (d.get("args", {}) as Dictionary).duplicate()
	args["at"] = _ahead()
	Combat.current.fx.play(def, args)


# ---------------- the enemy workspace: its own enemies, tuned live ----------------

## n enemies of the def at `path` (the loaded one: tune changes them all), scattered ahead.
func _spawn_lab(path: String, n: int) -> void:
	var def: EnemyDef = _load(path) as EnemyDef
	if def == null:
		return
	var at: Vector2 = _ahead()
	for i: int in clampi(n, 1, 50):
		var e: Enemy = Enemy.new()
		e.def = def
		e.position = DemoView.inside(at + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * 160.0, def.radius, size, WALL)
		enemies.add_child(e)
		_lab.append(e)


func _clear_lab() -> void:
	for e: Variant in _lab:
		if is_instance_valid(e):
			(e as Node).queue_free()
	_lab.clear()
	_trails.clear()


## The tab's values (saved or not) onto the loaded def and its brain: every enemy using it changes.
func _tune(d: Dictionary) -> void:
	var def: EnemyDef = _load(str(d.get("path", ""))) as EnemyDef
	if def == null:
		return
	var props: Dictionary = d.get("def", {})
	for k: Variant in props:
		def.set(StringName(k), props[k])
	if def.brain != null:
		var bp: Dictionary = d.get("brain", {})
		for k: Variant in bp:
			def.brain.set(StringName(k), bp[k])


func _step_lab() -> void:
	_lab = _lab.filter(func(e: Variant) -> bool: return is_instance_valid(e))
	for v: Variant in _lab:
		var e: Enemy = v
		e.set_physics_process(_config.brains)
		var tr: PackedVector2Array = _trails.get(e, PackedVector2Array())
		if tr.is_empty() or tr[-1].distance_to(e.position) > 4.0:
			tr.append(e.position)
			if tr.size() > TRACE_POINTS:
				tr = tr.slice(tr.size() - TRACE_POINTS)
		_trails[e] = tr
	for k: Variant in _trails.keys():
		if not is_instance_valid(k):
			_trails.erase(k)
	_trace.visible = _config.trace
	_trace.queue_redraw()


## The trace: each workspace enemy's path, its sight, its state and its tell.
func _draw_trace() -> void:
	var font: Font = ThemeDB.fallback_font
	var player: Vector2 = (_lane.player as Player).position
	for v: Variant in _lab:
		if not is_instance_valid(v):
			continue
		var e: Enemy = v
		if not e.alive():
			continue
		var tr: PackedVector2Array = _trails.get(e, PackedVector2Array())
		if tr.size() >= 2:
			_trace.draw_polyline(tr, Color(1, 0.83, 0.28, 0.35), 1.5)
		var sight: float = e.def.brain.sight if e.def.brain != null else 0.0
		if sight > 0.0:
			var sees: bool = e.position.distance_to(player) < sight
			_trace.draw_arc(e.position, sight, 0.0, TAU, 64, Color(0.21, 0.88, 0.75, 0.35 if sees else 0.12), 1.0)
			if sees:
				_trace.draw_line(e.position, player, Color(0.21, 0.88, 0.75, 0.3), 1.0)
		if e.tell > 0.0:
			_trace.draw_arc(e.position, e.def.radius + 8.0, 0.0, TAU, 24, Color(1, 0.25, 0.5, 0.9), 2.0)
		var bits: PackedStringArray = []
		for k: Variant in e.state:
			var val: Variant = e.state[k]
			bits.append("%s %s" % [k, ("%.1f" % val) if val is float else str(val)])
		if e.tell > 0.0:
			bits.append("tell %.2f" % e.tell)
		if not bits.is_empty():
			_trace.draw_string(font, e.position + Vector2(e.def.radius + 6.0, -6.0), "  ".join(bits).left(60),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.7))


# ---------------- input: the view, dragging, clicks ----------------

func _unhandled_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k != null:
		if k.physical_keycode == KEY_SPACE:
			_space = k.pressed
		if k.pressed and not k.echo:
			match k.physical_keycode:
				KEY_P:
					set_paused(not _config.paused)
				KEY_PERIOD:
					step()
				KEY_0, KEY_KP_0, KEY_HOME:
					cam.fit()
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null:
		_on_button(mb)
		return
	var mm: InputEventMouseMotion = event as InputEventMouseMotion
	if mm != null:
		if _panning:
			cam.pan(mm.relative)
		elif _drag != null:
			_drag_moved = _drag_moved or mm.position.distance_to(_press_at) > 4.0
			if _drag_moved:
				_drag_to = _world(mm.position) + _drag_off
		return
	var pan: InputEventPanGesture = event as InputEventPanGesture
	if pan != null:
		cam.pan(-pan.delta * DemoView.PAN_GESTURE)
		return
	var pinch: InputEventMagnifyGesture = event as InputEventMagnifyGesture
	if pinch != null:
		cam.zoom_at(pinch.position, pinch.factor)


func _on_button(mb: InputEventMouseButton) -> void:
	match mb.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if mb.pressed:
				var notches: float = mb.factor if mb.factor > 0.0 else 1.0
				cam.zoom_at(mb.position, pow(DemoView.WHEEL, notches if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -notches))
		MOUSE_BUTTON_MIDDLE:
			_panning = mb.pressed
		MOUSE_BUTTON_LEFT:
			if not mb.pressed:
				_panning = false
				if _drag != null and is_instance_valid(_drag):
					_move_body(_drag, _drag_to)
					if not _drag_moved:  # a press without a drag still clicks (a status onto it)
						_click(_world(mb.position))
				_drag = null
			elif _space:
				_panning = true
			else:
				var at: Vector2 = _world(mb.position)
				var body: Node2D = _body_at(at)
				if body != null:
					_drag = body
					_drag_off = body.position - at
					_drag_to = body.position
					_drag_moved = false
					_press_at = mb.position
				else:
					_click(at)
		_:
			return
	get_viewport().set_input_as_handled()


func _world(screen: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * screen


## The player or the enemy under a press, if any (the closest).
func _body_at(at: Vector2) -> Node2D:
	var slack: float = PICK_PX / maxf(cam.zoom.x, 0.0001)
	var best: Node2D = null
	var bd: float = slack
	var bodies: Array[Node2D] = [_lane.player]
	for n: Node in enemies.get_children():
		var e: Enemy = n as Enemy
		if e != null and e.def != null and e.alive():
			bodies.append(e)
	for b: Node2D in bodies:
		var d: float = at.distance_to(b.position) - _radius(b)
		if d < bd:
			bd = d
			best = b
	return best


## A press on nothing: place an enemy, a status or an effect (the bench's "Click in Demo").
func _click(at: Vector2) -> void:
	var click: Dictionary = _config.click
	if click.is_empty():
		return
	var path: String = str(click.get("path", ""))
	match str(click.get("kind", "")):
		"enemy":
			var def: EnemyDef = _load(path) as EnemyDef
			if def != null:
				var e: Enemy = Enemy.new()
				e.def = def
				e.position = DemoView.inside(at, def.radius, size, WALL)
				enemies.add_child(e)
		"status":
			var target: Enemy = _enemy_at(at)
			if target != null:
				Combat.current.apply_status(target, StringName(path.get_file().get_basename()))
		"effect":
			var fx: EffectDef = _load(path) as EffectDef
			if fx != null:
				Combat.current.fx.play(fx, { "at": at, "dir": Vector2.from_angle(randf() * TAU), "radius": 80.0 })


func _enemy_at(at: Vector2) -> Enemy:
	var best: Enemy = null
	var bd: float = 12.0
	for n: Node in enemies.get_children():
		var e: Enemy = n as Enemy
		if e != null and e.alive():
			var d: float = at.distance_to(e.position) - e.def.radius
			if d < bd:
				bd = d
				best = e
	return best
