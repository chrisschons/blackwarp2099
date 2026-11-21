class_name RelicRunner
extends Node2D
## Runs the relics carried (`Run.relics`: id → copies; port of effects/relics.js and
## behaviours/relics.js). Trigger relics listen on Events (hits, kills) or tick (timers, "ready",
## an enemy coming near, always); stat relics are folded in by Run.stat. What a relic does is its
## own: its hits carry a HitSource with `from_relic`, so they can't set off relics (no proc chains)
## unless Run.surging. A hit trigger's chance is multiplied by the hit's proc. More copies add to the
## chance, the count and the damage (the relic's Stack group). Combat makes one if the room has none.

var _states: Dictionary = {}  ## relic id → its state


func _ready() -> void:
	Events.hit.connect(_on_hit)
	Events.kill.connect(_on_kill)
	Events.full_charge.connect(func(_slot: StringName) -> void: _on_event(RelicDef.Trigger.ON_FULL_CHARGE))
	Events.boost_start.connect(func() -> void: _on_event(RelicDef.Trigger.ON_BOOST))
	Events.heavy.connect(func(_s: StringName) -> void: _on_event(RelicDef.Trigger.ON_HEAVY))
	Events.surge_start.connect(func() -> void: _on_event(RelicDef.Trigger.ON_SURGE))
	Events.surge_end.connect(func() -> void: _on_event(RelicDef.Trigger.ON_SURGE_END))


func _carried() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in Run.relics:
		if Run.relics[id] > 0 and RelicDef.find(id) != null:
			out.append(id)
	return out


func _state(id: StringName) -> Dictionary:
	if not _states.has(id):
		_states[id] = {}
	return _states[id]


func _source(r: RelicDef) -> HitSource:
	var s: HitSource = HitSource.new()
	s.from_relic = true
	s.relic = _id(r)
	return s


func _physics_process(delta: float) -> void:
	queue_redraw()
	var combat: Combat = Combat.current
	if combat == null or Combat.frozen() or combat.player.dead:
		return
	var carried: Array[StringName] = _carried()
	for id: StringName in _states.keys():  # dropped relics lose their state
		if not carried.has(id):
			_states.erase(id)
	for id: StringName in carried:
		var r: RelicDef = RelicDef.find(id)
		var st: Dictionary = _state(id)
		var n: int = Run.relics[id]
		_tick_waves(r, n, st, delta, combat)
		match r.trigger:
			RelicDef.Trigger.TIMER:
				st.cool = st.get("cool", r.first) - delta
				if st.cool <= 0.0:
					var e: Enemy = null
					if r.needs_within > 0.0:
						e = combat.nearest_enemy(combat.player.position, r.needs_within)
					if r.needs_within > 0.0 and e == null:
						st.cool = r.retry  # look again soon
					else:
						st.cool = r.every
						_fire(r, n, { "e": e })
			RelicDef.Trigger.READY:
				st.cool = maxf(0.0, st.get("cool", 0.0) - delta)
				if st.cool == 0.0:
					st.cool = r.cooldown if _fire(r, n, {}) else r.retry
			RelicDef.Trigger.ENEMY_NEAR:
				st.cool = maxf(0.0, st.get("cool", 0.0) - delta)
				if st.cool == 0.0 and combat.nearest_enemy(combat.player.position, r.within) != null:
					st.cool = r.cooldown
					_fire(r, n, {})
		if r.action == RelicDef.Action.ORBIT:
			_tick_orbit(r, n, st, combat)
		elif r.action == RelicDef.Action.TENTACLE:
			_tick_lash(r, n, st, delta, combat)


# ---------------- the rules (static so tests can check them) ----------------

## Can this hit set off relics? Not status damage; not a relic's own hit (no proc chains), unless
## surging.
static func can_trigger(source: HitSource, info: Dictionary, surging: bool) -> bool:
	if info.get("status", false):
		return false
	return source == null or not source.from_relic or surging


## The chance a hit with this proc sets off relic r carried n times: (chance + copies) × proc.
static func trigger_chance(r: RelicDef, n: int, proc: float) -> float:
	return minf(1.0, (r.chance + r.extra(r.stack_chance, n)) * proc)


# ---------------- triggers from Events ----------------

func _on_hit(source: HitSource, target: Enemy, info: Dictionary) -> void:
	if not can_trigger(source, info, Run.surging):
		return
	var proc: float = source.proc if source != null else 1.0
	for id: StringName in _carried():
		var r: RelicDef = RelicDef.find(id)
		if r.trigger == RelicDef.Trigger.ON_HIT and _lucky(r, Run.relics[id], proc):
			_fire(r, Run.relics[id], { "e": target, "at": target.position })


func _on_kill(source: HitSource, target: Enemy) -> void:
	if not can_trigger(source, {}, Run.surging):
		return
	for id: StringName in _carried():
		var r: RelicDef = RelicDef.find(id)
		if r.trigger == RelicDef.Trigger.ON_KILL:
			_fire(r, Run.relics[id], { "e": target, "at": target.position })


func _on_event(t: RelicDef.Trigger) -> void:
	for id: StringName in _carried():
		var r: RelicDef = RelicDef.find(id)
		if r.trigger == t and _lucky(r, Run.relics[id], 1.0):
			_fire(r, Run.relics[id], {})


## With a chance: only sometimes (chance + copies, × proc), and at most every `cooldown`.
func _lucky(r: RelicDef, n: int, proc: float) -> bool:
	if r.chance <= 0.0:
		return true
	var st: Dictionary = _state(StringName(r.resource_path.get_file().get_basename()))
	var now: float = Combat.current.t
	if st.get("until", 0.0) > now or randf() > trigger_chance(r, n, proc):
		return false
	st.until = now + r.cooldown
	return true


# ---------------- what relics do ----------------

## Do the relic's action. Returns true if it did something (a "ready" relic retries soon if not).
func _fire(r: RelicDef, n: int, scope: Dictionary) -> bool:
	var combat: Combat = Combat.current
	var p: Player = combat.player
	var dm: float = r.damage_multiplier(n)
	var more: int = r.count_bonus(n)
	var source: HitSource = _source(r)
	var e: Enemy = scope.get("e")
	match r.action:
		RelicDef.Action.STATUS:
			if e == null:
				return false
			combat.apply_status(e, r.status)
			if r.ink_splat:
				combat.fx.ink(e.position, Vector2.from_angle(randf() * TAU), Fx.INK, 6, 0.9)
			return true
		RelicDef.Action.SHOOT:
			return _shoot(r, r.shot_count + more, dm, scope, source)
		RelicDef.Action.CHAIN:
			return combat.chain_from(p.position, r.chain_reach, r.chain_hops,
				r.chain_damage * dm * Combat.damage_scale(), r.color, source) > 0
		RelicDef.Action.WAVE:
			var st: Dictionary = _state(_id(r))
			if not st.has("waves"):
				st.waves = []
			st.waves.append({ "at": p.position, "t": 0.0, "hit": [] })
			combat.add_shake(r.wave_shake)
			return true
		RelicDef.Action.MINE:
			var mines: Array[Dictionary] = combat.zones.tagged(&"mine", _id(r))
			if mines.size() >= r.mine_most:
				combat.zones.remove(mines[0])  # the oldest goes
			combat.zones.add({ "kind": &"mine", "tag": _id(r), "at": p.position + Vector2(r.mine_at.x * p.face, r.mine_at.y),
				"arm": r.mine_arm, "reach": r.mine_reach, "life": r.mine_life, "blast_r": r.mine_blast,
				"blast_d": r.mine_damage * dm * Combat.damage_scale(), "color": r.color, "source": source })
			return true
	return false


func _id(r: RelicDef) -> StringName:
	return StringName(r.resource_path.get_file().get_basename())


## A relic's projectiles, by its pattern (launch.js ring / forward / lobAt).
func _shoot(r: RelicDef, count: int, dm: float, scope: Dictionary, source: HitSource) -> bool:
	var combat: Combat = Combat.current
	var p: Player = combat.player
	var e: Enemy = scope.get("e")
	if r.shot == null:
		return false
	var over: Dictionary = { "damage": r.shot.damage * dm }
	for i: int in count:
		var at: Vector2 = scope.get("at", p.position)
		var v: Vector2
		match r.shot_pattern:
			RelicDef.Pattern.RING:
				var a: float = TAU * i / count + randf() * r.shot_jitter
				v = Vector2.from_angle(a) * r.shot_speed
			RelicDef.Pattern.RING_AT_TARGET:  # from round the target's edge, in random directions
				var a: float = randf() * TAU
				if e != null:
					at = e.position + Vector2.from_angle(a) * e.def.radius
				v = Vector2.from_angle(a) * r.shot_speed
			RelicDef.Pattern.FORWARD_FAN:
				var s: float = float(i) / (count - 1) - 0.5 if count > 1 else 0.0
				at = p.position + Vector2(r.shot_from.x * p.face, r.shot_from.y + s * r.fan_y)
				v = Vector2(p.face * r.shot_speed, s * r.fan_vy)
			RelicDef.Pattern.FORWARD_AT_TARGET:
				var face: float = signf(e.position.x - p.position.x) if e != null else p.face
				if face == 0.0:
					face = p.face
				at = p.position + Vector2(r.shot_from.x * face, r.shot_from.y)
				v = Vector2(face * r.shot_speed, -r.shot_rise)
			RelicDef.Pattern.LOB_AT_TARGET:  # lobbed to land on the target
				if e == null:
					return false
				at = p.position + r.shot_from
				var d: Vector2 = e.position - at
				var t: float = maxf(r.shot_min_time, absf(d.x) / maxf(1.0, r.shot_speed))
				v = Vector2(d.x / t, d.y / t - 0.5 * r.shot.gravity * t)
		combat.bullets.add(r.shot, at, v, null, source, false, 1.0 if i % 2 == 0 else -1.0, 0, over)
	return true


## Howl: rings growing out from where it went off, hitting each enemy once.
func _tick_waves(r: RelicDef, n: int, st: Dictionary, delta: float, combat: Combat) -> void:
	if not st.has("waves"):
		return
	var dm: float = 1.0 + r.extra(r.stack_damage, n)
	for w: Dictionary in st.waves:
		w.t += delta
		var reach: float = r.wave_reach * minf(1.0, w.t / maxf(0.01, r.wave_time))
		for e: Enemy in combat.enemies:
			if not e.alive() or (w.hit as Array).has(e) or e.position.distance_to(w.at) - e.def.radius > reach:
				continue
			w.hit.append(e)
			combat.damage_enemy(e, r.wave_damage * dm * Combat.damage_scale(), (e.position - w.at).normalized(),
				r.wave_knock, 2.0, 0.0, false, _source(r))
		if r.wave_wipes_shots:
			combat.bullets.cut_enemy_shots(func(q: Vector2, _rr: float) -> bool: return q.distance_to(w.at) < reach, r.color)
	st.waves = (st.waves as Array).filter(func(w: Dictionary) -> bool: return w.t < r.wave_time + r.wave_linger)


## Orbit: orbs circling the player; each enemy hit at most every 0.25 s; they eat enemy shots.
func _tick_orbit(r: RelicDef, n: int, st: Dictionary, combat: Combat) -> void:
	if not st.has("hits"):
		st.hits = {}
	var dm: float = 1.0 + r.extra(r.stack_damage, n)
	var p: Vector2 = combat.player.position
	for i: int in r.orbit_count:
		var o: Vector2 = p + Vector2.from_angle(combat.t * r.orbit_spin + TAU * i / r.orbit_count) * r.orbit_reach
		for e: Enemy in combat.enemies:
			if not e.alive() or e.position.distance_to(o) > e.def.radius + 9.0:
				continue
			if combat.t - st.hits.get(e, -1.0) < 0.25:
				continue
			st.hits[e] = combat.t
			combat.damage_enemy(e, r.orbit_damage * dm * Combat.damage_scale(), (e.position - p) / r.orbit_reach,
				260.0, 1.0, 0.0, false, _source(r))
		combat.bullets.cut_enemy_shots(func(q: Vector2, _rr: float) -> bool: return q.distance_to(o) < 14.0, r.color)


## Tentacle: lashes on its own at the nearest enemy in reach, from a spot round the rider.
func _tick_lash(r: RelicDef, n: int, st: Dictionary, delta: float, combat: Combat) -> void:
	if r.lash == null:
		return
	var L: TentaclesBehaviour = r.lash
	var p: Vector2 = combat.player.position
	st.cool = maxf(0.0, st.get("cool", 0.0) - delta)
	if st.cool == 0.0:
		var off: Vector2 = Vector2.from_angle(randf() * TAU) * (10.0 + randf() * 22.0)
		var e: Enemy = combat.nearest_enemy(p + off, L.reach)
		if e != null:
			st.lash = { "off": off, "ang": (e.position - (p + off)).angle(), "target": e, "hit": [], "anim": L.time,
				"reach": L.reach, "damage": L.damage * (1.0 + r.extra(r.stack_damage, n)), "amp": 14.0 + randf() * 16.0,
				"waves": 5.0 + randf() * 4.0, "phase": randf() * TAU }
			st.cool = r.lash_every
		else:
			st.cool = 0.1  # look again soon
	var lash: Dictionary = st.get("lash", {})
	if lash.is_empty() or lash.anim <= 0.0:
		return
	lash.anim -= delta
	var target: Enemy = lash.target
	if target != null and target.alive():
		lash.ang = (target.position - (p + lash.off)).angle()
	for q: Vector2 in L._points(p, lash, combat.t):
		for e: Enemy in combat.enemies:
			if not e.alive() or (lash.hit as Array).has(e) or e.position.distance_to(q) > e.def.radius + L.width * 0.7:
				continue
			lash.hit.append(e)
			combat.damage_enemy(e, lash.damage * Combat.damage_scale(), Vector2.from_angle(lash.ang), L.knock, 2.0, 0.0,
				false, _source(r))


func _draw() -> void:
	var combat: Combat = Combat.current
	if combat == null:
		return
	var p: Vector2 = combat.player.position
	for id: StringName in _carried():
		var r: RelicDef = RelicDef.find(id)
		var st: Dictionary = _state(id)
		for w: Dictionary in st.get("waves", []):  # howl rings
			var reach: float = r.wave_reach * minf(1.0, w.t / maxf(0.01, r.wave_time))
			var fade: float = maxf(0.0, 1.0 - w.t / (r.wave_time + r.wave_linger))
			for k: int in 3:
				var rk: float = reach - k * 16.0
				if rk > 0.0:
					draw_arc(w.at, rk, 0.0, TAU, 48, Color(r.color, 0.8 * fade), (4.0 - k) * 1.5)
		if r.action == RelicDef.Action.ORBIT:
			for i: int in r.orbit_count:
				draw_circle(p + Vector2.from_angle(combat.t * r.orbit_spin + TAU * i / r.orbit_count) * r.orbit_reach, 7.0, r.color)
		if r.action == RelicDef.Action.TENTACLE and r.lash != null:
			var lash: Dictionary = st.get("lash", {})
			if not lash.is_empty() and lash.anim > 0.0:
				var pts: PackedVector2Array = r.lash._points(p, lash, combat.t)
				for i: int in range(1, pts.size()):
					draw_line(pts[i - 1], pts[i], r.color, r.lash.width * (1.0 - 0.85 * i / pts.size()))
