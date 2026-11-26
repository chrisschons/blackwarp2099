@tool
class_name Thing
extends Node2D
## A thing placed in a room (port of game/things.js): its ThingDef's rig, which looks at you, and
## whichever of these it has: a prompt (Use: talk, or fire its "use" triggers), states and
## triggers (used, hit by your shots, you coming near or going away, a timer), and a damage zone.

@export var def: ThingDef:
	set(v):
		def = v
		queue_redraw()

var rig: Rig
## Its current state's name.
var state: StringName
var _fired: Dictionary = {}  ## trigger index → true (for `once`)
var _inside: Dictionary = {}  ## trigger index → was the player inside last step
var _timers: Dictionary = {}  ## trigger index → seconds left


func _ready() -> void:
	if Engine.is_editor_hint() or def == null:
		return
	if def.rig != null:
		rig = def.rig.instantiate()
		rig.rig_color = def.color
		add_child(rig)
	if def.start != &"":
		_enter(def.start, true)
	if Combat.current != null:
		Combat.current.things.append(self)
	add_child(Occludable.make(Occludable.Kind.NPC))


func _exit_tree() -> void:
	if not Engine.is_editor_hint() and Combat.current != null:
		Combat.current.things.erase(self)


func usable() -> bool:
	return def != null and def.prompt != ""


## E was pressed on it: talk if it has lines, and fire its "use" triggers.
func use() -> void:
	if not def.lines.is_empty():
		Areas.talk({ "id": def.resource_path.get_file().get_basename(), "name": def.name, "color": def.color, "lines": def.lines,
			"build": def.build, "at": global_position })
	_fire(ThingTrigger.On.USE)


## Did a shot at `p` (radius r) hit it? Only things with a "hit" trigger stop shots.
func catches(p: Vector2, r: float) -> bool:
	return def != null and def.reacts_to(ThingTrigger.On.HIT) and p.distance_to(global_position) <= r + def.hit_radius


## One of your shots hit it: a flash, and its "hit" triggers.
func shot() -> void:
	if rig != null:
		rig.hit()
	_fire(ThingTrigger.On.HIT)


func _enter(state_name: StringName, quiet: bool = false) -> void:
	var st: ThingState = def.state(state_name)
	if st == null:
		return
	state = state_name
	if rig != null and st.pose != &"":
		rig.set_pose(st.pose, 0.0 if quiet else -1.0)
	if st.effect != null and not quiet:
		_effect(st.effect)


func _effect(e: EffectDef) -> void:
	if Combat.current != null and Combat.current.fx != null:
		Combat.current.fx.play(e, { "at": global_position, "color": def.color })


## The first trigger for this event that fits fires (one per event).
func _fire(on: ThingTrigger.On) -> bool:
	for i: int in def.triggers.size():
		var tr: ThingTrigger = def.triggers[i]
		if tr.on != on or (tr.from != &"" and tr.from != state) or (tr.once and _fired.has(i)):
			continue
		_fired[i] = true
		if tr.effect != null:
			_effect(tr.effect)
		if tr.to != &"":
			_enter(tr.to)
		return true
	return false


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or def == null or Combat.frozen():
		return
	var combat: Combat = Combat.current
	var p: Player = combat.player if combat != null else null
	if p == null:
		return
	if rig != null:
		rig.target = p.position
		rig.has_target = true
	var far: float = p.position.distance_to(global_position)
	for i: int in def.triggers.size():
		var tr: ThingTrigger = def.triggers[i]
		if tr.on == ThingTrigger.On.NEAR or tr.on == ThingTrigger.On.FAR:
			var inside: bool = far < tr.within
			var was: Variant = _inside.get(i)
			_inside[i] = inside
			if was != null and inside != was and inside == (tr.on == ThingTrigger.On.NEAR):
				_fire(tr.on)
		elif tr.on == ThingTrigger.On.TIMER:
			_timers[i] = float(_timers.get(i, tr.every)) - delta
			if _timers[i] <= 0.0:
				_timers[i] = tr.every
				_fire(ThingTrigger.On.TIMER)
	if def.damage_radius > 0.0:
		var st: ThingState = def.state(state)
		if st == null or st.hurts:
			var at: Vector2 = global_position
			if def.damage_socket != &"" and rig != null and rig.socket(def.damage_socket) != null:
				at = rig.socket(def.damage_socket).global_position
			var to: Vector2 = p.position - at
			if to.length() < def.damage_radius + p.radius() and p.hurt <= 0.0 and not p.dead:
				combat.hurt_player(to.normalized() if to.length() > 0.0 else Vector2.UP, def.damage)


func _draw() -> void:
	if Engine.is_editor_hint():  # where it is, with its name (its rig only shows while playing)
		var c: Color = def.color if def != null else Color.WHITE
		draw_circle(Vector2.ZERO, 16.0, Color(c, 0.4))
		draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 24, c, 2.0)
		if def != null:
			draw_string(ThemeDB.fallback_font, Vector2(-20, -22), def.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c)
