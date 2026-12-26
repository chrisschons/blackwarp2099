class_name DungeonRoom
extends Node2D
## What happens in the dungeon room you're in (plans/dungeons.md DG4). DungeonRun adds one to each
## room as you arrive: it runs the fight, sets out a vault's relics and the rest room's spring, and
## runs the guardian's fight and the way out.

## Enemies of a pack come out this far apart.
const APART: float = 34.0
## Enemies hold still this long as you arrive (the fade is still lifting).
const WAIT: float = 0.8
## The guardian's door shuts this long after you arrive; the way out opens this long after it dies
## (time to pick up what it dropped).
const SHUT_AFTER: float = 0.4
const EXIT_AFTER: float = 2.5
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


func _ready() -> void:
	name = "DungeonRoom"
	_area = Area.current(self)
	_kind = DungeonRun.layout.rooms[DungeonRun.room].def.kind
	Events.kill.connect(_on_kill)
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


# ---------------- enemies ----------------

## A fight: enemies waiting at the room's spots, then more of the same style out of tears for a
## while. All dead: the room is clear. It starts over each time you come back, unless you cleared it
## a moment ago (DungeonRun.refill).
func _fight() -> void:
	DungeonRun.refill()
	if DungeonRun.is_down():
		return
	var danger: float = DungeonRun.danger()
	var lots: Array[DungeonFoe] = DungeonFill.foes(DungeonRun.def, DungeonRun.layout, DungeonRun.room, DungeonRun.visit(), danger)
	var at: Array = Array(spots(DungeonSpot.Kind.FOE))
	if at.is_empty() or lots.is_empty():
		return
	DungeonLayout.shuffle(at, DungeonLayout.stream(DungeonRun.layout.run_seed, "spots:%d:%d" % [DungeonRun.room, DungeonRun.visit()]))
	for i: int in lots.size():
		for k: int in lots[i].pack:
			_put(lots[i].enemy, _place(lots[i], at[i % at.size()], k + lots[i].pack * (i / at.size())))
	_waves = WaveSpawner.new()
	_waves.wave = DungeonFill.wave(DungeonRun.def, DungeonRun.layout.rooms[DungeonRun.room].def, DungeonFill.cast(DungeonRun.def, DungeonRun.layout, DungeonRun.room, DungeonRun.visit(), danger), danger)
	_waves.in_view = true
	_area.add_child(_waves)
	_fighting = true


func _cleared() -> void:
	_fighting = false
	DungeonRun.set_down()
	Events.room_cleared.emit()
	if _kind == DungeonRoomDef.Kind.ARENA and DungeonRun.first_time():
		DungeonRun.drop_weapon(Combat.current.player.position + Vector2(0, -60))


func _place(foe: DungeonFoe, at: Vector2, k: int) -> Vector2:
	var r: float = foe.enemy.radius
	if foe.where == DungeonFoe.Where.SURFACE:
		var edge: Dictionary = _area.solids.nearest_edge(at + Vector2(k * APART, 0.0), 900.0)
		if not edge.is_empty():
			var p: Dictionary = _area.solids.edge_point(edge)
			return (p.point as Vector2) + (p.normal as Vector2) * r * 0.8
	if foe.where == DungeonFoe.Where.GROUND:
		var from: Vector2 = _area.solids.push_out(at + Vector2(k * APART, 0.0), r)
		var y: float = FoeKit.floor_y(_area.solids, from, 1500.0)
		return Vector2(from.x, y - r) if not is_nan(y) else from
	if k == 0:
		return _area.solids.push_out(at, r)
	return _area.solids.push_out(at + Vector2.from_angle(k * 2.4) * APART * sqrt(float(k)), r)


func _put(def: EnemyDef, at: Vector2) -> Enemy:
	var e: Enemy = Enemy.new()
	e.def = def
	e.respawns = false
	e.position = at
	_area.add_child(e)
	e.set_physics_process(false)
	_waiting.append(e)
	return e


func _on_kill(_source: HitSource, e: Enemy) -> void:
	DungeonRun.kills += 1
	if _kind == DungeonRoomDef.Kind.GUARDIAN:
		if e == _boss:
			_won()
		return
	DungeonRun.maybe_drop(e.position)


# ---------------- vaults ----------------

func _vault() -> void:
	if DungeonRun.is_down():
		return
	var at: PackedVector2Array = spots(DungeonSpot.Kind.OFFER)
	var ids: Array[StringName] = DungeonFill.offers(DungeonRun.layout, DungeonRun.room, DungeonRun.relic_ids())
	var made: Array[DungeonOffer] = []
	for i: int in mini(at.size(), ids.size()):
		var o: DungeonOffer = DungeonOffer.new()
		o.relic = RelicDef.find(ids[i])
		o.id = ids[i]
		o.position = at[i]
		_area.add_child(o)
		made.append(o)
	for o: DungeonOffer in made:  # take one and the others go
		o.taken.connect(func() -> void:
			DungeonRun.set_down()
			for other: DungeonOffer in made:
				if other != o:
					other.fade())


# ---------------- the guardian ----------------

func _guardian() -> void:
	var at: PackedVector2Array = spots(DungeonSpot.Kind.BOSS)
	if at.is_empty() or DungeonRun.def.guardians.is_empty():
		return
	if DungeonRun.is_down():
		_open_exit(at[0])
		return
	_boss = _put(DungeonFill.guardian(DungeonRun.def, DungeonRun.layout), at[0])
	await get_tree().create_timer(SHUT_AFTER, false).timeout
	if is_instance_valid(_boss) and _boss.alive():
		_doors(true)


func _won() -> void:
	DungeonRun.set_down()
	_doors(false)
	for e: Enemy in Combat.current.enemies.duplicate():  # what it let out goes with it
		if e.alive() and e != _boss:
			Combat.current.damage_enemy(e, 9999.0, Vector2.ZERO, 0.0)
	await get_tree().create_timer(EXIT_AFTER, false).timeout
	_open_exit(spots(DungeonSpot.Kind.BOSS)[0])


func _doors(shut: bool) -> void:
	for n: Node in _area.find_children("*", "DungeonDoor"):
		if shut:
			(n as DungeonDoor).shut()
		else:
			(n as DungeonDoor).unshut()


func _open_exit(at: Vector2) -> void:
	_exit = Tear.new()
	_exit.size = Vector2(460, 460)
	_exit.start_open = false
	_exit.debug_key = KEY_NONE
	_exit.position = at
	_area.add_child(_exit)
	_exit.open()


func _physics_process(delta: float) -> void:
	_t += delta
	if _t >= WAIT and not _waiting.is_empty():
		for i: int in _waiting.size():
			if is_instance_valid(_waiting[i]):
				_waiting[i].set_physics_process(true)
		_waiting.clear()
	if _fighting and _waves.all_clear:  # (all of them: pieces of ones that broke, and what a hive let out)
		var left: Array[Enemy] = Combat.current.enemies.filter(func(e: Enemy) -> bool: return e.alive() and not e is TentacleTarget)
		for e: Enemy in left:
			e.hunts = true  # the last ones come to you
		if left.is_empty():
			_cleared()
	if _exit == null or _exit.open_amount < 0.8 or Combat.current == null or Combat.current.player.dead:
		return
	if Combat.current.player.position.distance_to(_exit.global_position) < EXIT_REACH:
		_exit = null
		DungeonRun.win()
