class_name Combat
extends Node
## Damage and the feedback that makes it feel good: hit flash, knockback, ink, shake, hitstop
## (port of theblackwarp game/combat.js). One per room; reach it with Combat.current.
## Keep it above the player, enemies and bullets in the tree so it ticks first.

static var current: Combat

@export var player: Player
@export var bullets: Bullets
@export var fx: Fx
## Ink and scrap drops. Made at start if not set.
@export var pickups: Pickups

## Screen shake in world units. Decays 40 per second. Add to it with add_shake (capped).
var shake: float = 0.0
## Hitstop seconds left. While > 0, the player, enemies and bullets hold; effects keep going.
var stop: float = 0.0
## Seconds since the room started (for wobble and wing flaps).
var t: float = 0.0
var enemies: Array[Enemy] = []


func _enter_tree() -> void:
	current = self


func _ready() -> void:
	if pickups == null:
		pickups = Pickups.new()
		pickups.name = "Pickups"
		get_parent().add_child.call_deferred(pickups)
	Progress.leveled.connect(_on_leveled)


## Every damage the player deals is scaled by this: the tune multiplier and the level's.
static func damage_scale() -> float:
	return Tune.damage * Progress.damage_for(Progress.level)


func _on_leveled(_level: int) -> void:
	add_shake(4.0)


## Add screen shake (× Tune.shake), never past Tune.shake_max, so shakes don't pile up.
func add_shake(amount: float) -> void:
	shake = minf(Tune.shake_max, shake + amount * Tune.shake)


func _exit_tree() -> void:
	if current == self:
		current = null


func _physics_process(delta: float) -> void:
	t += delta
	shake = maxf(0.0, shake - delta * 40.0)
	stop = maxf(0.0, stop - delta)


## True while hitstop holds everything.
static func frozen() -> bool:
	return current != null and current.stop > 0.0


## Hurt an enemy. n: hit direction (unit). quiet: no ink burst.
## Every hit goes through here: damage → knockback, flash, ink, shake, hitstop → Events.hit →
## kill check → Events.kill.
func damage_enemy(e: Enemy, dmg: float, n: Vector2, knock: float, hit_shake: float = 0.0,
		hitstop: float = 0.0, quiet: bool = false, source: HitSource = null) -> void:
	if not e.alive():
		return
	e.hp -= dmg
	e.flash = 0.07
	if knock > 0.0:
		if e.def.mass > 0.0:
			e.vel += n * knock / e.def.mass
		else:
			e.wobble = minf(8.0, e.wobble + knock / 40.0)
	if not quiet:
		fx.ink(e.position - n * e.def.radius * 0.5, n, e.def.color, 3 + roundi(dmg))
	add_shake(hit_shake)
	if hitstop > 0.0:
		stop = maxf(stop, hitstop * Tune.hitstop)
	Events.hit.emit(source, e, { "damage": dmg, "dir": n, "status": false })
	if e.hp <= 0.0:
		_kill(e, n, source)


func _kill(e: Enemy, n: Vector2, source: HitSource) -> void:
	e.die()
	if pickups != null:
		pickups.drop(e.position, e.def.ink, e.def.scrap)
	Events.kill.emit(source, e)
	fx.ink(e.position, n, e.def.color, 16, 1.6)
	fx.ink(e.position, n, Fx.INK, 10, 1.3)
	add_shake(5.0)


## Blast at p: damage falls off to half at the edge, knock 300 at the centre. Big blasts shake more.
func explode(p: Vector2, radius: float, dmg: float, color: Color, source: HitSource = null) -> void:
	for e: Enemy in enemies:
		if not e.alive():
			continue
		var to: Vector2 = e.position - p
		var reach: float = radius + e.def.radius
		var d: float = to.length()
		if d > reach:
			continue
		var k: float = 1.0 - d / reach * 0.5
		damage_enemy(e, dmg * k, to / d if d > 0.0 else Vector2.ZERO, 300.0 * k, 0.0, 0.0, true, source)
	fx.ring(p, radius, color)
	fx.ink(p, Vector2.UP, color, roundi(radius / 8.0), radius / 70.0)
	add_shake(radius / 16.0)


## The player gets hit: loses `damage` health, knocked back, a second of blinking invulnerability.
## (Port of combat.js hurtPlayer.)
func hurt_player(n: Vector2, damage: float = 1.0) -> void:
	if player.hurt > 0.0 or player.dead:
		return
	player.hurt = 1.0
	player.position += n * 26.0
	add_shake(9.0)
	fx.ink(player.position, n, Color("#35e0c0"), 10, 1.2)
	player.take_damage(maxi(1, roundi(damage)))


func nearest_enemy(p: Vector2, max_d: float = INF) -> Enemy:
	var best: Enemy = null
	for e: Enemy in enemies:
		if not e.alive():
			continue
		var d: float = p.distance_to(e.position) - e.def.radius
		if d < max_d:
			max_d = d
			best = e
	return best
