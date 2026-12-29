extends Node
## A repeatable heavy fight, timed (plans/performance.md). Fills a dungeon room with enemies, keeps them
## at full strength, fires the player's guns and throws blasts about, and prints what one physics tick
## and one frame cost, by script:
##   godot --headless --fixed-fps 60 res://tools/perf_bench/perf_bench.tscn -- foes=40 blasts=4 secs=12
## Each node's _physics_process is called from here instead of by the engine, so it can be timed.
## At 120 ticks a second a tick has 8.3 ms, less the drawing: past that the game slows down.

const CAST: Array[String] = ["pinwheel", "phantom", "chaser", "swarmer", "wyrm", "husk", "splitter", "jelly",
	"gemini", "roller", "hive", "bulwark", "glider", "mortar", "warden", "strider", "turret", "orbiter",
	"toller", "kiln", "weaver", "discus", "clasper", "torcher", "conductor", "anvil", "gulper", "scribe"]

var foes: int = 40
var blasts: float = 4.0  ## a second
var secs: float = 12.0
var shots: int = 0  ## extra enemy shots kept in the air
var only: String = ""  ## one kind of enemy
var room: String = "arena"
var specials: String = ""  ## "quake,bomb": fired at full charge over and over
var copies: int = 1  ## of each
var surge: int = 0  ## 1: surging all the while, specials let go as fast as they come
var supers: int = 0  ## 1: a super attack every 3 s
var breakables: int = 0  ## this many things to break, round the player
var low: int = 0  ## 1: the player hugs the ground, so blasts throw debris
var hide: String = ""  ## a node of the play kit not drawn ("Fx", "Bullets"): what's left is without its drawing
var _area: Area
var _tick: int = 0
var _usec: Dictionary = {}  ## script → its total
var _ticks: PackedFloat32Array = []
var _frames: PackedFloat32Array = []
var _between: PackedFloat32Array = []
var _last_end: int = 0
var _frame: int = -1
var _peak: Dictionary = { "shots": 0, "parts": 0 }
var _sum: Dictionary = { "shots": 0, "parts": 0, "foes": 0 }


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		if kv.size() == 2:
			set(kv[0], type_convert(kv[1], typeof(get(kv[0]))))
	seed(7)
	Engine.max_fps = 0
	Tune.god = true
	process_physics_priority = -1000000
	_area = (load("res://areas/dungeon/%s.tscn" % room) as PackedScene).instantiate()
	add_child(_area)
	if specials != "":
		var held: Array[WeaponDef] = []
		for id: String in specials.split(","):
			held.append(load("res://content/weapons/%s.tres" % id))
		Run.begin([load("res://content/weapons/crystals.tres")] as Array[WeaponDef], held)
		for w: WeaponDef in held:
			Run.set_copies(w, copies)
	if hide != "":
		(_area.find_child(hide, true, false) as CanvasItem).visible = false
	var kinds: Array[BreakableDef] = DungeonDef.main().breakables
	for i: int in breakables:
		var b: Breakable = Breakable.new()
		b.def = kinds[i % kinds.size()]
		b.position = Combat.current.player.position + Vector2.from_angle(randf() * TAU) * randf_range(150.0, 700.0)
		_area.add_child(b)
	_fill()


func _fill() -> void:
	var combat: Combat = Combat.current
	var n: int = combat.enemies.filter(func(e: Enemy) -> bool: return not e is Breakable).size()
	var player: Vector2 = combat.player.position
	while n < foes:
		var e: Enemy = Enemy.new()
		var id: String = only if only != "" else CAST[n % CAST.size()]
		e.def = load("res://content/enemies/%s.tres" % id)
		e.respawns = false
		e.hunts = true
		e.position = _area.solids.push_out(player + Vector2.from_angle(randf() * TAU) * randf_range(200.0, 700.0), e.def.radius)
		_area.add_child(e)
		n += 1


func _physics_process(delta: float) -> void:
	_tick += 1
	var now: int = Time.get_ticks_usec()
	if _tick > 240:
		if Engine.get_process_frames() == _frame:  # (the engine draws what a tick marked before the next tick)
			_between.append((now - _last_end) / 1000.0)
		else:
			_frames.append((now - _last_end) / 1000.0)
	_frame = Engine.get_process_frames()
	var combat: Combat = Combat.current
	combat.player.hp = combat.player.max_hp
	for e: Enemy in combat.enemies:  # (the breakables too, so there are as many all the while)
		e.hp = maxf(e.hp, e.max_hp * 0.5)
	_fill()
	if _tick == 30:
		Input.action_press("primary")
	if low == 1:
		var y: float = FoeKit.floor_y(_area.solids, combat.player.position, 1500.0)
		if not is_nan(y):
			combat.player.position.y = y - 40.0
	if supers == 1 and _tick % 360 == 100:
		Run.surge = 1.0
		Input.action_press("surge")
	elif supers == 1 and _tick % 360 == 110:
		Input.action_release("surge")
	if surge == 1:
		Run.surging = true
	var beat: int = 80 if surge == 1 else 150
	if _tick % beat == 40:
		Input.action_press("special")
	elif _tick % beat == beat - 1:
		Input.action_release("special")
	if blasts > 0.0 and _tick % maxi(1, int(120.0 / blasts)) == 0:
		combat.explode(combat.player.position + Vector2.from_angle(randf() * TAU) * randf_range(60.0, 400.0), 90.0, 1.0, Color("#ff7a2e"))
	var shot: ProjectileDef = load("res://content/projectiles/foe_spiral.tres")
	while combat.bullets.count() < shots:
		combat.bullets.add(shot, combat.player.position + Vector2.from_angle(randf() * TAU) * randf_range(100.0, 500.0), Vector2.from_angle(randf() * TAU) * 210.0, null, null, true)
	var measured: bool = _tick > 240
	var total: int = 0
	for n: Node in _nodes(get_tree().root):
		if not is_instance_valid(n) or not n.is_inside_tree():
			continue
		var t0: int = Time.get_ticks_usec()
		n.call(&"_physics_process", delta)
		var dt: int = Time.get_ticks_usec() - t0
		total += dt
		if measured:
			var key: String = (n.get_script() as Script).resource_path.get_file()
			if n is Enemy and (n as Enemy).def.brain != null:
				key = "enemy: " + (n as Enemy).def.resource_path.get_file().get_basename()
			_usec[key] = int(_usec.get(key, 0)) + dt
	if measured:
		_ticks.append(total / 1000.0)
		var parts: int = 0
		for g: Dictionary in [combat.fx._over, combat.fx._under, combat.fx._lit, combat.fx._lit_under, combat.fx._add, combat.fx._add_under]:
			parts += g.parts.size()
		_sum.shots += combat.bullets.count()
		_sum.parts += parts
		_sum.foes += combat.enemies.size()
		_peak.shots = maxi(_peak.shots, combat.bullets.count())
		_peak.parts = maxi(_peak.parts, parts)
	_last_end = Time.get_ticks_usec()
	if _tick > 240 + int(secs * 120.0):
		_report()
		get_tree().quit()


var _held: Dictionary = {}  ## nodes this runs


func _nodes(n: Node) -> Array[Node]:
	var out: Array[Node] = []
	if n != self:
		if _held.has(n.get_instance_id()):
			out.append(n)
			if n.is_physics_processing():
				n.set_physics_process(false)
		elif n.is_physics_processing() and n.get_script() != null and n.has_method(&"_physics_process"):
			_held[n.get_instance_id()] = true
			n.set_physics_process(false)
			out.append(n)
	for c: Node in n.get_children():
		out.append_array(_nodes(c))
	return out


static func _mean(a: PackedFloat32Array) -> float:
	var sum: float = 0.0
	for v: float in a:
		sum += v
	return sum / maxf(1.0, a.size())


func _report() -> void:
	var n: float = float(_ticks.size())
	var sum: float = 0.0
	for v: float in _ticks:
		sum += v
	print("foes %d shots %d (peak %d) particles %d (peak %d)" % [_sum.foes / n, _sum.shots / n, _peak.shots, _sum.parts / n, _peak.parts])
	var between: float = _mean(_between)
	var once: float = _mean(_frames)
	var tick: float = sum / n + between
	print("TICK %.2f ms (scripts %.2f, drawing %.2f) | once a frame %.2f ms | FRAME at 60 fps: %.1f ms of 16.7 | with %d ticks to catch up: %.0f ms" % [
		tick, sum / n, between, once, tick * 2.0 + once, Engine.max_physics_steps_per_frame, tick * Engine.max_physics_steps_per_frame + once])
	var keys: Array = _usec.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return _usec[a] > _usec[b])
	for k: String in keys.slice(0, 14):
		print("  %6.3f ms  %s" % [_usec[k] / n / 1000.0, k])
