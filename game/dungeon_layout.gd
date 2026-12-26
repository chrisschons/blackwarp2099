class_name DungeonLayout
extends RefCounted
## One dungeon run's layout: which rooms, where each sits on the cell grid, and which doors join
## (plans/dungeons.md DG1). DungeonLayout.make(def, seed) builds it; the same seed always gives the
## same layout. Only data and maths: no nodes, no scenes.
##
## The player flies freely and every door works both ways, so a layout whose rooms are all joined
## can always be finished.

## Fresh starts before giving up on a seed.
const ATTEMPTS_MAX: int = 200

## A room in the layout.
class Placed:
	var def: DungeonRoomDef
	## Its top-left cell (the entry's is 0, 0).
	var at: Vector2i
	## On the way from the entry to the guardian (both included).
	var on_path: bool = false

	func rect() -> Rect2i:
		return Rect2i(at, def.cells)

	func center() -> Vector2:
		return (Vector2(at) + Vector2(def.cells) / 2.0) * DungeonRoomDef.CELL

## Two joined doors.
class Link:
	var a: int
	var a_door: String
	var b: int
	var b_door: String
	## Joined after the branches, so there's a second way round.
	var loop: bool = false

var run_seed: int = 0
var rooms: Array[Placed] = []
var links: Array[Link] = []
## Room numbers from the entry to the guardian.
var path: PackedInt32Array = []
## Fresh starts it took (1: the first worked).
var attempts: int = 0

var _def: DungeonDef
var _cells: Dictionary = {}  ## Vector2i → room number
var _joined: Dictionary = {}  ## [room number, door] → [room number, door] on the other side


# ---------------- making one ----------------

## The layout for this seed; null if nothing fits (a def with too few rooms or doors).
static func make(def: DungeonDef, seed_value: int) -> DungeonLayout:
	var spare: DungeonLayout = null  # the first good one, kept in case none gets a loop
	for i: int in ATTEMPTS_MAX:
		if spare != null and i >= def.loop_tries:
			break
		var out: DungeonLayout = DungeonLayout.new()
		out._def = def
		out.run_seed = seed_value
		out.attempts = i + 1
		if not out._build(stream(seed_value, "layout:%d" % i)):
			continue
		if def.loops_max == 0 or def.loop_tries == 0 or out.loop_count() > 0:
			return out
		if spare == null:
			spare = out
	return spare


## A random stream of its own for one part of a run ("layout", "enemies", "rewards"), so changing
## one part never changes another.
static func stream(seed_value: int, part: String) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("%d/%s" % [seed_value, part])
	return rng


func _build(rng: RandomNumberGenerator) -> bool:
	var entries: Array[DungeonRoomDef] = _def.of_kind(DungeonRoomDef.Kind.ENTRY)
	if entries.is_empty():
		return false
	_put(entries[rng.randi_range(0, entries.size() - 1)], Vector2i.ZERO)
	var last: int = 0
	path.append(0)
	for kind: DungeonRoomDef.Kind in _path_kinds(rng):
		last = _grow(last, kind, rng)
		if last < 0:
			return false
		path.append(last)
	for i: int in path:
		rooms[i].on_path = true
	for branch: Array in _branches():
		if not _add_branch(branch, rng):
			return false
	_add_loops(rng)
	return true


## The main path's kinds after the entry, in order, the guardian last.
func _path_kinds(rng: RandomNumberGenerator) -> Array[DungeonRoomDef.Kind]:
	var out: Array[DungeonRoomDef.Kind] = _def.path_always.duplicate()
	var n: int = rng.randi_range(_def.path_min, maxi(_def.path_min, _def.path_max))
	while out.size() < n and not _def.path_fill.is_empty():
		out.append(_def.path_fill[rng.randi_range(0, _def.path_fill.size() - 1)])
	_shuffle(out, rng)
	out.append(DungeonRoomDef.Kind.GUARDIAN)
	return out


func _branches() -> Array[Array]:
	var out: Array[Array] = []
	for i: int in _def.vaults:
		out.append([DungeonRoomDef.Kind.VAULT])
	for i: int in _def.hidden_vaults:
		out.append([DungeonRoomDef.Kind.SMALL, DungeonRoomDef.Kind.VAULT])
	for i: int in _def.rests:
		out.append([DungeonRoomDef.Kind.REST])
	return out


## A side branch off a random main path room (not the entry or the guardian).
func _add_branch(kinds: Array, rng: RandomNumberGenerator) -> bool:
	var from: Array = Array(path.slice(1, -1))
	_shuffle(from, rng)
	for start: int in from:
		var rooms_before: int = rooms.size()
		var last: int = start
		for kind: DungeonRoomDef.Kind in kinds:
			last = _grow(last, kind, rng)
			if last < 0:
				break
		if last >= 0:
			return true
		_undo_to(rooms_before)
	return false


## Joins a new room of this kind onto one of `from`'s unused doors. Its number, or -1: none fits.
## Rooms used least so far are tried first.
func _grow(from: int, kind: DungeonRoomDef.Kind, rng: RandomNumberGenerator) -> int:
	var choices: Array = _def.of_kind(kind)
	_shuffle(choices, rng)
	var fresh_first: Array = []
	for times: int in rooms.size() + 1:
		fresh_first.append_array(choices.filter(func(d: DungeonRoomDef) -> bool: return _times_used(d) == times))
	var open: Array = open_doors(from)
	_shuffle(open, rng)
	for def: DungeonRoomDef in fresh_first:
		for door: String in open:
			var out: Vector2i = rooms[from].at + rooms[from].def.door_out(door)
			var fits: Array = []
			for other: String in def.doors:
				var at: Vector2i = out - def.door_cell(other)
				if DungeonRoomDef.side(other) == DungeonRoomDef.FACING[DungeonRoomDef.side(door)] \
						and _is_free(Rect2i(at, def.cells)):
					fits.append([other, at])
			if fits.is_empty():
				continue
			var pick: Array = fits[rng.randi_range(0, fits.size() - 1)]
			var made: int = _put(def, pick[1])
			_join(from, door, made, pick[0], false)
			return made
	return -1


## Unused doors that already face each other are joined, up to `loops_max`, when the rooms are at
## least `loop_steps_min` doors apart the other way round. Never the guardian's or a vault's: those
## have one way in.
func _add_loops(rng: RandomNumberGenerator) -> void:
	var pairs: Array = []
	for i: int in rooms.size():
		for door: String in open_doors(i):
			var out: Vector2i = rooms[i].at + rooms[i].def.door_out(door)
			var other: int = room_at(out)
			if other <= i:  # (each pair once; -1: nothing there)
				continue
			for back: String in open_doors(other):
				if rooms[other].at + rooms[other].def.door_cell(back) == out \
						and DungeonRoomDef.side(back) == DungeonRoomDef.FACING[DungeonRoomDef.side(door)]:
					pairs.append([i, door, other, back])
	_shuffle(pairs, rng)
	for p: Array in pairs:
		if loop_count() >= _def.loops_max:
			return
		if _one_way_in(p[0]) or _one_way_in(p[2]) or steps_from(p[0])[p[2]] < _def.loop_steps_min:
			continue
		_join(p[0], p[1], p[2], p[3], true)


func _one_way_in(room: int) -> bool:
	return rooms[room].def.kind in [DungeonRoomDef.Kind.GUARDIAN, DungeonRoomDef.Kind.VAULT]


func _put(def: DungeonRoomDef, at: Vector2i) -> int:
	var r: Placed = Placed.new()
	r.def = def
	r.at = at
	rooms.append(r)
	for c: Vector2i in _cells_of(r.rect()):
		_cells[c] = rooms.size() - 1
	return rooms.size() - 1


func _join(a: int, a_door: String, b: int, b_door: String, loop: bool) -> void:
	var l: Link = Link.new()
	l.a = a
	l.a_door = a_door
	l.b = b
	l.b_door = b_door
	l.loop = loop
	links.append(l)
	_joined[[a, a_door]] = [b, b_door]
	_joined[[b, b_door]] = [a, a_door]


## Takes the rooms from number `count` on out again (a branch that didn't fit).
func _undo_to(count: int) -> void:
	while rooms.size() > count:
		for c: Vector2i in _cells_of(rooms.back().rect()):
			_cells.erase(c)
		rooms.pop_back()
	while not links.is_empty() and links.back().b >= count:
		var l: Link = links.pop_back()
		_joined.erase([l.a, l.a_door])
		_joined.erase([l.b, l.b_door])


func _is_free(r: Rect2i) -> bool:
	return _cells_of(r).all(func(c: Vector2i) -> bool: return not _cells.has(c))


func _times_used(def: DungeonRoomDef) -> int:
	return rooms.filter(func(r: Placed) -> bool: return r.def == def).size()


static func _cells_of(r: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			out.append(Vector2i(x, y))
	return out


## (Array.shuffle uses the global random numbers, which would break the seed.)
static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i: int in range(a.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var keep: Variant = a[i]
		a[i] = a[j]
		a[j] = keep


# ---------------- asking it things ----------------

## The guardian's room number.
func guardian() -> int:
	return path[-1]


## The room on this cell, or -1.
func room_at(cell: Vector2i) -> int:
	return _cells.get(cell, -1)


## Where a door leads: [room number, door], or empty when it's not used (its plug stays shut).
func through(room: int, door: String) -> Array:
	return _joined.get([room, door], [])


## A room's doors that lead nowhere.
func open_doors(room: int) -> Array[String]:
	var out: Array[String] = []
	for d: String in rooms[room].def.doors:
		if not _joined.has([room, d]):
			out.append(d)
	return out


func neighbours(room: int) -> PackedInt32Array:
	var out: PackedInt32Array = []
	for l: Link in links:
		if l.a == room:
			out.append(l.b)
		elif l.b == room:
			out.append(l.a)
	return out


func loop_count() -> int:
	return links.filter(func(l: Link) -> bool: return l.loop).size()


## The cells the whole layout covers.
func bounds() -> Rect2i:
	var r: Rect2i = rooms[0].rect()
	for p: Placed in rooms:
		r = r.merge(p.rect())
	return r


## Doors between this room and each other one, by the shortest way (-1: can't be reached).
func steps_from(room: int) -> PackedInt32Array:
	var out: PackedInt32Array = []
	out.resize(rooms.size())
	out.fill(-1)
	out[room] = 0
	var todo: PackedInt32Array = [room]
	while not todo.is_empty():
		var i: int = todo[0]
		todo.remove_at(0)
		for n: int in neighbours(i):
			if out[n] < 0:
				out[n] = out[i] + 1
				todo.append(n)
	return out


## Estimated seconds straight to the guardian, all fights on the way included.
func seconds_direct() -> float:
	var t: float = 0.0
	for i: int in path.size():
		t += rooms[path[i]].def.fight_time
		if i > 0:
			t += _hop(path[i - 1], path[i])
	return t


## Estimated seconds to see every room, doubling back out of each branch, with the guardian last.
func seconds_full() -> float:
	var t: float = 0.0
	for r: Placed in rooms:
		t += r.def.fight_time
	var back: Dictionary = { 0: 0.0 }  # room → seconds from the entry along the tour
	var todo: PackedInt32Array = [0]
	while not todo.is_empty():
		var i: int = todo[-1]
		todo.remove_at(todo.size() - 1)
		for n: int in neighbours(i):
			if not back.has(n) and n != guardian():
				back[n] = back[i] + _hop(i, n)
				t += 2.0 * _hop(i, n)
				todo.append(n)
	var before: int = path[-2]  # the tour ends here instead of back at the entry
	return t - back[before] + _hop(before, guardian())


func _hop(a: int, b: int) -> float:
	var d: Vector2 = (rooms[a].center() - rooms[b].center()).abs()
	return (d.x + d.y) * _def.flight_slack / _def.flight_speed + _def.door_time


## What's wrong with this layout (empty: nothing). For tests and the bench.
func problems() -> PackedStringArray:
	var out: PackedStringArray = []
	var seen: Dictionary = {}
	for i: int in rooms.size():
		for c: Vector2i in _cells_of(rooms[i].rect()):
			if seen.has(c):
				out.append("rooms %d and %d overlap at %s" % [seen[c], i, c])
			seen[c] = i
	var steps: PackedInt32Array = steps_from(0)
	for i: int in steps.size():
		if steps[i] < 0:
			out.append("room %d can't be reached" % i)
	var used: Dictionary = {}
	for l: Link in links:
		var a: Placed = rooms[l.a]
		var b: Placed = rooms[l.b]
		if a.at + a.def.door_out(l.a_door) != b.at + b.def.door_cell(l.b_door) \
				or b.at + b.def.door_out(l.b_door) != a.at + a.def.door_cell(l.a_door):
			out.append("doors %d %s and %d %s don't meet" % [l.a, l.a_door, l.b, l.b_door])
		for d: Array in [[l.a, l.a_door], [l.b, l.b_door]]:
			if used.has(d):
				out.append("door %d %s is used twice" % d)
			used[d] = true
	if rooms[guardian()].def.kind != DungeonRoomDef.Kind.GUARDIAN or neighbours(guardian()).size() != 1:
		out.append("the guardian needs exactly one door in")
	for i: int in rooms.size():
		if rooms[i].def.kind == DungeonRoomDef.Kind.VAULT and neighbours(i).size() != 1:
			out.append("vault %d needs exactly one door in" % i)
	return out


## The layout as text, for comparing two (and for bug reports).
func describe() -> String:
	var lines: PackedStringArray = ["seed %d" % run_seed]
	for i: int in rooms.size():
		lines.append("%d %s at %d, %d" % [i, rooms[i].def.id, rooms[i].at.x, rooms[i].at.y])
	for l: Link in links:
		lines.append("%d %s – %d %s%s" % [l.a, l.a_door, l.b, l.b_door, " (loop)" if l.loop else ""])
	return "\n".join(lines)
