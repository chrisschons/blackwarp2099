class_name EffectImport
extends RefCounted
## Builds content/effects/<id>.tres (EffectDef + EffectLayers) from ../theblackwarp's
## effects/*.json. Point lists become Curves (linear), colour stops Gradients. Run with
## tools/import.tscn -- effects.

const SRC: String = "../theblackwarp/game/src/content"
const EFFECTS: Array[String] = ["blast-ring", "bleed-fog", "dissolve-burst", "goo-blob", "halftone-explosion",
	"heat-haze", "ink-splat", "ink", "picture-burst", "print-hit", "smoke-puff", "spark-spray", "sparks"]


static func run(ids: Array[String] = EFFECTS) -> void:
	for id: String in ids:
		var j: Dictionary = _read("effects/%s.json" % id)
		var e: EffectDef = EffectDef.new()
		e.name = j.get("name", id)
		if j.has("color"):
			e.color = Color(j.color)
		e.loop = j.get("loop", false)
		e.under = j.get("under", false)
		var layers: Array[EffectLayer] = []
		for l: Dictionary in j.get("layers", []):
			layers.append(_layer(l))
		e.layers = layers
		var err: Error = ResourceSaver.save(e, "res://content/effects/%s.tres" % id)
		if err != OK:
			push_error("EffectImport: can't save %s" % id)
	make_presets()
	print("EffectImport: done ", ids)


## Godot-native effects (not from the JS): the metablob halftone splat on blasts (the stray-thoughts
## programmatic effect, and the "ink as goo" look).
static func make_presets() -> void:
	var e: EffectDef = EffectDef.new()
	e.name = "Halftone splat"
	e.color = Color("#ffd447")
	var blobs: EffectLayer = EffectLayer.new()
	blobs.kind = EffectLayer.Kind.EMITTER
	blobs.burst = 12
	blobs.speed = 40.0
	blobs.speed_plus = 220.0
	blobs.speed_scales = EffectLayer.Scales.ALL
	blobs.life = 0.5
	blobs.life_plus = 0.4
	blobs.size = 10.0
	blobs.size_plus = 14.0
	blobs.size_scales = EffectLayer.Scales.ALL
	blobs.drag = 4.0
	blobs.gravity = 60.0
	blobs.size_over = _curve([[0, 0.5], [0.2, 1], [1, 0.6]])
	blobs.alpha_over = _curve([[0, 1], [0.7, 1], [1, 0]])
	var goo: EffectLayer = EffectLayer.new()
	goo.kind = EffectLayer.Kind.SHADER
	goo.shader = &"metaball"
	goo.params = { "blur": 8, "threshold": 0.45 }
	var dots: EffectLayer = EffectLayer.new()
	dots.kind = EffectLayer.Kind.SHADER
	dots.shader = &"halftone"
	dots.params = { "size": 6, "strength": 0.6, "cut": true }
	e.layers = [blobs, goo, dots]
	ResourceSaver.save(e, "res://content/effects/halftone-splat.tres")


static func _layer(l: Dictionary) -> EffectLayer:
	var L: EffectLayer = EffectLayer.new()
	L.kind = { "emitter": EffectLayer.Kind.EMITTER, "shape": EffectLayer.Kind.SHAPE, "ribbon": EffectLayer.Kind.RIBBON,
		"feel": EffectLayer.Kind.FEEL, "shader": EffectLayer.Kind.SHADER }.get(l.get("type"), EffectLayer.Kind.EMITTER)
	L.at = l.get("at", 0.0)
	L.duration = l.get("for", 0.0)
	if l.has("color"):
		L.has_color = true
		L.color = Color(l.color)
	L.alpha = l.get("alpha", 1.0)
	L.alpha_over = _curve(l.get("alphaOver"))
	match L.kind:
		EffectLayer.Kind.EMITTER:
			L.burst = int(l.get("burst", 0))
			var rate: Variant = l.get("rate", 0.0)
			if rate is Dictionary:
				L.rate_by_speed = true
				L.rate = rate.get("from", 0.0)
				L.rate_max = rate.get("to", 0.0)
				var rr: Array = l.get("rateRange", [0, 600])
				L.rate_range = Vector2(rr[0], rr[1])
			else:
				L.rate = rate
			var from: Dictionary = l.get("from", {})
			match from.get("type", ""):
				"circle":
					L.from = EffectLayer.From.CIRCLE
					L.from_radius = from.get("radius", 0.0)
					L.from_edge = from.get("edge", false)
				"line":
					L.from = EffectLayer.From.LINE
					L.from_size = Vector2(from.get("length", 0.0), 0)
				"box":
					L.from = EffectLayer.From.BOX
					L.from_size = Vector2(from.get("w", 0.0), from.get("h", 0.0))
			L.aim = { "fixed": EffectLayer.Aim.FIXED, "out": EffectLayer.Aim.OUT }.get(l.get("aim", "dir"), EffectLayer.Aim.DIR)
			L.angle = l.get("angle", 0.0)
			L.arc = l.get("arc", TAU)
			var sp: Array = _num(l.get("speed", 0.0))
			L.speed = sp[0]
			L.speed_plus = sp[1]
			L.speed_scales = sp[2]
			var lf: Array = _num(l.get("life", 0.5))
			L.life = lf[0]
			L.life_plus = lf[1]
			L.curves_over = l.get("curvesOver", 0.0)
			var sz: Array = _num(l.get("size", 2.0))
			L.size = sz[0]
			L.size_plus = sz[1]
			L.size_scales = sz[2]
			L.size_over = _curve(l.get("sizeOver"))
			L.grow = l.get("grow", 0.0)
			L.drag = l.get("drag", 0.0)
			L.gravity = l.get("gravity", 0.0)
			var dr: Array = l.get("drift", [0, 0])
			L.drift = Vector2(dr[0], dr[1])
			L.jitter = l.get("jitter", 0.0)
			var flow: Dictionary = l.get("flow", {})
			L.flow_strength = flow.get("strength", 0.0)
			L.flow_scale = flow.get("scale", 0.01)
			L.flow_speed = flow.get("speed", 0.0)
			if l.has("colors"):
				var g: Gradient = Gradient.new()
				g.offsets = PackedFloat32Array(l.colors.map(func(s: Dictionary) -> float: return s.at))
				g.colors = PackedColorArray(l.colors.map(func(s: Dictionary) -> Color: return Color(s.color)))
				L.colors = g
			var part: Dictionary = l.get("particle", {})
			match part.get("shape", ""):
				"drip":
					L.particle = EffectLayer.Particle.DRIP
					L.drip_stretch = part.get("stretch", 2.0)
					L.drip_full_at = part.get("fullAt", 300.0)
				"splat":
					L.particle = EffectLayer.Particle.SPLAT
					L.splat_points = int(part.get("points", 7))
					L.splat_rough = part.get("rough", 0.5)
				"sprite":
					L.particle = EffectLayer.Particle.SPRITE
					var sd: Dictionary = _read("sprites/%s.json" % part.id)
					L.texture = load("res://img/sprites/%s" % sd.get("file", ""))
					L.turn = EffectLayer.Turn.SPIN if part.get("turn") == "spin" else EffectLayer.Turn.ALONG
					L.spin = part.get("spin", 6.0)
			L.outline = part.get("outline", 0.0)
			var gh: Dictionary = l.get("ghosts", {})
			L.ghosts = int(gh.get("count", 0))
			L.ghost_gap = gh.get("gap", 0.03)
		EffectLayer.Kind.SHAPE:
			L.shape = EffectLayer.Shape.DISC if l.get("shape") == "disc" else EffectLayer.Shape.RING
			L.life = l.get("life", 0.3)
			L.radius = l.get("radius", 40.0)
			L.radius_over = _curve(l.get("radiusOver"))
			L.width = l.get("width", 4.0)
			L.width_over = _curve(l.get("widthOver"))
			L.follow = l.get("follow", false)
		EffectLayer.Kind.RIBBON:
			L.life = l.get("life", 0.3)
			L.width = l.get("width", 6.0)
			L.width_over = _curve(l.get("widthOver"))
		EffectLayer.Kind.FEEL:
			L.shake = l.get("shake", 0.0)
			L.hitstop = l.get("hitstop", 0.0)
			L.punch = l.get("punch", 0.0)
			L.feel_scales = l.get("scales", false)
			var fl: Dictionary = l.get("flash", {})
			L.flash_time = fl.get("time", 0.0)
			L.flash_alpha = fl.get("alpha", 0.6)
			L.flash_color = Color(fl.get("color", "#ffffff"))
		EffectLayer.Kind.SHADER:
			L.on_screen = l.get("on") == "screen"
			var sh: Dictionary = l.get("shader", {}).duplicate()
			L.shader = StringName(sh.get("id", ""))
			sh.erase("id")
			L.params = sh
	return L


## A JS number with a random part: 80, or { base, plus, scales } → [base, plus, scales].
static func _num(v: Variant) -> Array:
	if v is Dictionary:
		var s: EffectLayer.Scales = { "all": EffectLayer.Scales.ALL, "plus": EffectLayer.Scales.PLUS }.get(v.get("scales", ""), EffectLayer.Scales.NONE)
		return [float(v.get("base", 0.0)), float(v.get("plus", 0.0)), s]
	return [float(v), 0.0, EffectLayer.Scales.NONE]


## [[t, v], ...] → a linear Curve (null when there's none).
static func _curve(points: Variant) -> Curve:
	if not points is Array or (points as Array).is_empty():
		return null
	var c: Curve = Curve.new()
	var top: float = 1.0
	for p: Array in points:
		top = maxf(top, p[1])
	c.max_value = top
	for p: Array in points:
		c.add_point(Vector2(p[0], p[1]), 0.0, 0.0, Curve.TANGENT_LINEAR, Curve.TANGENT_LINEAR)
	return c


static func _read(rel: String) -> Dictionary:
	var path: String = ProjectSettings.globalize_path("res://").path_join(SRC).path_join(rel).simplify_path()
	var text: String = FileAccess.get_file_as_string(path)
	return JSON.parse_string(text) if not text.is_empty() else {}
