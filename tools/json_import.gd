class_name JsonImport
extends RefCounted
## Reads theblackwarp's JSON content and writes matching .tres files into res://content/.
## Run it from the editor with tools/import_json.gd (File → Run in the script editor).

const SRC: String = "../theblackwarp/game/src/content"
## Where the JS repo sits now (renamed on disk); read from here when SRC isn't there.
const SRC_RENAMED: String = "../zzztheblackwarp/game/src/content"
const WEAPONS: Array[String] = ["crystals", "bomb", "spread", "helix", "shotgun", "gatling",
	"boomerang", "blades", "chainsaw", "shards", "missiles", "gjallarhorn", "drillspears", "quake",
	"tentacles"]
## Specials whose JSON is mapped by hand (their launches, perOrb sizes and crawl runs).
const SPECIALS: Array[String] = ["shards", "missiles", "gjallarhorn", "drillspears", "quake", "tentacles"]
const ENEMIES: Array[String] = ["dummy", "drifter", "swarmer", "turret", "chaser", "bigdummy", "darter", "orbiter",
	"hopper", "crawler", "midboss"]
const BEASTS: Array[String] = ["punch", "swipe", "longswipe", "ram", "uppercut", "slam"]
## All 10 bomb types, each a special: the Bomb with its own blow (decision: all come across).
const RELICS: Array[String] = ["tentacle", "zap", "ricochet", "orbit", "burst", "mines", "bees", "seekerdrills",
	"inkspit", "teeth", "howl", "poison", "burning", "iced", "weaken", "inked", "confuse", "mug", "plating", "gauge",
	"capacitor", "dice"]
const STATUSES: Array[String] = ["bleed", "burn", "confuse", "ice", "ink", "poison", "shock", "weak"]
const BOMB_TYPES: Array[String] = ["mine", "hole", "cluster", "ink", "chain", "flak", "missiles", "laser",
	"quake", "flare"]
## Not in bomb.json: the JS build's tune default (`bombBounce`), used for bombs and bomblets.
const BOMB_BOUNCES: int = 2


static func run() -> void:
	import_weapons(WEAPONS)
	import_enemies(ENEMIES)
	import_beasts()
	import_bomb_types(BOMB_TYPES)
	import_statuses()
	import_relics()
	print("JsonImport: done")


## All 22 relics, content/relics/<id>.tres (their projectiles: content/projectiles/relic_<id>.tres).
static func import_relics() -> void:
	for id: String in RELICS:
		var j: Dictionary = _read("relics/%s.json" % id)
		var r: RelicDef = RelicDef.new()
		r.name = j.get("name", id)
		r.caption = j.get("desc", "")
		r.color = Color(j.get("color", "#ffffff"))
		var when: Dictionary = j.get("when", {})
		var stack: Dictionary = j.get("stack", {})
		r.stack_chance = stack.get("chance", 0.0)
		r.stack_count = int(stack.get("count", 0))
		r.stack_damage = stack.get("damage", 0.0)
		if stack.get("mode") == "diminishing":
			r.stack_mode = RelicDef.StackMode.DIMINISHING
		r.chance = when.get("chance", 0.0)
		r.cooldown = when.get("cooldown", 0.0)
		r.retry = when.get("retry", 0.0)
		if when.has("every"):
			r.trigger = RelicDef.Trigger.TIMER
			r.every = when.every
			r.first = when.get("first", 0.0)
			r.needs_within = when.get("needs", {}).get("enemyWithin", 0.0)
		else:
			r.trigger = {"hit": RelicDef.Trigger.ON_HIT, "kill": RelicDef.Trigger.ON_KILL,
				"shoot": RelicDef.Trigger.ON_SHOOT, "ready": RelicDef.Trigger.READY,
				"enemyNear": RelicDef.Trigger.ENEMY_NEAR, "always": RelicDef.Trigger.ALWAYS,
				"fullCharge": RelicDef.Trigger.ON_FULL_CHARGE, "boost": RelicDef.Trigger.ON_BOOST,
				"heavy": RelicDef.Trigger.ON_BEAST, "surge": RelicDef.Trigger.ON_SURGE}.get(when.get("on"), RelicDef.Trigger.NONE)
		r.within = when.get("within", 0.0)
		var stat: Dictionary = j.get("stat", {})
		r.fire_rate = stat.get("fireRate", 0.0)
		r.damage = stat.get("damage", 0.0)
		r.bullet_speed = stat.get("bulletSpeed", 0.0)
		r.charge_speed = stat.get("chargeSpeed", 0.0)
		r.move_speed = stat.get("moveSpeed", 0.0)
		var what: Array = j.get("what", [])
		var a: Dictionary = what[0] if not what.is_empty() else {}
		match a.get("do", ""):
			"status":
				r.action = RelicDef.Action.STATUS
				r.status = StringName(a.id)
				r.ink_splat = what.any(func(x: Dictionary) -> bool: return x.get("do") == "inkSplat")
			"chain":
				r.action = RelicDef.Action.CHAIN
				r.chain_reach = a.reach
				r.chain_hops = int(a.hops)
				r.chain_damage = a.damage
			"wave":
				r.action = RelicDef.Action.WAVE
				r.wave_reach = a.reach
				r.wave_time = a.time
				r.wave_linger = a.linger
				r.wave_damage = a.damage
				r.wave_knock = a.knock
				r.wave_wipes_shots = a.get("wipesShots", false)
				for x: Dictionary in what:
					if x.get("do") == "shake":
						r.wave_shake = x.amount
			"zone":
				var z: Dictionary = a.zone
				if z.type == "mine":
					r.action = RelicDef.Action.MINE
					r.mine_at = _vec(z.at)
					r.mine_arm = z.arm
					r.mine_reach = z.reach
					r.mine_blast = z.blast
					r.mine_damage = z.damage
					r.mine_life = z.life
					r.mine_most = int(z.most)
				elif z.type == "orbit":
					r.action = RelicDef.Action.ORBIT
					r.trigger = RelicDef.Trigger.ALWAYS
					r.orbit_count = int(z.count)
					r.orbit_reach = z.reach
					r.orbit_spin = z.spin
					r.orbit_damage = z.damage
			"modifyShot":
				r.action = RelicDef.Action.RICOCHET
				r.ricochet = int(a.ricochet)
			"launch":
				r.action = RelicDef.Action.SHOOT
				_relic_shot(id, r, a)
		if j.get("behaviour") == "tentacle":
			var p: Dictionary = j.params
			var lash: TentaclesBehaviour = TentaclesBehaviour.new()
			lash.reach = p.reach
			lash.width = p.width
			lash.time = p.time
			lash.damage = p.damage
			lash.knock = p.knock
			lash.color = r.color
			r.action = RelicDef.Action.TENTACLE
			r.lash = lash
			r.lash_every = p.every
		_save(r, "res://content/relics/%s.tres" % id)


## A relic's `launch`: its pattern on the relic, its projectile as a ProjectileDef.
static func _relic_shot(id: String, r: RelicDef, a: Dictionary) -> void:
	var pat: Dictionary = a.pattern
	var pr: Dictionary = a.projectile
	r.shot_count = int(a.get("count", 1))
	r.shot_speed = pat.get("speed", 0.0)
	r.shot_jitter = pat.get("jitter", 0.0)
	r.shot_from = _vec(pat.get("from", [0, 0]))
	match pat.type:
		"ring":
			r.shot_pattern = RelicDef.Pattern.RING_AT_TARGET if pat.get("radius") == "target" else RelicDef.Pattern.RING
		"forward":
			if pat.has("fan"):
				r.shot_pattern = RelicDef.Pattern.FORWARD_FAN
				r.fan_y = pat.fan.y
				r.fan_vy = pat.fan.vy
			else:
				r.shot_pattern = RelicDef.Pattern.FORWARD_AT_TARGET
				r.shot_rise = pat.get("rise", 0.0)
		"lobAt":
			r.shot_pattern = RelicDef.Pattern.LOB_AT_TARGET
			r.shot_min_time = pat.get("minTime", 0.0)
	var p: ProjectileDef = ProjectileDef.new()
	p.color = Color(pr.get("color", r.color.to_html()))
	p.radius = pr.get("r", 3.0)
	p.life = pr.get("life", 0.0)
	p.damage = pr.get("damage", 0.0)
	p.knock = pr.get("knock", 30.0)
	p.pierce = int(pr.get("pierce", 0))
	match pr.get("look", ""):
		"shard", "drill":
			p.look = _shard(p.radius)
	for m: Dictionary in pr.get("motion", []):
		match m.type:
			"gravity":
				p.gravity = m.g
			"home":
				p.home_rate = m.rate
				p.home_after = m.get("after", 0.0)
			"bounce":
				p.bounces = 99
	for h: Dictionary in pr.get("onHit", []):
		match h.get("do"):
			"damage":
				p.damage = h.amount
				p.knock = h.get("knock", p.knock)
				p.shake = h.get("shake", 0.0)
			"hop":
				p.hop = -h.vy
			"status":
				p.inflicts.append(StringName(h.id))
			"stick":
				p.stick_time = h.time
				p.stick_grind = h.grind
				p.blast_radius = h.get("blast", 40.0)
				p.blast_damage = h.pop
			"zone":
				var b: OnBlowDef = OnBlowDef.new()
				b.kind = OnBlowDef.Kind.INK
				b.reach = h.zone.reach
				b.life = h.zone.life
				b.dps = h.zone.dps
				p.on_blow = b
	r.shot = _save(p, "res://content/projectiles/relic_%s.tres" % id)


## All 8 statuses, content/statuses/<id>.tres.
static func import_statuses() -> void:
	for id: String in STATUSES:
		var j: Dictionary = _read("statuses/%s.json" % id)
		var s: StatusDef = StatusDef.new()
		s.name = j.get("name", id)
		s.color = Color(j.get("color", "#ffffff"))
		s.time = j.get("time", 3.0)
		var st: Dictionary = j.get("stacking", {})
		s.max_stacks = int(st.get("max", 1)) if st.get("mode") == "stack" else 1
		var tick: Dictionary = j.get("tick", {})
		s.dps = tick.get("dps", 0.0)
		s.moving_multiplier = tick.get("moving", 1.0)
		s.moving_above = tick.get("above", 40.0)
		s.spread_within = j.get("spread", {}).get("within", 0.0)
		if j.has("freeze"):
			s.freezes = true
			s.freeze_guard = j.freeze.get("guard", 0.0)
		s.takes = j.get("takes", 1.0)
		s.slow = j.get("slow", 1.0)
		s.leaves_reach = j.get("leaves", {}).get("reach", 0.0)
		s.leaves_life = j.get("leaves", {}).get("life", 0.0)
		var arcs: Dictionary = j.get("arcs", {})
		s.arc_reach = arcs.get("reach", 0.0)
		s.arc_share = arcs.get("share", 0.0)
		s.arc_cooldown = arcs.get("cooldown", 0.25)
		s.confuses = j.get("confuses", false)
		s.tint = j.get("overlay", {}).get("amount", 0.0)
		_save(s, "res://content/statuses/%s.tres" % id)


## Each bomb type as a special, `content/weapons/bomb_<type>.tres`: the Bomb's throw, charge,
## bounces and fuse, in the type's colour, with its blow.
static func import_bomb_types(types: Array[String]) -> void:
	var bomb_json: Dictionary = _read("weapons/bomb.json")
	for t: String in types:
		var j: Dictionary = _read("bomb-types/%s.json" % t)
		var id: String = "bombtype_" + t  # (its projectile files; "bomb_cluster" is the Bomb's own bomblet)
		var w: WeaponDef = _weapon(id, bomb_json)
		w.name = "%s bomb" % j.get("name", t)
		var p: ProjectileDef = w.on_fire[0]
		p.color = Color(j.get("color", "#ffd447"))
		if j.get("contactFuse", false):
			p.bounces = 0
		if j.get("chargeRuns", false):
			w.charges_as = WeaponDef.ChargesAs.ONE_SHOT
		var blow: Array = j.get("onBlow", [])
		match t:
			"mine":
				var g: Dictionary = j.trigger
				var b: OnBlowDef = OnBlowDef.new()
				b.kind = OnBlowDef.Kind.MINE
				b.arm = g.arm
				b.reach = g.reach + g.pad
				b.life = g.life
				p.life = g.settle
				p.on_blow = b
			"hole":
				var z: Dictionary = blow[0].zone
				var b: OnBlowDef = OnBlowDef.new()
				b.kind = OnBlowDef.Kind.HOLE
				b.reach = z.reach.base
				b.life = z.life
				b.dps = z.dps.base
				b.pop_radius = z.pop.radius.base
				b.pop_damage = z.pop.damage.base
				p.on_blow = b
			"ink":
				var b: OnBlowDef = OnBlowDef.new()
				b.kind = OnBlowDef.Kind.INK
				b.reach = blow[0].zone.reach.base
				b.life = blow[0].zone.life
				p.on_blow = b
			"chain":
				var b: OnBlowDef = OnBlowDef.new()
				b.kind = OnBlowDef.Kind.CHAIN
				b.chain_reach = blow[0].reach
				b.chain_hops = int(blow[0].hops)
				b.chain_damage = blow[0].damage.base
				p.on_blow = b
			"laser":
				var b: OnBlowDef = OnBlowDef.new()
				b.kind = OnBlowDef.Kind.BEAMS
				b.beam_count = int(blow[0].count.base)
				b.beam_within = blow[0].within
				b.beam_reach = blow[0].reach
				b.beam_damage = blow[0].damage.base
				p.on_blow = b
			"cluster":
				var s: Dictionary = j.split
				var piece: ProjectileDef = ProjectileDef.new()
				piece.color = p.color
				piece.radius = s.r
				piece.life = s.life.base
				piece.life_random = s.life.random
				piece.gravity = p.gravity
				piece.bounces = BOMB_BOUNCES
				piece.blast_radius = p.blast_radius * s.size
				piece.blast_damage = p.blast_damage * s.size
				p.split_into = _save(piece, "res://content/projectiles/%s_piece.tres" % id)
				p.split_count = int(s.count)
				p.split_speed = s.speed
				p.split_arc = s.arc
			"flak":
				var pr: Dictionary = blow[0].projectile
				var piece: ProjectileDef = ProjectileDef.new()
				piece.color = p.color
				piece.radius = pr.r
				piece.life = pr.life
				piece.damage = pr.damage
				piece.knock = pr.knock
				p.split_into = _save(piece, "res://content/projectiles/%s_piece.tres" % id)
				p.split_count = int(blow[0].count.base)
				p.split_speed = blow[0].pattern.speed
				p.split_arc = TAU
			"missiles":  # (all at once, fanned up; the JS sent them out as a zig-zag volley)
				var each: Dictionary = blow[0].each[0]
				var pr: Dictionary = each.projectile
				var piece: ProjectileDef = ProjectileDef.new()
				piece.color = p.color
				piece.radius = pr.r
				piece.life = pr.life
				piece.damage = pr.damage
				piece.knock = pr.knock
				piece.home_rate = pr.motion[0].rate
				piece.look = _shard(piece.radius)
				p.split_into = _save(piece, "res://content/projectiles/%s_piece.tres" % id)
				p.split_count = int(blow[0].count.base)
				p.split_speed = each.pattern.speed
				p.split_arc = 2.4
			"quake", "flare":
				var cr: Dictionary = blow[0]
				var g: GroundRunDef = GroundRunDef.new()
				g.search = cr.search
				g.steps = int(cr.steps)
				g.steps_min = int(cr.least)
				g.gap = cr.gap
				g.every = cr.every
				var e0: Dictionary = cr.each[0]
				if t == "quake":
					g.radius_min = e0.radius.from
					g.radius_max = e0.radius.to
					g.damage = e0.damage.base
				else:
					var z: Dictionary = e0.zone
					g.column_height = z.height.base
					g.column_width = z.width.base
					g.column_life = z.life
					g.damage = z.damage.base
				p.ground_run = g
		_save(p, p.resource_path)
		_save(w, "res://content/weapons/bomb_%s.tres" % t)


static func import_weapons(ids: Array[String]) -> void:
	for id: String in ids:
		var j: Dictionary = _read("weapons/%s.json" % id)
		var w: WeaponDef = _special(id, j) if id in SPECIALS else _weapon(id, j)
		_save(w, "res://content/weapons/%s.tres" % id)


static func import_enemies(ids: Array[String]) -> void:
	for id: String in ids:
		_save(_enemy(_read("entities/%s.json" % id)), "res://content/enemies/%s.tres" % id)


static func import_beasts() -> void:
	for id: String in BEASTS:
		_save(_beast(id, _read("weapons/%s.json" % id)), "res://content/beasts/%s.tres" % id)


## A Beast attack's strike numbers are under "params", its block under "hold.block". What every Beast attack
## shares goes on the BeastDef; the strike's shape numbers go on its behaviour.
static func _beast(id: String, j: Dictionary) -> BeastDef:
	var h: BeastDef = BeastDef.new()
	var p: Dictionary = j.get("params", {})
	var b: Dictionary = j.get("hold", {}).get("block", {})
	h.name = j.get("name", id)
	h.color = Color(j.get("color", "#ece4d0"))
	h.cooldown = p.get("cool", 0.0)
	h.damage = p.get("damage", 0.0)
	h.knock = p.get("knock", 0.0)
	h.shake = p.get("shake", 0.0)
	h.hitstop = p.get("stop", 0.0)
	h.block_after = b.get("after", 0.0)
	h.block_slow = b.get("slow", 1.0)
	h.block_reach = b.get("reach", 0.0)
	h.block_damage = b.get("damage", 0.0)
	h.proc = 1.5  # Beast attacks are close and personal (the design doc gives the Chainsaw 1.5)
	match id:
		"punch":
			var punch: PunchBehaviour = PunchBehaviour.new()
			punch.anim = p.get("anim", 0.0)
			punch.lunge = p.get("lunge", 0.0)
			punch.reach = p.get("reach", 0.0)
			punch.half_height = p.get("half", 0.0)
			punch.reflect_reach = p.get("reflectReach", 0.0)
			punch.reflect_damage = p.get("reflectDamage", 0.0)
			h.behaviour = punch
		"swipe":
			var swipe: SwipeBehaviour = SwipeBehaviour.new()
			swipe.anim = p.get("anim", 0.0)
			swipe.reach = p.get("reach", 0.0)
			swipe.half_height = p.get("half", 0.0)
			h.behaviour = swipe
		"longswipe":
			var long: LongSwipeBehaviour = LongSwipeBehaviour.new()
			long.anim = p.get("anim", 0.0)
			long.reach = p.get("reach", 0.0)
			long.half_height = p.get("half", 0.0)
			h.behaviour = long
		"ram":
			var ram: RamBehaviour = RamBehaviour.new()
			ram.speed = p.get("speed", 0.0)
			ram.time = p.get("time", 0.0)
			ram.radius = p.get("r", 0.0)
			ram.reflect_reach = p.get("reflectReach", 0.0)
			ram.reflect_damage = p.get("reflectDamage", 0.0)
			h.behaviour = ram
		"uppercut":
			var cut: UppercutBehaviour = UppercutBehaviour.new()
			cut.anim = p.get("anim", 0.0)
			cut.hop = p.get("hop", 0.0)
			cut.hop_forward = p.get("hopForward", 0.0)
			cut.hop_up = p.get("hopUp", 0.0)
			cut.reach = p.get("reach", 0.0)
			cut.up = p.get("up", 0.0)
			cut.down = p.get("down", 0.0)
			h.behaviour = cut
		"slam":
			var slam: SlamBehaviour = SlamBehaviour.new()
			slam.reach = p.get("reach", 0.0)
			slam.time = p.get("time", 0.0)
			slam.thump = p.get("thump", 0.0)
			h.behaviour = slam
		_:
			push_warning("JsonImport: %s: no Godot behaviour for this beast" % id)
	return h


static func _weapon(id: String, j: Dictionary) -> WeaponDef:
	var w: WeaponDef = WeaponDef.new()
	w.name = j.get("name", id)
	var color: Color = Color(j.get("color", "#ece4d0"))  # goes on its projectiles (section 4)
	w.slot = WeaponDef.Slot.SPECIAL if j.get("slot") == "special" else WeaponDef.Slot.PRIMARY
	w.proc = j.get("proc", 1.0)
	var fire: Dictionary = j.get("fire", {})
	if w.slot == WeaponDef.Slot.PRIMARY:
		w.cooldown = fire.get("every", 0.0)
	else:
		# (fire.tap, per and rate don't count: the slot owns the charge. See bomb.json's note.)
		w.cooldown = fire.get("cooldown", 0.0)

	var i: int = 0
	for a: Dictionary in j.get("onFire", []):
		match a.get("do"):
			"shoot":  # the JS gun(): from 14 ahead, keeps 0.3 of the player's velocity, a fan
				var p: ProjectileDef = ProjectileDef.new()
				p.color = color
				p.speed = a.get("speed", 0.0)
				p.damage = a.get("damage", 0.0)
				p.radius = a.get("r", 3.0)
				p.jitter = a.get("jitter", 0.0)
				p.knock = a.get("knock", 30.0)
				p.pierce = int(a.get("pierce", 0))
				w.on_fire.append(_save(p, _projectile_path(id, i)))
				w.from = Vector2(14, 0)
				w.inherit = Vector2(0.3, 0.3)
				w.count = int(a.get("count", 1))
				w.arc = a.get("arc", 0.0)
				i += 1
			"launch":
				w.on_fire.append(_save(_launched(a, color, w), _projectile_path(id, i)))
				i += 1
			"kick":
				w.kick = a.get("amount", 0.0)
			"shake":
				w.fire_shake = a.get("amount", 0.0)
			"sparks":
				w.muzzle_sparks = int(a.get("count", 2))
			_:
				push_warning("JsonImport: %s: skipped on_fire action '%s'" % [id, a.get("do")])
	if j.has("behaviour") and j.get("slot") == "primary":
		_behaviour(id, j, w, color)
	if id == "spread":  # Surge (kit plan, milestone 4: the example surge block)
		w.surge_cooldown = 0.03
		w.surge_count = 11
		w.surge_arc = 1.6

	if j.has("bomb"):
		_bomb(id, j["bomb"], w, color)
	return w


## A `launch` action: its pattern goes on the weapon, its projectile becomes a ProjectileDef.
static func _launched(a: Dictionary, color: Color, w: WeaponDef) -> ProjectileDef:
	var pat: Dictionary = a.get("pattern", {})
	var pr: Dictionary = a.get("projectile", {})
	w.count = int(a.get("count", 1))
	w.limit = int(a.get("limit", 0))
	w.from = _vec(pat.get("from", [0, 0]))
	w.inherit = _vec(pat.get("inherit", [0, 0]))
	w.uses_bullet_speed = pat.get("tuned", false)
	if pat.get("type") == "scatter":
		w.pattern = WeaponDef.Pattern.SCATTER
	w.arc = pat.get("arc", 0.0)
	var p: ProjectileDef = ProjectileDef.new()
	p.color = color
	var speed: Variant = pat.get("speed", 0.0)
	p.speed = speed.get("base", 0.0) if speed is Dictionary else speed
	p.speed_random = speed.get("random", 0.0) if speed is Dictionary else 0.0
	var life: Variant = pr.get("life", 0.0)
	p.life = life.get("base", 0.0) if life is Dictionary else life
	p.life_random = life.get("random", 0.0) if life is Dictionary else 0.0
	p.radius = pr.get("r", 3.0)
	p.damage = pr.get("damage", 0.0)
	p.knock = pr.get("knock", 30.0)
	p.pierce = int(pr.get("pierce", 0))
	p.shake = pr.get("shake", 0.0)
	p.spin = pr.get("spin", 0.0)
	if pr.get("look") == "blade":
		p.look = _crescent(p.radius)
	for m: Dictionary in pr.get("motion", []):
		match m.get("type"):
			"wave":  # amp { from, to, by: side }: flips across the group
				var amp: Variant = m.get("amp", 0.0)
				p.wave = amp.get("from", 0.0) if amp is Dictionary else amp
			"boomerang":
				p.returns_after = m.get("after", 0.0)
	return p


# ---------------- the specials (each mapped by hand) ----------------

static func _special(id: String, j: Dictionary) -> WeaponDef:
	var w: WeaponDef = WeaponDef.new()
	var color: Color = Color(j.get("color", "#ece4d0"))
	var fire: Dictionary = j.get("fire", {})
	w.name = j.get("name", id)
	w.slot = WeaponDef.Slot.SPECIAL
	w.cooldown = fire.get("cooldown", 0.0)
	w.charges_max = int(fire.get("max", 7))
	w.proc = j.get("proc", 1.0)
	var acts: Array = j.get("onFire", [])
	match id:
		"shards":
			var a: Dictionary = acts[0]
			var pat: Dictionary = a.pattern
			var pr: Dictionary = a.projectile
			var p: ProjectileDef = ProjectileDef.new()
			p.color = color
			p.radius = pr.r.base
			p.damage = pr.damage.base
			p.knock = pr.knock.base
			p.life = pr.life
			p.look = _shard(p.radius)
			var dart: Dictionary = pr.motion[0]
			p.dart_after = dart.after
			p.dart_speed = dart.speed
			p.dart_drag = dart.drag
			w.on_fire.append(_save(p, _projectile_path(id, 0)))
			var b: ShardsBehaviour = ShardsBehaviour.new()
			b.radius = pat.radius
			b.out = pat.out
			b.lean = pat.lean
			b.spin = pat.spin
			b.shot_speed = pat.speed
			b.radius_per_charge = pr.r.perOrb
			b.damage_per_charge = pr.damage.perOrb
			b.knock_per_charge = pr.knock.perOrb
			b.color = color
			w.behaviour = b
		"missiles":
			var vol: Dictionary = acts[0]
			var each: Dictionary = vol.each[0]
			var pr: Dictionary = each.projectile
			var p: ProjectileDef = ProjectileDef.new()
			p.color = color
			p.radius = pr.r
			p.life = pr.life
			p.damage = pr.damage
			p.knock = pr.knock
			p.home_rate = pr.motion[0].rate
			p.look = _shard(p.radius)
			w.on_fire.append(_save(p, _projectile_path(id, 0)))
			var b: MissilesBehaviour = MissilesBehaviour.new()
			b.count = int(vol.count.base)
			b.count_per_charge = int(vol.count.perOrb)
			b.every = vol.every
			b.shot_speed = each.pattern.speed
			b.start = each.pattern.start
			b.widen = each.pattern.widen
			b.over = int(each.pattern.over)
			b.shake = acts[1].amount.base
			b.shake_per_charge = acts[1].amount.perOrb
			b.color = color
			w.behaviour = b
		"gjallarhorn":
			var a: Dictionary = acts[0]
			var pr: Dictionary = a.projectile
			var boom: Dictionary = pr.onEnd[0]
			var burst: Dictionary = pr.onEnd[1]
			var sp: Dictionary = burst.projectile
			var shard: ProjectileDef = ProjectileDef.new()
			shard.color = Color(sp.color)
			shard.radius = sp.r
			shard.life = sp.life
			shard.damage = sp.damage
			shard.knock = sp.knock
			shard.look = _shard(shard.radius)
			var home: Dictionary = sp.motion[0]
			shard.home_rate = home.rate
			shard.home_after = home.after
			shard.curl = home.curl.base
			shard.curl_random = home.curl.random
			shard.blast_radius = sp.onEnd[0].radius
			shard.blast_damage = sp.onEnd[0].damage
			shard.inflicts.assign(sp.inflicts.map(func(s: String) -> StringName: return StringName(s)))
			_trail_of(shard, sp)
			var p: ProjectileDef = ProjectileDef.new()
			p.color = color
			p.speed = a.pattern.speed
			p.radius = pr.r
			p.life = pr.life
			p.look = _rocket()
			p.blast_radius = boom.radius
			p.blast_damage = boom.damage
			p.inflicts.assign(pr.inflicts.map(func(s: String) -> StringName: return StringName(s)))
			_trail_of(p, pr)
			p.split_into = _save(shard, "res://content/projectiles/%s_shard.tres" % id)
			p.split_count = 0  # as many as the charges
			p.split_speed = burst.pattern.speed
			p.split_arc = TAU
			p.split_jitter = burst.pattern.jitter
			w.on_fire.append(_save(p, _projectile_path(id, 0)))
			w.throw = WeaponDef.Throw.FORWARD
			w.charges_as = WeaponDef.ChargesAs.ONE_SHOT
			w.from = _vec(a.pattern.from)
			w.inherit = _vec(a.pattern.inherit)
			w.uses_bullet_speed = a.pattern.get("tuned", false)
			w.kick = acts[1].amount.base
			w.kick_per_charge = acts[1].amount.perOrb
			w.fire_shake = acts[2].amount.base
			w.shake_per_charge = acts[2].amount.perOrb
			w.muzzle_sparks = int(acts[3].count)
		"drillspears":
			var vol: Dictionary = acts[0]
			var each: Dictionary = vol.each[0]
			var pat: Dictionary = each.pattern
			var pr: Dictionary = each.projectile
			var hit: Dictionary = pr.onHit[0]
			var stick: Dictionary = pr.onHit[1]
			var p: ProjectileDef = ProjectileDef.new()
			p.color = color
			p.speed = pat.speed
			p.lift = pat.lift
			p.radius = pr.r
			p.life = pr.life
			p.gravity = pr.motion[0].g
			p.look = _javelin()
			p.damage = hit.amount
			p.knock = hit.knock
			p.shake = hit.shake
			p.stick_time = stick.time
			p.stick_grind = stick.grind
			p.stick_wall_time = pr.stickWall.time
			p.blast_radius = stick.blast
			p.blast_damage = stick.pop
			w.on_fire.append(_save(p, _projectile_path(id, 0)))
			w.from = _vec(pat.from)
			w.inherit = _vec(pat.inherit)
			w.volley_every = vol.every
			w.volley_flatter = pat.get("flatter", 0.0)
			w.volley_higher = pat.get("higher", 0.0)
		"quake":
			var a: Dictionary = acts[0]
			var pat: Dictionary = a.pattern
			var pr: Dictionary = a.projectile
			var boom: Dictionary = pr.onEnd[0]
			var cr: Dictionary = pr.onEnd[1]
			var g: GroundRunDef = GroundRunDef.new()
			g.search = cr.search
			g.steps = int(cr.steps)
			g.steps_min = int(cr.least)
			g.gap = cr.gap
			g.every = cr.every
			g.steps_per_charge = cr.run.perOrb
			g.radius_min = cr.each[0].radius.from
			g.radius_max = cr.each[0].radius.to
			g.damage = cr.each[0].damage.base
			var p: ProjectileDef = ProjectileDef.new()
			p.color = color
			p.speed = pat.speed
			p.lift = pat.lift
			p.radius = pr.r
			p.life = pr.life
			p.gravity = pr.motion[0].g
			p.blast_radius = boom.radius
			p.blast_damage = boom.damage
			p.ground_run = g
			w.on_fire.append(_save(p, _projectile_path(id, 0)))
			w.charges_as = WeaponDef.ChargesAs.ONE_SHOT
			w.from = _vec(pat.from)
			w.inherit = _vec(pat.inherit)
		"tentacles":
			var pp: Dictionary = j.get("params", {})
			var b: TentaclesBehaviour = TentaclesBehaviour.new()
			b.count_min = int(pp.least)
			b.count_max = int(pp.most)
			b.reach = pp.reach
			b.longer = pp.longer
			b.width = pp.width
			b.time = pp.time
			b.damage = pp.damage
			b.harder = pp.harder
			b.knock = pp.knock
			b.color = color
			w.behaviour = b
	return w


## A JS projectile's tail and smoke.
static func _trail_of(p: ProjectileDef, pr: Dictionary) -> void:
	if pr.has("tail"):
		p.tail_length = int(pr.tail.length)
		p.tail_color = Color(pr.tail.get("color", "#ffffff"))
	if pr.has("smoke"):
		p.smoke_every = pr.smoke.every
		p.smoke_size = pr.smoke.size
		p.smoke_grow = pr.smoke.grow
		p.smoke_life = pr.smoke.life
		p.smoke_color = Color(pr.smoke.get("color", "#9a8e96"))


## The JS "shard" look: a long sharp triangle, scaled to r.
static func _shard(r: float) -> PackedVector2Array:
	var l: float = r * 2.5
	var w: float = r * 0.75
	return [Vector2(l, 0), Vector2(-0.6 * l, -w), Vector2(-0.6 * l, w)]


## The JS "rocket" look: body and nose (no exhaust flicker).
static func _rocket() -> PackedVector2Array:
	return [Vector2(-12, -3.5), Vector2(4, -3.5), Vector2(4, -4.5), Vector2(10, 0), Vector2(4, 4.5),
		Vector2(4, 3.5), Vector2(-12, 3.5)]


## The JS "javelin" look: shaft and head.
static func _javelin() -> PackedVector2Array:
	return [Vector2(-30, -1.5), Vector2(0, -1.5), Vector2(0, -4.5), Vector2(18, 0), Vector2(0, 4.5),
		Vector2(0, 1.5), Vector2(-30, 1.5)]


## The JS "blade" look: a crescent of radius r, its horns pointing ahead. (The JS cut a circle out
## of a circle, and its outline crossed itself, which Godot can't fill. Here the inner edge pulls in
## by up to 55% of r in the middle and meets the outer arc at both horns, so it never crosses.)
static func _crescent(r: float) -> PackedVector2Array:
	const STEPS: int = 16
	var a0: float = 0.3
	var a1: float = PI * 1.7
	var pts: PackedVector2Array = []
	for k: int in STEPS + 1:
		pts.append(Vector2.from_angle(lerpf(a0, a1, float(k) / STEPS)) * r)
	for k: int in range(STEPS - 1, 0, -1):
		var t: float = float(k) / STEPS
		pts.append(Vector2.from_angle(lerpf(a0, a1, t)) * r * (1.0 - 0.55 * sin(PI * t)))
	return pts


## Weapons with their own code: their "params" become the behaviour's fields.
static func _behaviour(id: String, j: Dictionary, w: WeaponDef, color: Color) -> void:
	var p: Dictionary = j.get("params", {})
	match j.get("behaviour"):
		"gatling":
			var b: GatlingBehaviour = GatlingBehaviour.new()
			b.spin_up = p.get("up", 0.9)
			b.spin_down = p.get("down", 0.5)
			b.faster = p.get("faster", 0.0)
			b.wild = p.get("wild", 0.0)
			b.push = p.get("push", 0.0)
			b.color = color
			w.behaviour = b
			var shot: ProjectileDef = ProjectileDef.new()  # the gun() shot from its params
			shot.color = color
			shot.speed = p.get("speed", 0.0)
			shot.damage = p.get("damage", 0.0)
			shot.radius = p.get("r", 3.0)
			shot.knock = p.get("knock", 30.0)
			shot.jitter = p.get("jitter", 0.0)
			w.on_fire.append(_save(shot, _projectile_path(id, 0)))
			w.from = Vector2(14, 0)
			w.inherit = Vector2(0.3, 0.3)
		"blades":
			var b: BladesBehaviour = BladesBehaviour.new()
			b.life = p.get("life", 1.0)
			b.speed_x = p.get("speed", 700.0)
			b.under = p.get("under", 22.0)
			b.back = p.get("back", 6.0)
			b.length = p.get("len", 92.0)
			b.spin = p.get("spin", 8.73)
			b.from_above = p.get("fromAbove", 0.35)
			b.damage = p.get("damage", 2.5)
			b.knock = p.get("knock", 180.0)
			for s: String in p.get("inflicts", []):
				b.inflicts.append(StringName(s))
			b.color = color
			w.behaviour = b
		"chainsaw":
			var b: ChainsawBehaviour = ChainsawBehaviour.new()
			b.length = p.get("len", 78.0)
			b.half = p.get("half", 7.0)
			b.low = p.get("low", 9.0)
			b.damage = p.get("damage", 0.9)
			b.kick = p.get("kick", 30.0)
			b.slow = p.get("slow", 0.7)
			b.slow_biting = p.get("slowBiting", 0.4)
			b.color = color
			w.behaviour = b
		_:
			push_warning("JsonImport: %s: no Godot behaviour for '%s'" % [id, j.get("behaviour")])


## The Bomb's own numbers: one bomb projectile per charge, and the cluster split at full charge.
static func _bomb(id: String, b: Dictionary, w: WeaponDef, color: Color) -> void:
	var t: Dictionary = b.get("throw", {})
	var p: ProjectileDef = ProjectileDef.new()
	p.color = color
	p.speed = t.get("speed", 0.0)
	p.lift = t.get("lift", 0.0)
	p.gravity = t.get("gravity", 0.0)
	p.radius = t.get("r", 7.0)
	p.life = b.get("fuse", 0.0)
	p.bounces = BOMB_BOUNCES
	p.blast_radius = b.get("blast", {}).get("radius", 0.0)
	p.blast_damage = b.get("blast", {}).get("damage", 0.0)
	w.on_fire.append(_save(p, _projectile_path(id, 0)))
	w.from = _vec(t.get("from", [0, 0]))
	w.inherit = _vec(t.get("inherit", [0, 0]))

	var c: Dictionary = b.get("charge", {})
	w.charges_max = int(c.get("max", 0))
	w.volley_every = c.get("every", 0.0)
	w.volley_farther = t.get("farther", 0.0)
	w.volley_higher = t.get("higher", 0.0)
	if c.has("split"):
		var s: Dictionary = _read("bomb-types/%s.json" % c["split"]).get("split", {})
		var size: float = s.get("size", 1.0)
		var piece: ProjectileDef = ProjectileDef.new()
		piece.color = Color(_read("bomb-types/%s.json" % c["split"]).get("color", "#f08a3c"))
		piece.radius = s.get("r", 4.0)
		piece.gravity = p.gravity
		piece.bounces = BOMB_BOUNCES
		var life: Dictionary = s.get("life", {})
		piece.life = life.get("base", 0.5)
		piece.life_random = life.get("random", 0.0)
		piece.blast_radius = p.blast_radius * size
		piece.blast_damage = p.blast_damage * size
		var full: FullChargeDef = FullChargeDef.new()
		full.split_count = int(s.get("count", 0))
		full.split_speed = s.get("speed", 0.0)
		full.split_arc = s.get("arc", 0.0)
		full.split_into = _save(piece, "res://content/projectiles/%s_%s.tres" % [id, c["split"]])
		w.full_charge = full


static func _enemy(j: Dictionary) -> EnemyDef:
	var e: EnemyDef = EnemyDef.new()
	var id: String = j.get("id", "")
	var comp: Dictionary = j.get("components", {})
	var body: Dictionary = comp.get("body", {})
	var health: Dictionary = comp.get("health", {})
	var contact: Dictionary = comp.get("contact", {})
	e.name = j.get("name", "")
	e.color = Color(j.get("color", "#ffffff"))
	e.hp = health.get("hp", 1.0)
	e.respawn = health.get("respawn", 0.0)
	e.radius = body.get("r", 10.0)
	e.mass = body.get("mass", 1.0)
	e.touch_damage = contact.get("damage", 0.0)
	e.bite = contact.get("style") == "bite"
	e.bite_reach = contact.get("reach", 0.0)
	e.bounce = contact.get("bounce", 1.6)
	e.ink = int(comp.get("drops", {}).get("ink", 1))
	e.scrap = int(comp.get("drops", {}).get("scrap", 0))
	var looks: Dictionary = { "dummy": EnemyDef.Look.DUMMY, "bigdummy": EnemyDef.Look.BIG_DUMMY,
		"drifter": EnemyDef.Look.DRIFTER, "swarmer": EnemyDef.Look.SWARMER, "chaser": EnemyDef.Look.CHASER,
		"darter": EnemyDef.Look.DARTER, "orbiter": EnemyDef.Look.ORBITER, "turret": EnemyDef.Look.TURRET,
		"hopper": EnemyDef.Look.HOPPER, "crawler": EnemyDef.Look.CRAWLER, "midboss": EnemyDef.Look.MIDBOSS }
	e.look = looks.get(id, EnemyDef.Look.DUMMY)
	var brain: Dictionary = comp.get("brain", {})
	var steps: Array = brain.get("steps", [])
	var params: Dictionary = brain.get("params", {})
	var step: Callable = func(type: String) -> Dictionary:
		for st: Dictionary in steps:
			if st.get("type") == type:
				return st
		return {}
	var b: EnemyBrain = null
	match id:
		"drifter":
			var h: Dictionary = step.call("hover")
			var hb: HoverBrain = HoverBrain.new()
			hb.size = Vector2(h.x.amp, h.y.amp)
			hb.rate = Vector2(h.x.rate, h.y.rate)
			hb.pull = h.get("pull", 4.0)
			b = hb
		"swarmer":
			var sb: SwarmBrain = SwarmBrain.new()
			sb.seek_push = step.call("seek").get("push", 5.0)
			sb.jitter = step.call("jitter").get("amount", 0.0)
			sb.apart = step.call("separate").get("within", 0.0)
			sb.apart_push = step.call("separate").get("push", 0.0)
			sb.speed_max = step.call("cap").get("speed", 1.0)
			b = sb
		"chaser":
			var cb: ChaserBrain = ChaserBrain.new()
			cb.seek_push = step.call("seek").get("push", 4.0)
			cb.home_push = step.call("goHome").get("push", 4.0)
			for st: Dictionary in steps:
				if st.get("type") == "cap" and st.get("when") == "clear":
					cb.speed_max = st.speed
			b = cb
		"darter":
			var S: Dictionary = brain.states
			var stalk: Dictionary = S.stalk.steps.filter(func(x: Dictionary) -> bool: return x.type == "keepDistance")[0]
			var db: DarterBrain = DarterBrain.new()
			db.keep = stalk.keep
			db.push = stalk.push
			db.back = stalk.back
			db.aim_within = S.stalk.next[0].when.within
			db.aim_time = S.aim.time
			db.dash_time = S.dash.time
			db.dash_speed = S.dash.steps[0].speed
			db.rest_time = S.rest.time
			b = db
		"orbiter":
			var c: Dictionary = step.call("circle")
			var sh: Dictionary = step.call("shoot")
			var ob: OrbiterBrain = OrbiterBrain.new()
			ob.ring = c.ring
			ob.around = c.around
			ob.pull = c.pull
			ob.every = sh.every
			ob.vary_min = sh.vary[0]
			ob.vary_plus = sh.vary[1]
			ob.tell = sh.tell
			ob.shot_speed = sh.speed
			ob.shot = _enemy_shot(id, sh.r, sh.life, sh.damage, e.color)
			b = ob
		"turret":
			var tb: TurretBrain = TurretBrain.new()
			tb.range_ = params.range
			tb.every = params.every
			tb.tell = params.tell
			tb.shot_speed = params.shot
			tb.shot = _enemy_shot(id, 6.0, 3.0, 1.0, e.color)  # (enemies.js turret: r 6, life 3, damage 1)
			b = tb
		"hopper":
			var hb: HopperBrain = HopperBrain.new()
			hb.hop = params.hop
			hb.every = params.every
			hb.gravity = params.gravity
			hb.shot_speed = params.shot
			hb.shot = _enemy_shot(id, 5.0, 3.0, 1.0, Color("#ffd447"))  # (enemies.js hopper's shot)
			b = hb
		"crawler":
			var cb: CrawlerBrain = CrawlerBrain.new()
			cb.parts = int(params.parts)
			cb.range_ = params.range
			cb.every = params.every
			cb.burst = int(params.burst)
			cb.gap = params.gap
			cb.spread = params.spread
			cb.shot_speed = params.needle
			# (enemies.js crawlerNeedles: r 3, life 2.5, damage 1, the needle look)
			cb.shot = _enemy_shot(id, 3.0, 2.5, 1.0, Color("#d6ff9a"), PackedVector2Array([Vector2(-7, -1),
				Vector2(4, -1), Vector2(4, -2), Vector2(8, 0), Vector2(4, 2), Vector2(4, 1), Vector2(-7, 1)]))
			b = cb
		"midboss":
			var mb: MidbossBrain = MidbossBrain.new()
			mb.every = params.every
			mb.tell = params.tell
			mb.pack = int(params.pack)
			mb.swarm = int(params.swarm)
			mb.most = int(params.most)
			mb.pack_of = load("res://content/enemies/darter.tres")
			mb.swarm_of = load("res://content/enemies/swarmer.tres")
			b = mb
			e.layer = -1  # big: you fly over it
			e.rig = load("res://rigs/test_bossman.tscn")  # (the JS midboss is drawn as this rig)
	# Elites drop the odd relic (transition plan T3; the numbers are a first guess).
	e.relic_chance = {"midboss": 1.0, "bigdummy": 0.2}.get(id, 0.0)
	if b != null:
		b.speed = brain.get("speed", params.get("speed", 0.0))
		b.sight = brain.get("sight", params.get("sight", 0.0))
	e.brain = b
	return e


## An enemy's shot (it hurts the player): content/projectiles/enemy_<id>.tres.
static func _enemy_shot(id: String, r: float, life: float, damage: float, color: Color,
		look: PackedVector2Array = PackedVector2Array()) -> ProjectileDef:
	var p: ProjectileDef = ProjectileDef.new()
	p.radius = r
	p.life = life
	p.damage = damage
	p.color = color
	p.look = look
	return _save(p, "res://content/projectiles/enemy_%s.tres" % id)


static func _read(rel: String) -> Dictionary:
	var path: String = ProjectSettings.globalize_path("res://").path_join(SRC).path_join(rel).simplify_path()
	if not FileAccess.file_exists(path):
		path = ProjectSettings.globalize_path("res://").path_join(SRC_RENAMED).path_join(rel).simplify_path()
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("JsonImport: can't read %s" % path)
		return {}
	return JSON.parse_string(text)


static func _save(res: Resource, path: String) -> Resource:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var err: Error = ResourceSaver.save(res, path)
	if err != OK:
		push_error("JsonImport: can't save %s (%s)" % [path, error_string(err)])
	res.take_over_path(path)  # so whatever refers to it links to the file instead of embedding it
	return res


static func _projectile_path(id: String, i: int) -> String:
	return "res://content/projectiles/%s.tres" % id if i == 0 else "res://content/projectiles/%s_%d.tres" % [id, i]


static func _vec(a: Array) -> Vector2:
	return Vector2(a[0], a[1])
