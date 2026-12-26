class_name DungeonRoom
extends Node2D
## What happens in the dungeon room you're in (plans/dungeons.md DG4). DungeonRun adds one to each
## room as you arrive: it puts out the enemies you haven't killed yet, starts the arena's wave, sets
## out a vault's relics and the rest room's spring, and runs the guardian's fight and the way out.

## Enemies of a pack come out this far apart.
const APART: float = 34.0
## Enemies hold still this long as you arrive (the fade is still lifting).
const WAIT: float = 0.8
## The guardian's door shuts this long after you arrive; the way out opens this long after it dies
## (time to pick up what it dropped).
const SHUT_AFTER: float = 0.4
const EXIT_AFTER: float = 2.5
## Fly this close to the way out to take it.
const EXIT_REACH: float = 70.0

var _area: Area
var _kind: DungeonRoomDef.Kind
var _exit: Tear
var _waiting: Array[Enemy] = []  ## holding still until WAIT is over
var _t: float = 0.0


func _ready() -> void:
	name = "DungeonRoom"
	_area = Area.current(self)
	_kind = DungeonRun.layout.rooms[DungeonRun.room].def.kind
	Events.kill.connect(_on_kill)
	match _kind:
		DungeonRoomDef.Kind.ARENA:
			_arena()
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
			_foes()


func spots(kind: DungeonSpot.Kind) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for n: Node in _area.find_children("*", "DungeonSpot"):
		if (n as DungeonSpot).kind == kind:
			out.append((n as DungeonSpot).global_position)
	return out


# ---------------- enemies ----------------

func _foes() -> void:
	var at: Array = Array(spots(DungeonSpot.Kind.FOE))
	if at.is_empty():
		return
	DungeonLayout.shuffle(at, DungeonLayout.stream(DungeonRun.layout.run_seed, "spots:%d" % DungeonRun.room))
	var lots: Array[DungeonFoe] = DungeonFill.foes(DungeonRun.def, DungeonRun.layout, DungeonRun.room)
	var number: int = 0
	for i: int in lots.size():
		for k: int in lots[i].pack:
			if not DungeonRun.is_down(number):
				_put(lots[i].enemy, _place(lots[i], at[i % at.size()], k + i / at.size()), number)
			number += 1


func _place(foe: DungeonFoe, at: Vector2, k: int) -> Vector2:
	var r: float = foe.enemy.radius
	if foe.where == DungeonFoe.Where.SURFACE:
		var edge: Dictionary = _area.solids.nearest_edge(at + Vector2(k * APART, 0.0), 900.0)
		if not edge.is_empty():
			var p: Dictionary = _area.solids.edge_point(edge)
			return (p.point as Vector2) + (p.normal as Vector2) * r * 0.8
	if k == 0:
		return at
	return _area.solids.push_out(at + Vector2.from_angle(k * 2.4) * APART * sqrt(float(k)), r)


func _put(def: EnemyDef, at: Vector2, number: int) -> Enemy:
	var e: Enemy = Enemy.new()
	e.def = def
	e.respawns = false
	e.position = at
	e.set_meta(&"number", number)
	_area.add_child(e)
	e.set_physics_process(false)
	_waiting.append(e)
	return e


func _on_kill(_source: HitSource, e: Enemy) -> void:
	DungeonRun.kills += 1
	if e.has_meta(&"number"):
		DungeonRun.set_down(e.get_meta(&"number"))
	if _kind == DungeonRoomDef.Kind.GUARDIAN:
		if e.has_meta(&"guardian"):
			_won()
		return
	DungeonRun.maybe_drop(e.position)


## The arena: a wave of rushers. Clearing it always gives a weapon or a summon. Leave halfway and it
## starts over.
func _arena() -> void:
	if DungeonRun.is_down(0) or DungeonRun.def.arena_wave == null:
		return
	var w: WaveSpawner = WaveSpawner.new()
	w.wave = DungeonRun.def.arena_wave
	w.cleared.connect(func() -> void:
		DungeonRun.set_down(0)
		DungeonRun.drop_weapon(Combat.current.player.position + Vector2(0, -60)))
	_area.add_child(w)


# ---------------- vaults ----------------

func _vault() -> void:
	if DungeonRun.is_down(0):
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
			DungeonRun.set_down(0)
			for other: DungeonOffer in made:
				if other != o:
					other.fade())


# ---------------- the guardian ----------------

func _guardian() -> void:
	var at: PackedVector2Array = spots(DungeonSpot.Kind.BOSS)
	if at.is_empty() or DungeonRun.def.guardian == null:
		return
	if DungeonRun.is_down(0):
		_open_exit(at[0])
		return
	var e: Enemy = _put(DungeonRun.def.guardian, at[0], 0)
	e.set_meta(&"guardian", true)
	await get_tree().create_timer(SHUT_AFTER, false).timeout
	if e.alive():
		_doors(true)


func _won() -> void:
	_doors(false)
	for e: Enemy in Combat.current.enemies.duplicate():  # what it let out goes with it
		if e.alive() and not e.has_meta(&"guardian"):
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
	_exit.size = Vector2(300, 300)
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
	if _exit == null or _exit.open_amount < 0.8 or Combat.current == null or Combat.current.player.dead:
		return
	if Combat.current.player.position.distance_to(_exit.global_position) < EXIT_REACH:
		_exit = null
		DungeonRun.win()
