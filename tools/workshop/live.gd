class_name WorkshopLive
extends Room
## Live: the Workshop's running half (WS2: the weapons bench, grown from the playground). Two
## lanes: A on top and B below (shown only for A/B), each a fixed player firing at its own row of
## dummies. The Workshop tab launches it (play_custom_scene) and drives it over the debugger
## ("workshop:<name>" messages; the tab's end is addons/workshop/bridge.gd):
##   setup { a, b, ab, extras[], heavy, relics{}, auto, charge, enemy, count, shape, distance, time_scale,
##           paused, trajectory, click{kind, path} }   (all at once; resets the numbers)
##   reset, surge, ping, mute [on], music_weapons [on], effect { path, args }  (the saved file, at lane A's row)
##   spawn { path, n }, clear, tune { path, def{}, brain{} }  (the enemy workspace: its enemies,
##   tuned live from the tab's unsaved values; `rows`, `brains` and `trace` are in setup)
## The lane players can't die here.
## and sends back hello, pong and stats { a{}, b{}, frame_ms, fps } four times a second.
## Saved weapon files (and the projectiles they use) reload within half a second.
## Run on its own (F6), it benches the Spread.

const CHARGES: Array[float] = [0.0, 0.5, 1.0]
const STATS_EVERY: float = 0.25
const WATCH_EVERY: float = 0.5
const RESPAWN_AFTER: float = 0.6
const DEFAULT: Dictionary = {
	"a": "", "b": "", "ab": false, "extras": [], "heavy": "", "relics": {}, "auto": true, "charge": 2,
	"enemy": "res://content/enemies/dummy.tres", "count": 5, "shape": "wall", "distance": 450.0, "time_scale": 1.0,
	"paused": false, "trajectory": true, "click": {}, "rows": true, "brains": true, "trace": true,
}
const TRACE_POINTS: int = 90

var _config: Dictionary = DEFAULT.duplicate(true)
var _lanes: Array[Dictionary] = []  ## { name, player, trajectory, row: Array[Enemy], stats, weapons, next_row }
var _t: float = 0.0
var _stats_t: float = 0.0
var _watch: Dictionary = {}  ## path → modified time
var _watch_t: float = 0.0
var _label: Label
var _lab: Array = []  ## enemies the enemy workspace spawned (some may be freed)
var _trails: Dictionary = {}  ## Enemy → PackedVector2Array (the trace)
var _trace: Node2D

@onready var enemies: Node2D = $Enemies


func _ready() -> void:
	show_hud = false
	super._ready()
	for n: String in ["A", "B"]:
		var p: Player = get_node("Player" + n)
		p._fixed_at = p.position
		var tr: Node2D = get_node("Trajectory" + n)
		tr.set(&"player", p)
		_lanes.append({ "name": n, "player": p, "trajectory": tr, "row": [], "stats": BenchStats.new(),
			"weapons": [], "next_row": 0.0 })
	_label = Label.new()
	_label.position = Vector2(16, 12)
	$Overlay.add_child(_label)
	_trace = Node2D.new()
	_trace.z_index = 50
	_trace.draw.connect(_draw_trace)
	add_child(_trace)
	Events.hit.connect(_on_hit)
	Events.kill.connect(_on_kill)
	if EngineDebugger.is_active():
		EngineDebugger.register_message_capture("workshop", _on_message)
		EngineDebugger.send_message("workshop:hello", [OS.get_name()])
	else:
		_config.a = "res://content/weapons/spread.tres"
	_apply()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if EngineDebugger.is_active() and EngineDebugger.has_capture("workshop"):
		EngineDebugger.unregister_message_capture("workshop")


# ---------------- messages ----------------

func _on_message(message: String, data: Array) -> bool:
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
		"reset":
			_reset()
		"surge":
			Combat.current.surge.start()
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
				Sfx.muted = bool(data[0])
				AudioServer.set_bus_mute(0, Sfx.muted)
		"music_weapons":
			if not data.is_empty():  # the tab's toggle (old/new weapon sounds); not saved
				Tune.music_weapons = bool(data[0])
				Sfx.stop_all()
		"tune":
			if not data.is_empty() and data[0] is Dictionary:
				_tune(data[0])
		_:
			return false
	return true


func _send_stats() -> void:
	var out: Dictionary = { "frame_ms": _frame_ms(), "fps": Engine.get_frames_per_second() }
	for lane: Dictionary in _lanes:
		var s: BenchStats = lane.stats
		s.shots = (lane.player as Player).primary.shots + (lane.player as Player).special.shots - int(lane.get("shots0", 0))
		out[(lane.name as String).to_lower()] = s.summary(_t) if _lane_on(lane) else {}
	EngineDebugger.send_message("workshop:stats", [out])


static func _frame_ms() -> float:
	return (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0


# ---------------- setup ----------------

## Put the config in place: weapons, heavy, relics, auto-fire, time; rebuild the rows; zero the numbers.
func _apply() -> void:
	var c: Dictionary = _config
	Engine.time_scale = 0.0 if c.paused else clampf(float(c.time_scale), 0.05, 4.0)
	Run.relics.clear()
	for id: Variant in c.relics:
		if int(c.relics[id]) > 0:
			Run.relics[StringName(id)] = int(c.relics[id])
	var heavy: HeavyDef = _load(c.heavy) as HeavyDef
	var extras: Array[WeaponDef] = []
	for path: Variant in c.extras:
		var w: WeaponDef = _load(str(path)) as WeaponDef
		if w != null:
			extras.append(w)
	var a: WeaponDef = _load(c.a) as WeaponDef
	var b: WeaponDef = _load(c.b) as WeaponDef if c.ab else null
	for lane: Dictionary in _lanes:
		var main: WeaponDef = a if lane.name == "A" else b
		var on: bool = lane.name == "A" or c.ab
		var ws: Array[WeaponDef] = []
		if on:
			if main != null:
				ws.append(main)
			for w: WeaponDef in extras:
				if not ws.has(w) and WeaponDef.can_add(ws, w):
					ws.append(w)
		lane.weapons = ws
		var p: Player = lane.player
		p.visible = on
		p.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		var prim: Array[WeaponDef] = []
		var spec: Array[WeaponDef] = []
		for w: WeaponDef in ws:
			(prim if w.slot == WeaponDef.Slot.PRIMARY else spec).append(w)
		p.primary.weapons = prim.slice(0, Tune.primaries_max)
		p.special.weapons = spec.slice(0, Tune.specials_max)
		p.primary.auto_fire = c.auto
		p.special.auto_charge = CHARGES[clampi(int(c.charge), 0, 2)] if c.auto else -1.0
		if heavy != null:
			p.heavy.heavy = heavy
		var tr: Node2D = lane.trajectory
		tr.visible = on and c.trajectory
		tr.set(&"weapon", main)
	_watch_files()
	_reset()


func _reset() -> void:
	for lane: Dictionary in _lanes:
		for e: Variant in lane.row:  # (untyped: some are freed)
			if is_instance_valid(e):
				(e as Node).queue_free()
		lane.row = []
		lane.stats = BenchStats.new(_t)
		lane.shots0 = (lane.player as Player).primary.shots + (lane.player as Player).special.shots
		lane.next_row = _t
	_say()


## The lane's row: `count` enemies of the chosen kind, as a wall across the lane or a line along it.
## Copies of the def that don't respawn: the bench brings the whole row back itself.
func _spawn_row(lane: Dictionary) -> void:
	var def: EnemyDef = _load(_config.enemy) as EnemyDef
	if def == null:
		return
	var d: EnemyDef = def.duplicate()
	var n: int = clampi(int(_config.count), 1, 20)
	var y: float = (lane.player as Player).position.y
	var x: float = (lane.player as Player).position.x + clampf(float(_config.distance), 60.0, 1800.0)
	var gap: float = d.radius * 2.6
	var row: Array[Enemy] = []
	for i: int in n:
		var e: Enemy = Enemy.new()
		e.def = d
		e.respawns = false
		var k: float = i - (n - 1) / 2.0
		e.position = Vector2(x + k * gap, y) if _config.shape == "line" else Vector2(x, y + k * gap)
		enemies.add_child(e)
		row.append(e)
	lane.row = row
	(lane.stats as BenchStats).start_round(_t)


static func _load(path: String) -> Resource:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path)


func _lane_on(lane: Dictionary) -> bool:
	return lane.name == "A" or _config.ab


func _say() -> void:
	var names: PackedStringArray = []
	for lane: Dictionary in _lanes:
		if _lane_on(lane):
			var ws: PackedStringArray = []
			for w: WeaponDef in lane.weapons:
				ws.append(w.name)
			names.append("%s: %s" % [lane.name, " + ".join(ws) if not ws.is_empty() else "(nothing)"])
	var link: String = "" if EngineDebugger.is_active() else "   (no Workshop link: launch Live from the Workshop tab)"
	_label.text = "   ".join(names) + link


# ---------------- every step ----------------

func _physics_process(delta: float) -> void:
	_t += delta
	for lane: Dictionary in _lanes:  # no dying on the bench
		var p: Player = lane.player
		p.hp = p.max_hp
		p.dead = false
	_step_lab()
	for lane: Dictionary in _lanes:
		if not _lane_on(lane):
			continue
		if not _config.rows:
			for e: Variant in lane.row:
				if is_instance_valid(e):
					(e as Node).queue_free()
			lane.row = []
			continue
		var stats: BenchStats = lane.stats
		if stats.in_round():
			var alive: int = 0
			for e: Variant in lane.row:  # (untyped: the dead are freed)
				if is_instance_valid(e) and (e as Enemy).alive():
					alive += 1
			if alive == 0:
				stats.end_round(_t)
				lane.next_row = _t + RESPAWN_AFTER
		elif _t >= float(lane.next_row):
			_spawn_row(lane)


func _process(delta: float) -> void:
	super(delta)
	var real: float = delta / maxf(Engine.time_scale, 0.0001) if Engine.time_scale > 0.0 else get_process_delta_time()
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
	var lane: Dictionary = _lane_of(target)
	if not lane.is_empty():
		(lane.stats as BenchStats).hit(_t, float(info.get("damage", 0.0)), source.relic if source != null else &"")


func _on_kill(_source: HitSource, target: Enemy) -> void:
	var lane: Dictionary = _lane_of(target)
	if not lane.is_empty():
		(lane.stats as BenchStats).kills += 1


func _lane_of(e: Enemy) -> Dictionary:
	for lane: Dictionary in _lanes:
		if (lane.row as Array).has(e):
			return lane
	return {}


# ---------------- hot reload ----------------

## Every weapon file carried, and the projectile files they link to.
func _watch_files() -> void:
	_watch.clear()
	for lane: Dictionary in _lanes:
		for w: WeaponDef in lane.weapons:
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


## The effect workspace's Send to Live: the saved file (fresh from disk), at lane A's row.
func _play_effect(d: Dictionary) -> void:
	var path: String = str(d.get("path", ""))
	if not ResourceLoader.exists(path):
		return
	var def: EffectDef = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE_DEEP) as EffectDef
	var args: Dictionary = (d.get("args", {}) as Dictionary).duplicate()
	var p: Player = _lanes[0].player
	args["at"] = p.position + Vector2(clampf(float(_config.distance), 60.0, 1800.0), 0.0)
	Combat.current.fx.play(def, args)


# ---------------- the enemy workspace: its own enemies, tuned live ----------------

## n enemies of the def at `path` (the loaded one: tune changes them all), scattered ahead of lane A.
func _spawn_lab(path: String, n: int) -> void:
	var def: EnemyDef = _load(path) as EnemyDef
	if def == null:
		return
	var p: Player = _lanes[0].player
	var at: Vector2 = p.position + Vector2(clampf(float(_config.distance), 60.0, 1800.0), 0.0)
	for i: int in clampi(n, 1, 50):
		var e: Enemy = Enemy.new()
		e.def = def
		e.position = at + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * 160.0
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
	var player: Vector2 = (_lanes[0].player as Player).position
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


# ---------------- clicks: place an enemy, a status or an effect ----------------

func _unhandled_input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	var click: Dictionary = _config.click
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT or click.is_empty():
		return
	var at: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * mb.position
	var path: String = str(click.get("path", ""))
	match str(click.get("kind", "")):
		"enemy":
			var def: EnemyDef = _load(path) as EnemyDef
			if def != null:
				var e: Enemy = Enemy.new()
				e.def = def
				e.position = at
				enemies.add_child(e)
		"status":
			var target: Enemy = _enemy_at(at)
			if target != null:
				Combat.current.apply_status(target, StringName(path.get_file().get_basename()))
		"effect":
			var fx: EffectDef = _load(path) as EffectDef
			if fx != null:
				Combat.current.fx.play(fx, { "at": at, "dir": Vector2.from_angle(randf() * TAU), "radius": 80.0 })
	get_viewport().set_input_as_handled()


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
