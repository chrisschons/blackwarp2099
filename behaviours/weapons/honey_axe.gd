@tool
class_name HoneyAxeBehaviour
extends WeaponBehaviour
## THE HONEY AXE (L5): throws the axe like a boomerang (its `on_fire`, `limit` 1, every `cooldown`).
## Each hit by the axe itself releases `bees_per_hit` bees there (`bee`), homing and stinging; each
## time, `red_bee_chance` makes one of them a big red bee (`red_bee`). Bees never make bees (their
## hits carry their own source), and no more than `bees_max` are out at once. Goopy, yellow,
## dripping honey.

@export var bee: ProjectileDef
@export var red_bee: ProjectileDef
@export_range(1, 8, 1) var bees_per_hit: int = 2
@export_range(0, 1, 0.01) var red_bee_chance: float = 0.35
@export_range(0, 200, 1) var bees_max: int = 24
## The bees' hits' proc (low: many small stings).
@export_range(0, 2, 0.05) var bee_proc: float = 0.2
## Honey drips falling off the axe in flight, per second.
@export_range(0, 60, 1) var drips: float = 18.0

const HONEY: Color = Color("#ffbf1f")
const HONEY_DARK: Color = Color("#c27a08")
const WOOD: Color = Color("#5a3a22")
const BEE_STRIPE: Color = Color("#1a1410")
const WING: Color = Color(1.0, 1.0, 1.0, 0.55)


## How many bees a hit may release with `out` already out (the cap holds).
static func bees_to_spawn(out: int, cap: int, n: int) -> int:
	return clampi(cap - out, 0, n)


## Does this spawn include a red bee?
static func red_roll(chance: float) -> bool:
	return randf() < chance


## Only the axe's own hits make bees (not a bee's, not a relic's).
static func makes_bees(hit_by: HitSource, axe: HitSource) -> bool:
	return hit_by != null and hit_by == axe


func tick(slot: PrimarySlot, w: WeaponDef, st: Dictionary, held: bool, delta: float) -> void:
	var combat: Combat = Combat.current
	_listen(slot, w, st)
	_overlay(w, slot, st).queue_redraw()
	slot.plain_tick(w, st, held, delta)
	var src: HitSource = _bee_source(w, st)
	var bees: int = 0
	var reds: int = 0
	var axe: HitSource = slot.source_of(w)
	var b: Bullets = combat.bullets
	for i: int in b._pos.size():
		if b._src[i] == src:
			bees += 1
			if b._def[i] == red_bee:
				reds += 1
		elif b._src[i] == axe and randf() < drips * delta:
			combat.fx.play(EffectDef.find(&"honey-drip"), { "at": b._pos[i], "color": HONEY })
	st.bees_out = bees
	var key: String = "%d:bees" % slot.get_instance_id()
	Sfx.hold(key, &"bees", bees > 0, slot.player.position, 0.9 + minf(bees, 24) * 0.012)
	Sfx.hold_gain(key, clampf(0.25 + bees / 16.0, 0.25, 1.0))  # quiet with a few, full with a swarm
	Sfx.hold("%d:red_bee" % slot.get_instance_id(), &"red_bee", reds > 0, slot.player.position)
	if not st.get("thrown", false) and randf() < delta * 3.0:  # the held axe drips too
		combat.fx.play(EffectDef.find(&"honey-drip"),
			{ "at": slot.player.position + _head(slot.player.face), "color": HONEY })


func _bee_source(w: WeaponDef, st: Dictionary) -> HitSource:
	if not st.has("bee_source"):
		var s: HitSource = HitSource.of_weapon(w)
		s.proc = bee_proc
		st.bee_source = s
	return st.bee_source


## Hear the axe's hits (once per slot; it lets go when the slot leaves).
func _listen(slot: PrimarySlot, w: WeaponDef, st: Dictionary) -> void:
	if st.has("listening"):
		return
	var cb: Callable = func(source: HitSource, e: Enemy, _info: Dictionary) -> void:
		if is_instance_valid(slot) and slot.list().has(w) and makes_bees(source, slot.source_of(w)):
			release_bees(slot, w, st, e.position, e.def.radius)
	Events.hit.connect(cb)
	slot.tree_exiting.connect(Callable(Events, &"disconnect").bind(&"hit", cb), CONNECT_ONE_SHOT)
	st.listening = true


## Bees out of a hit at `at` (an enemy of radius `r`: they start just outside it and fly out before
## they turn and home), as many as the cap allows; maybe one red. Returns how many.
func release_bees(_slot: PrimarySlot, w: WeaponDef, st: Dictionary, at: Vector2, r: float = 0.0) -> int:
	var combat: Combat = Combat.current
	var src: HitSource = _bee_source(w, st)
	var n: int = bees_to_spawn(combat.bullets.count_from(src), bees_max, bees_per_hit)
	if n == 0 or bee == null:
		return 0
	var red: bool = red_bee != null and red_roll(red_bee_chance)
	for i: int in n:
		var def: ProjectileDef = red_bee if red and i == 0 else bee
		var out: Vector2 = Vector2.from_angle(randf() * TAU)
		var v: Vector2 = out * (def.speed + randf() * def.speed_random)
		combat.bullets.add(def, at + out * (r + def.radius + 4.0), v, null, src, false, 1.0 if i % 2 == 0 else -1.0)
	combat.fx.play(EffectDef.find(&"honey-drip"), { "at": at, "color": HONEY })
	st.spawns = st.get("spawns", 0) + 1
	if red:
		st.reds = st.get("reds", 0) + 1
	return n


func speed(_st: Dictionary) -> float:
	return 1.0


# ---------------- the look ----------------

static func _head(face: float) -> Vector2:
	return Vector2(14.0 * face, -10.0)


func draw(canvas: Node2D, slot: PrimarySlot, w: WeaponDef, st: Dictionary) -> void:
	var combat: Combat = Combat.current
	if combat == null:
		return
	var face: float = slot.player.face
	var t: float = combat.t
	var thrown: bool = combat.bullets.count_from(slot.source_of(w)) > 0
	st.thrown = thrown
	if not thrown:  # the axe in hand: a stubby handle, a goopy head, a drip forming
		var hand: Vector2 = Vector2(-4.0 * face, 10.0)
		var head: Vector2 = _head(face)
		canvas.draw_line(hand, head, WOOD, 4.0)
		var blob: PackedVector2Array = []
		for i: int in 14:
			var a: float = TAU * i / 14.0
			var wob: float = 1.0 + 0.12 * sin(t * 5.0 + i * 1.3)
			blob.append(head + Vector2(cos(a) * 11.0 * wob * face + 3.0 * face, sin(a) * 8.0 * wob))
		canvas.draw_colored_polygon(blob, HONEY)
		blob.append(blob[0])
		canvas.draw_polyline(blob, HONEY_DARK, 1.5, true)
		canvas.draw_circle(head + Vector2(5.0 * face, -3.0), 2.5, Color(1, 1, 0.85, 0.8))  # the shine
		var k: float = fmod(t * 0.9, 1.0)  # a drip stretching off the bottom
		canvas.draw_line(head + Vector2(2.0 * face, 6.0), head + Vector2(2.0 * face, 6.0 + k * 10.0), HONEY, 3.0 * (1.0 - k) + 1.0)
		canvas.draw_circle(head + Vector2(2.0 * face, 7.0 + k * 10.0), 2.5 * (1.0 - k * 0.4), HONEY)


## The bees drawn over the shots (an overlay on the bullets node): stripes and flickering wings.
func _overlay(w: WeaponDef, slot: PrimarySlot, st: Dictionary) -> Node2D:
	var n: Variant = st.get("overlay")
	if n != null and is_instance_valid(n):
		return n
	var node: Node2D = Node2D.new()
	node.z_index = 1
	node.draw.connect(func() -> void:
		if is_instance_valid(slot) and slot.list().has(w):
			_draw_bees(node, st))
	Combat.current.bullets.add_child(node)
	st.overlay = node
	return node


func _draw_bees(canvas: Node2D, st: Dictionary) -> void:
	var src: Variant = st.get("bee_source")
	var combat: Combat = Combat.current
	if src == null or combat == null:
		return
	var t: float = combat.t
	var b: Bullets = combat.bullets
	for i: int in b._pos.size():
		if b._src[i] != src:
			continue
		var p: Vector2 = b._pos[i]
		var r: float = maxf(4.0, b._radius[i])  # (drawn a touch bigger than it hits, to read)
		var dir: Vector2 = b._vel[i].normalized() if b._vel[i] != Vector2.ZERO else Vector2.RIGHT
		var side: Vector2 = dir.orthogonal()
		var flap: float = 0.5 + 0.5 * sin(t * 70.0 + i)
		canvas.draw_circle(p + side * r * 0.9 - dir * r * 0.2, r * (0.6 + 0.4 * flap), WING)
		canvas.draw_circle(p - side * r * 0.9 - dir * r * 0.2, r * (0.6 + 0.4 * flap), WING)
		canvas.draw_circle(p, r, b._color[i])
		canvas.draw_line(p - side * r * 0.9, p + side * r * 0.9, BEE_STRIPE, maxf(1.0, r * 0.45))
		canvas.draw_circle(p + dir * r * 0.8, r * 0.4, BEE_STRIPE)  # the head
