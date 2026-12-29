class_name DungeonRoom
extends Node2D
## What happens in the dungeon room you're in (plans/dungeons.md DG4). DungeonRun adds one to each
## room as you arrive: it runs the fight, with the passages blocked the first time, sets out a vault's
## relics and the rest room's spring, and runs the guardian's fight, its offers and the way out.

## Enemies of a pack come out this far apart.
const APART: float = 34.0
## Enemies hold still this long as you arrive (the fade is still lifting).
const WAIT: float = 0.8
## The passages close this long after you arrive; the offers and the way out come this long after the
## guardian dies.
const SHUT_AFTER: float = 0.4
const EXIT_AFTER: float = 2.5
## The way out opens this far to the side of the offers.
const EXIT_ASIDE: float = 900.0
const OFFER_GAP: float = 210.0
## When the guardian dies the rest go too, in a wave spreading from it this fast. It's over (pieces of
## the ones that break included) after SWEEP_TIME.
const SWEEP_SPEED: float = 5000.0
const SWEEP_TIME: float = 1.6
## Open air each summon in a fight room needs round it.
const OFFER_ROOM: float = 45.0
## No more are coming and nothing has been killed for this long: the passages open anyway, so one
## stuck out of reach can't keep you in.
const STUCK_AFTER: float = 45.0
## The last few enemies are pointed at from the screen's edge.
const POINT_AT: int = 6
const TITLE_TIME: float = 3.0
## Fly this close to the way out to take it.
const EXIT_REACH: float = 110.0

var _area: Area
var _kind: DungeonRoomDef.Kind
var _exit: Tear
var _waiting: Array[Enemy] = []  ## holding still until WAIT is over
var _t: float = 0.0
var _fighting: bool = false
var _waves: WaveSpawner
var _boss: Enemy
var _boss_at: Vector2
var _sweep: float = -1.0  ## seconds since the guardian died, while the rest are going
var _offers: Array[DungeonOffer] = []
var _exit_ready: bool = true  ## off until you've moved away from the way out you turned down
var _since_kill: float = 0.0
var _title: float = 0.0
var _hud: Control


func _ready() -> void:
	name = "DungeonRoom"
	_area = Area.current(self)
	_kind = DungeonRun.layout.rooms[DungeonRun.room].def.kind
	Events.kill.connect(_on_kill)
	if DungeonRun.visited.size() == 1 and DungeonRun.visit() == 1:
		_title = TITLE_TIME
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 4  # with the HUD
	add_child(layer)
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.draw.connect(_draw_hud)
	layer.add_child(_hud)
	_breakables()
	match _kind:
		DungeonRoomDef.Kind.VAULT:
			_vault()
		DungeonRoomDef.Kind.REST:
			for at: Vector2 in spots(DungeonSpot.Kind.HEAL):
				var spring: DungeonSpring = DungeonSpring.new()
				spring.position = at
				_area.add_child(spring)
		DungeonRoomDef.Kind.GUARDIAN:
			_guardian()
		_:
			_hazards()
			_fight()


func spots(kind: DungeonSpot.Kind) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for n: Node in _area.find_children("*", "DungeonSpot"):
		if (n as DungeonSpot).kind == kind:
			out.append((n as DungeonSpot).global_position)
	return out


## The room's hazards (DungeonHazard), at some of its HAZARD spots.
func _hazards() -> void:
	var at: Array[Dictionary] = []
	for n: Node in _area.find_children("*", "DungeonSpot"):
		if (n as DungeonSpot).kind == DungeonSpot.Kind.HAZARD:
			at.append({ "at": (n as DungeonSpot).global_position, "turn": (n as DungeonSpot).global_rotation })
	for h: Dictionary in DungeonFill.hazards(DungeonRun.def, DungeonRun.layout, DungeonRun.room, at, _area.solids):
		var made: DungeonHazard = DungeonHazard.new()
		made.def = h.def
		made.offset = h.offset
		made.position = at[h.at].at
		made.rotation = at[h.at].turn
		_area.add_child(made)


## Things to break (Breakable), along the terrain. The same ones each time; broken ones stay broken.
func _breakables() -> void:
	var clear: PackedVector2Array = []
	for n: Node in _area.find_children("*", "DungeonDoor") + _area.find_children("*", "Entrance"):
		clear.append((n as Node2D).global_position)
	for n: Node in _area.find_children("*", "DungeonSpot"):
		if (n as DungeonSpot).kind != DungeonSpot.Kind.FOE:
			clear.append((n as DungeonSpot).global_position)
	var made: Array[Dictionary] = DungeonFill.breakables(DungeonRun.def, DungeonRun.layout, DungeonRun.room, _area.size, clear, _area.solids)
	for i: int in made.size():
		if DungeonRun.is_broken(i):
			continue
		var b: Breakable = Breakable.new()
		b.def = made[i].def
		b.position = made[i].at
		b.rotation = made[i].turn
		b.broke.connect(DungeonRun.set_broken.bind(i))
		_area.add_child(b)


# ---------------- enemies ----------------

## A fight: enemies waiting at the room's spots, then more of the same style out of tears for a
## while. All dead: the room is clear. It starts over each time you come back, unless you cleared it
## a moment ago (DungeonRun.refill). The first time, the passages are blocked until it's won; after
## that you come and go as you like.
func _fight() -> void:
	_lay_out_found()
	DungeonRun.refill()
	if DungeonRun.is_down():
		return
	var danger: float = DungeonRun.danger()
	var lots: Array[DungeonFoe] = DungeonFill.foes(DungeonRun.def, DungeonRun.layout, DungeonRun.room, DungeonRun.visit(), DungeonRun.number, danger)
	var at: Array = Array(spots(DungeonSpot.Kind.FOE))
	if at.is_empty() or lots.is_empty():
		return
	DungeonLayout.shuffle(at, DungeonLayout.stream(DungeonRun.layout.run_seed, "spots:%d:%d" % [DungeonRun.room, DungeonRun.visit()]))
	for i: int in lots.size():
		for k: int in lots[i].pack:
			_put(lots[i].enemy, place(_area.solids, lots[i], at[i % at.size()], k + lots[i].pack * (i / at.size())))
	_waves = WaveSpawner.new()
	_waves.wave = DungeonFill.wave(DungeonRun.def, DungeonRun.layout.rooms[DungeonRun.room].def, DungeonFill.cast(DungeonRun.def, DungeonRun.layout, DungeonRun.room, DungeonRun.visit(), DungeonRun.number, danger), DungeonRun.number, danger)
	_waves.in_view = true
	_waves.count_all = true
	_area.add_child(_waves)
	_fighting = true
	if not DungeonRun.opened():
		_shut_in(func() -> bool: return _fighting and not DungeonRun.opened())


func _cleared() -> void:
	_fighting = false
	DungeonRun.set_down()
	Events.room_cleared.emit()
	_free()
	var summons: Array[WeaponDef] = DungeonRun.room_offers()
	if not summons.is_empty() and not Combat.current.player.dead:
		DungeonRun.found[DungeonRun.room] = summons
		_lay_out_found()


## Block the passages once you're well inside, if `still` says so by then.
func _shut_in(still: Callable) -> void:
	await get_tree().create_timer(SHUT_AFTER, false).timeout
	if still.call():
		_doors(true)


## The passages clear, for good.
func _free() -> void:
	if DungeonRun.opened():
		return
	DungeonRun.set_opened()
	_doors(false)


## Where the k-th of a lot goes, near `at`: in the air, on the nearest terrain or on the ground.
static func place(solids: Solids, foe: DungeonFoe, at: Vector2, k: int) -> Vector2:
	var r: float = foe.enemy.radius
	if foe.where == DungeonFoe.Where.SURFACE:
		var edge: Dictionary = solids.nearest_edge(at + Vector2(k * APART, 0.0), 900.0)
		if not edge.is_empty():
			var p: Dictionary = solids.edge_point(edge)
			return (p.point as Vector2) + (p.normal as Vector2) * r * 0.8
	if foe.where == DungeonFoe.Where.GROUND:
		var from: Vector2 = solids.push_out(at + Vector2(k * APART, 0.0), r)
		var y: float = FoeKit.floor_y(solids, from, 1500.0)
		return Vector2(from.x, y - r) if not is_nan(y) else from
	if k == 0:
		return solids.push_out(at, r)
	return solids.push_out(at + Vector2.from_angle(k * 2.4) * APART * sqrt(float(k)), r)


func _put(def: EnemyDef, at: Vector2, health: float = 1.0) -> Enemy:
	var e: Enemy = Enemy.new()
	e.def = def
	e.respawns = false
	e.health = health
	e.position = at
	_area.add_child(e)
	e.set_physics_process(false)
	_waiting.append(e)
	return e


func _on_kill(_source: HitSource, e: Enemy) -> void:
	DungeonRun.kills += 1
	_since_kill = 0.0
	if _kind == DungeonRoomDef.Kind.GUARDIAN:
		if e == _boss:
			_boss_at = e.position
			_won.call_deferred()  # (not in the middle of the shots' own step)


# ---------------- vaults ----------------

func _vault() -> void:
	if DungeonRun.is_down():
		return
	var at: PackedVector2Array = spots(DungeonSpot.Kind.OFFER)
	var ids: Array[StringName] = DungeonFill.offers(DungeonRun.layout, DungeonRun.room, DungeonRun.relic_ids())
	var made: Array[RelicOffer] = []
	for i: int in mini(at.size(), ids.size()):
		var o: RelicOffer = RelicOffer.new()
		o.relic = RelicDef.find(ids[i])
		o.id = ids[i]
		o.position = at[i]
		_area.add_child(o)
		made.append(o)
	for o: RelicOffer in made:  # take one and the others go
		o.taken.connect(func() -> void:
			DungeonRun.set_down()
			for other: RelicOffer in made:
				if other != o:
					other.fade())


# ---------------- the guardian ----------------

func _guardian() -> void:
	var at: PackedVector2Array = spots(DungeonSpot.Kind.BOSS)
	if at.is_empty() or DungeonRun.def.guardians.is_empty():
		return
	if DungeonRun.is_down():
		_lay_out(DungeonRun.reward, at[0])
		_open_exit(at[0])
		return
	_boss = _put(DungeonFill.guardian(DungeonRun.def, DungeonRun.layout), at[0], DungeonRun.def.guardian_health)
	_shut_in(func() -> bool: return is_instance_valid(_boss) and _boss.alive())
	var wave: WaveDef = DungeonFill.guardian_wave(DungeonRun.def, DungeonRun.layout, DungeonRun.number, DungeonRun.danger())
	if wave != null:
		_waves = WaveSpawner.new()
		_waves.wave = wave
		_waves.in_view = true
		_waves.count_all = true
		_area.add_child(_waves)


func _won() -> void:
	DungeonRun.set_down()
	_free()
	var combat: Combat = Combat.current
	if _waves != null:
		_waves.stop()
	_sweep = 0.0
	_sweep_out()
	if combat.player.dead:
		return
	combat.player.hp = combat.player.max_hp
	DungeonRun.reward = DungeonRun.guardian_offers()
	var at: Vector2 = spots(DungeonSpot.Kind.BOSS)[0]
	await get_tree().create_timer(EXIT_AFTER, false).timeout  # (its body breaks up there first)
	_lay_out(DungeonRun.reward, at)
	_open_exit(at)


## Everyone left stops where they are, and goes when the wave from the guardian reaches them.
func _sweep_out() -> void:
	var combat: Combat = Combat.current
	for e: Enemy in combat.enemies.duplicate():
		if not e.alive() or e is Breakable or e is TentacleTarget:
			continue
		e.set_physics_process(false)
		if e.position.distance_to(_boss_at) <= _sweep * SWEEP_SPEED:
			combat.damage_enemy(e, 99999.0, Vector2.ZERO, 0.0)
			if e.alive():  # (shielded)
				e.die()
	combat.bullets.cut_enemy_shots(func(_p: Vector2, _r: float) -> bool: return true, Color("#ece4d0"))


# ---------------- offers ----------------

## What a guardian or a fight left, in a row round `at`.
func _lay_out(left: Array[WeaponDef], at: Vector2) -> void:
	for i: int in left.size():
		_put_down(left[i], 1, at + _in_row(i, left.size()), true)


static func _in_row(i: int, n: int) -> Vector2:
	return Vector2((i - (n - 1) / 2.0) * OFFER_GAP, 0.0)


## The summons this room's fight left, at the enemy spot nearest you with open air for all of them.
func _lay_out_found() -> void:
	var left: Array[WeaponDef] = []
	left.assign(DungeonRun.found.get(DungeonRun.room, []))
	if left.is_empty():
		return
	var from: Vector2 = Combat.current.player.position
	var best: Vector2 = Vector2.INF
	for at: Vector2 in spots(DungeonSpot.Kind.FOE):
		var open: bool = range(left.size()).all(func(i: int) -> bool:
			return _area.solids.push_out(at + _in_row(i, left.size()), OFFER_ROOM).is_equal_approx(at + _in_row(i, left.size())))
		if open and (best == Vector2.INF or at.distance_to(from) < best.distance_to(from)):
			best = at
	_lay_out(left, best if best != Vector2.INF else _area.solids.push_out(from, OFFER_ROOM))


func _put_down(w: WeaponDef, n: int, at: Vector2, fresh: bool) -> void:
	var o: DungeonOffer = DungeonOffer.new()
	o.weapon = w
	o.copies = n
	o.fresh = fresh
	o.position = at
	o.taken.connect(_on_taken)
	_offers.append(o)
	_area.add_child(o)


## One was taken: the others go, and what you gave up stays here till you leave the room. After a
## guardian the run is kept from the next dungeon on (so quitting now doesn't lose it).
func _on_taken(o: DungeonOffer, dropped: WeaponDef, n: int) -> void:
	Sfx.play(&"ui_select")
	for x: DungeonOffer in _offers.duplicate():
		if x == o or (o.fresh and x.fresh):
			Combat.current.fx.sparks(x.global_position, x.weapon.main_color(), 14 if x == o else 6, 0.7)
			_offers.erase(x)
			x.queue_free()
	if o.fresh and _kind == DungeonRoomDef.Kind.GUARDIAN:
		DungeonRun.reward = []
	elif o.fresh:
		DungeonRun.found[DungeonRun.room] = []
	if dropped != null:
		_put_down(dropped, n, o.position, false)
	if _kind == DungeonRoomDef.Kind.GUARDIAN:
		DungeonRun.checkpoint(DungeonRun.number + 1, -1)


# ---------------- the passages and the way out ----------------

func _doors(shut: bool) -> void:
	for n: Node in _area.find_children("*", "DungeonDoor"):
		if shut:
			(n as DungeonDoor).shut()
		else:
			(n as DungeonDoor).unshut()


## The way out, clear of the offers at `at`: on the side with more room.
func _open_exit(at: Vector2) -> void:
	var side: Vector2 = Vector2(EXIT_ASIDE, 0.0)
	if _area.solids.has_point(at + side):
		side = -side
	at = _area.solids.push_out(at + side, EXIT_REACH)
	_exit = Tear.new()
	_exit.size = Vector2(460, 460)
	_exit.start_open = false
	_exit.debug_key = KEY_NONE
	_exit.position = at
	_area.add_child(_exit)
	_exit.open()


func _physics_process(delta: float) -> void:
	_t += delta
	_title = maxf(0.0, _title - delta)
	Redraw.once(_hud)
	if _t >= WAIT and not _waiting.is_empty():
		for i: int in _waiting.size():
			if is_instance_valid(_waiting[i]):
				_waiting[i].set_physics_process(true)
		_waiting.clear()
	if _sweep >= 0.0:
		_sweep += delta
		_sweep_out()
		if _sweep >= SWEEP_TIME:
			_sweep = -1.0
	if _fighting and _waves.all_clear:  # (all of them: pieces of ones that broke, and what a hive let out)
		var left: Array[Enemy] = Combat.current.enemies.filter(func(e: Enemy) -> bool: return e.alive() and not e is TentacleTarget and not e is Breakable)
		for e: Enemy in left:
			e.hunts = true  # the last ones come to you
		if left.is_empty():
			_cleared()
		_since_kill += delta
		if _since_kill > STUCK_AFTER:
			_free()
	if _exit == null or _exit.open_amount < 0.8 or Combat.current == null or Combat.current.player.dead:
		return
	var near: bool = Combat.current.player.position.distance_to(_exit.global_position) < EXIT_REACH
	if near and _exit_ready:
		DungeonRun.win()
	_exit_ready = not near


# ---------------- on the HUD: where you are, and the last enemies ----------------

func _alive() -> Array[Enemy]:
	return Combat.current.enemies.filter(func(e: Enemy) -> bool:
		return is_instance_valid(e) and e.alive() and not e is TentacleTarget and not e is Breakable)


func _status() -> String:
	if _kind == DungeonRoomDef.Kind.GUARDIAN:
		if not DungeonRun.is_down():
			return "Beat the guardian"
		return ("Take one, then the way out" if not DungeonRun.reward.is_empty() else "The way out is open") if _exit != null else ""
	if not _fighting:
		return "Take a summon" if _summons_left() else ""
	if _waves.all_clear:
		return "%d left" % _alive().size()
	return "Clear the room"


## Are there summons here from the fight you won?
func _summons_left() -> bool:
	return _kind != DungeonRoomDef.Kind.GUARDIAN and _offers.any(func(o: DungeonOffer) -> bool: return o.fresh)


func _draw_hud() -> void:
	if Combat.current == null or not DungeonRun.active():
		return
	var status: String = _status()
	var w: float = _hud.size.x
	# (on one line: the HUD's banners come in just under it)
	label(_hud, "DUNGEON %d%s" % [DungeonRun.number, "  ·  " + status if status != "" else ""], Vector2(w / 2.0, 34.0), 18, Color("#ece4d0"))
	if _title > 0.0:
		label(_hud, "DUNGEON %d" % DungeonRun.number, Vector2(w / 2.0, _hud.size.y * 0.3), 64, Color(Color("#ece4d0"), minf(1.0, _title / 0.6)))
	if not _fighting:
		if _summons_left():
			for o: DungeonOffer in _offers:
				point_at(_hud, o.global_position, o.weapon.main_color())
		return
	if not _waves.all_clear:
		return
	var left: Array[Enemy] = _alive()
	if left.size() > POINT_AT:
		return
	for e: Enemy in left:
		point_at(_hud, e.global_position, e.def.color)


## An arrow at the screen's edge toward `at`, while it's off screen.
static func point_at(hud: Control, at: Vector2, color: Color) -> void:
	var mark: Dictionary = WaveSpawner.edge_mark(hud.get_viewport().get_canvas_transform() * at, hud.size, 26.0)
	if mark.is_empty():
		return
	var out: Vector2 = mark.out
	var tip: PackedVector2Array = [mark.at + out * 14.0, mark.at - out * 8.0 + mark.along * 13.0,
		mark.at - out * 8.0 - mark.along * 13.0]
	hud.draw_colored_polygon(tip, color)
	tip.append(tip[0])
	hud.draw_polyline(tip, Fx.INK, 3.0)


## A centred line with an outline, on a HUD.
static func label(hud: Control, line: String, at: Vector2, size: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	at.x -= font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	hud.draw_string_outline(font, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(5, size / 6), Color(Fx.INK, color.a))
	hud.draw_string(font, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
