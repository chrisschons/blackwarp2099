class_name Heart
extends Enemy
## A dungeon's heart: the engine at the end of a dungeon, and the fight round it. Its shields are up until you
## break them, each heart its own way (its HeartBrain); then the casing opens and the heart itself can be hurt, for
## a while or until a share of its health is gone. Then it closes again, with one layer of casing fewer, and
## the next way in is harder. It never moves: its HeartArea's gravity does.

signal shields_up
signal shields_down

enum Phase { ARRIVE, SHIELD, BREAK, OPEN, CLOSE, DYING }

const ARRIVE_TIME: float = 1.4
const BREAK_TIME: float = 1.2
const CLOSE_TIME: float = 1.4
const DYING_TIME: float = 2.8
const SHIELD_COLOR: Color = FoeKit.SHIELD

var phase: Phase = Phase.ARRIVE
## Seconds left of the phase (the shields last till they're broken).
var left: float = ARRIVE_TIME
var age: float = 0.0  ## seconds into the phase
## Which layer of casing it's down to: 0, 1, 2.
var round_: int = 0
## 0 shut, 1 open.
var open_k: float = 0.0
## The shield's size, 0 (down) to 1.
var bubble: float = 0.0
var flare: float = 0.0
## The way in: how many of how many are done.
var done: int = 0
var need: int = 1
## Its pieces that can be hit (hearts put theirs here: they go when the shields do).
var pieces: Array[EnemyPart] = []
var waves: Array[Dictionary] = []  ## shock rings on their way out: { r, gap, wide, speed, hit }
var area: HeartArea
var junk: HeartJunk
var hb: HeartBrain

var _gate_hit: bool = false
var _shell: float = 0.0
var _body: CircleShape2D
var _over: bool = false


## A heart from its def, for this area.
static func make(d: EnemyDef, in_area: HeartArea, loose: HeartJunk) -> Heart:
	var h: Heart = Heart.new()
	h.def = d.duplicate()
	h.area = in_area
	h.junk = loose
	h.hb = d.brain
	h.respawns = false
	h.drops = false
	h.position = in_area.heart_at
	return h


func _ready() -> void:
	super._ready()
	_shell = hb.shell_at(0)
	def.radius = _shell
	var body: StaticBody2D = StaticBody2D.new()  # (only the loose pieces bump into it)
	body.collision_layer = HeartChunk.HEART_LAYER
	body.collision_mask = 0
	var c: CollisionShape2D = CollisionShape2D.new()
	_body = CircleShape2D.new()
	_body.radius = _shell
	c.shape = _body
	body.add_child(c)
	add_child(body)
	hb.start(self)


func _exit_tree() -> void:
	super._exit_tree()
	clear_pieces()


## It can't be frozen, or turned on others: the way in would stop.
func add_status(id: StringName) -> void:
	var s: StatusDef = StatusDef.find(id)
	if s != null and not s.freezes and not s.confuses:
		super.add_status(id)


func shows_boss_bar(_player_pos: Vector2) -> bool:
	return phase != Phase.DYING


func boss_notches() -> PackedFloat32Array:
	var out: PackedFloat32Array = []
	for i: int in range(1, hb.rounds):
		out.append(float(i) / hb.rounds)
	return out


## The health it stops at this round.
func gate() -> float:
	return max_hp * maxf(0.0, 1.0 - float(round_ + 1) / hb.rounds)


## What a hit on it does.
func take(dmg: float, n: Vector2) -> float:
	if phase != Phase.OPEN:
		if phase != Phase.DYING:
			flare = 1.0
			FoeKit.bounce_off(self, n)
		return 0.0
	if _gate_hit:
		return 0.0
	var room: float = hp - gate()
	if round_ < hb.rounds - 1 and dmg * damage_taken() >= room:
		_gate_hit = true
		return maxf(0.0, room / damage_taken())
	return dmg


# ---------------- its phases ----------------

func step(combat: Combat, delta: float) -> void:
	age += delta
	left -= delta
	flare = maxf(0.0, flare - delta * 5.0)
	open_k = move_toward(open_k, 1.0 if phase in [Phase.OPEN, Phase.DYING] or (phase == Phase.BREAK and left < 0.7) else 0.0, delta * 1.8)
	bubble = move_toward(bubble, 1.0 if phase == Phase.SHIELD else 0.0, delta * (1.6 if phase == Phase.SHIELD else 6.0))
	_shell = lerpf(_shell, hb.shell_at(round_), 1.0 - exp(-4.0 * delta))
	def.radius = lerpf(_shell * (1.0 + 0.1 * bubble), hb.core_radius, smoothstep(0.0, 1.0, open_k))
	if absf(_body.radius - def.radius) > 3.0:
		_body.radius = def.radius
	_keep_clear(combat, delta)
	_step_waves(combat, delta)
	match phase:
		Phase.ARRIVE, Phase.CLOSE:
			if left <= 0.0:
				_raise(combat)
		Phase.SHIELD:
			hb.shield(self, combat, delta)
			hb.step_attack(self, combat, delta, hb.shield_attacks, hb.shield_every)
			if done >= need and phase == Phase.SHIELD:
				crack()
		Phase.BREAK:
			combat.add_shake(delta * 60.0)
			if left <= 0.0:
				_go(Phase.OPEN, hb.open_time)
		Phase.OPEN:
			hb.open(self, combat, delta)
			hb.step_attack(self, combat, delta, hb.open_attacks, hb.open_every)
			if left <= 0.0 or _gate_hit:
				_close(combat)
		Phase.DYING:
			combat.add_shake(delta * 50.0)
			if randf() < delta * 9.0:
				var at: Vector2 = position + Vector2.from_angle(randf() * TAU) * randf() * hb.core_radius
				combat.fx.ring(at, randf_range(40.0, 130.0), def.color)
				combat.fx.sparks(at, Color.WHITE, 8, 1.4)
			if left <= 0.0:
				_end(combat)


func _go(p: Phase, seconds: float) -> void:
	phase = p
	left = seconds
	age = 0.0


func _raise(combat: Combat) -> void:
	_go(Phase.SHIELD, 0.0)
	round_ = clampi(floori((1.0 - hp / max_hp) * hb.rounds + 0.02), 0, hb.rounds - 1)
	_gate_hit = false
	done = 0
	need = 1
	hb.quiet(self)
	area.view = hb.view_out
	Sfx.play(&"block", position, 0.6)
	combat.fx.ring(position, hb.shell_at(round_) * 1.3, SHIELD_COLOR)
	hb.raise(self, combat)
	shields_up.emit()


## One more of the way in is done. `at`: where.
func bump(at: Vector2, color: Color = SHIELD_COLOR) -> void:
	done += 1
	var combat: Combat = Combat.current
	combat.fx.ring(at, 110.0, color)
	combat.fx.sparks(at, color, 18, 1.8)
	combat.add_shake(5.0)
	flare = 1.0
	Sfx.play(&"mw_tap", at, 1.0 + 0.12 * done, 4.0)


## The shields go down: the outer layer of the casing blows off and it opens.
func crack() -> void:
	if phase != Phase.SHIELD:
		return
	var combat: Combat = Combat.current
	hb.lower(self, combat)
	hb.quiet(self)
	clear_pieces()
	combat.bullets.cut_enemy_shots(func(_p: Vector2, _r: float) -> bool: return true, SHIELD_COLOR)
	_go(Phase.BREAK, BREAK_TIME)
	area.view = hb.view_in
	hb.gravity_open(self)
	combat.fx.ring(position, _shell * 1.7, SHIELD_COLOR)
	combat.fx.ring(position, _shell * 1.2, Color.WHITE)
	combat.fx.sparks(position, SHIELD_COLOR, 40, 3.0)
	combat.add_shake(14.0)
	Sfx.play(&"ice_shatter", position, 0.7, 4.0)
	Sfx.play(&"beast_shockwave", position)
	junk.burst(position, _shell + 40.0, 12, 620.0)
	shields_down.emit()


func _close(combat: Combat) -> void:
	hb.quiet(self)
	_go(Phase.CLOSE, CLOSE_TIME)
	combat.fx.ring(position, _shell * 1.4, def.color)
	combat.add_shake(8.0)
	Sfx.play(&"enrage", position, 0.85)
	if _gate_hit:  # hurt enough: a layer of its casing is gone for good
		round_ = mini(round_ + 1, hb.rounds - 1)
		junk.burst(position, _shell + 20.0, 8, 480.0)


## Out of health: not at once. Everything falls in, then it goes.
func die() -> void:
	if phase == Phase.DYING:
		return
	var combat: Combat = Combat.current
	hb.lower(self, combat)
	hb.quiet(self)
	clear_pieces()
	statuses.clear()
	_go(Phase.DYING, DYING_TIME)
	area.view = hb.view_out
	area.shift(Vector2.ZERO, 2.3, 0.7)
	combat.bullets.cut_enemy_shots(func(_p: Vector2, _r: float) -> bool: return true, def.color)
	Sfx.play(&"enrage", position, 0.6)


func _end(combat: Combat) -> void:
	if _over:
		return
	_over = true
	area.shift(Vector2(0, 0.35), -1.6)
	for i: int in 4:
		combat.fx.ring(position, 160.0 + 190.0 * i, def.color if i % 2 == 0 else Color.WHITE)
	combat.fx.ink(position, Vector2.UP, def.color, 60, 3.0)
	combat.fx.sparks(position, Color.WHITE, 50, 3.5)
	combat.add_shake(20.0)
	Sfx.play(&"kill_elite", position, 0.7, 4.0)
	junk.burst(position, 60.0, 16, 900.0)
	super.die()


## You can't be inside it as it shuts: it shoves you out.
func _keep_clear(combat: Combat, delta: float) -> void:
	var p: Player = combat.player
	var to: Vector2 = p.position - position
	if p.fixed or p.dead or to.length() > def.radius - 4.0:
		return
	p.move_and_collide((to.normalized() if to.length() > 1.0 else Vector2.UP) * 1100.0 * delta)


# ---------------- its pieces ----------------

func piece(at: Vector2, radius: float, health_: float, hit: Callable = Callable(), broken: Callable = Callable()) -> EnemyPart:
	var p: EnemyPart = EnemyPart.make(self, radius, health_, hit, broken)
	p.position = at
	pieces.append(p)
	return p


func clear_pieces() -> void:
	for p: Variant in pieces:
		if is_instance_valid(p):
			(p as EnemyPart).queue_free()
	pieces.clear()


## Is this one still there?
static func whole(p: Variant) -> bool:
	return is_instance_valid(p) and not (p as Node).is_queued_for_deletion() and (p as EnemyPart).dead <= 0.0


## A place this far out from it, in the open.
func around(angle: float, far: float, r: float = 60.0) -> Vector2:
	return BossBrain.open_point(self, position + Vector2.from_angle(angle) * far, r)


## The wall that way.
func wall(angle: float) -> Vector2:
	var d: Vector2 = Vector2.from_angle(angle)
	return position + d * FoeKit.beam_length(area.solids, position, d, 3000.0)


# ---------------- shock rings ----------------

func wave(speed: float, gaps: int, wide: float) -> void:
	waves.append({ "r": def.radius, "gap": randf() * TAU, "gaps": gaps, "wide": wide, "speed": speed, "hit": false })


## Is a wave open at this angle?
static func in_gap(w: Dictionary, angle: float) -> bool:
	for i: int in int(w.gaps):
		if absf(angle_difference(angle, float(w.gap) + TAU * i / int(w.gaps))) < float(w.wide) * 0.5:
			return true
	return false


func _step_waves(combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - position
	for w: Dictionary in waves:
		w.r += w.speed * delta
		if not w.hit and absf(to.length() - w.r) < 16.0 + combat.player.radius():
			if not in_gap(w, to.angle()):
				w.hit = true
				combat.hurt_player(to.normalized(), 1.0)
	waves = waves.filter(func(w: Dictionary) -> bool: return w.r < 1900.0)
