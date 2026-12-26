class_name Occlusion
extends Node
## Which characters are hidden behind front art (plans/complete/occlusion.md OC1). Owned by Combat (made if
## the area has none). Each physics step, in screen space: every Occludable's rect against every
## on-screen Occluder's targets drawn above it; covered when one of a 3 × 3 grid of points in the
## overlap is opaque in the target's texture. Each character's `amount` eases toward covered
## (Tune.occlude_ease); each occluder's `amount_for_player` toward "a player is behind it" (the fade
## and the halftone follow that). F1 (the debug readout) also shows the quads and rects.
## While the tree is paused (talk, pause, death screen, changing areas) it keeps running and eases
## every outline and cut out: nothing shows through art while the world sits behind a screen.
## During a Surge the outline's colours swap toward the ink wash's (paper ↔ ink).

## Draw the occluders' quads and the characters' rects (red while covered). Follows F1.
static var show_debug: bool = false
## Alpha of each texture (alpha over ALPHA_MIN counts), built once per texture that has an occluder.
static var _bitmaps: Dictionary = {}
const ALPHA_MIN: float = 0.5

var _debug_layer: CanvasLayer
var _debug: Node2D
var _slots: Array[Dictionary] = []
## The Surge wash now (0–1): the outline's colours swap toward its palette.
var surge_look: float = 0.0
var _holes: PackedVector4Array = PackedVector4Array([Vector4.ZERO, Vector4.ZERO])  ## (reused) the mask shapes for the character being fed


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # (eases out while a screen pauses the world)
	_debug_layer = CanvasLayer.new()
	_debug_layer.layer = 6
	add_child(_debug_layer)
	_debug = Node2D.new()
	_debug.draw.connect(_draw_debug)
	_debug_layer.add_child(_debug)
	_warm.call_deferred()


## Draws one outline (at amount 0: nothing shows) for a few frames, so its shader compiles at load,
## not the first time something goes behind a rock.
func _warm() -> void:
	if not is_inside_tree():
		return
	var o: OcclusionOutline = OcclusionOutline.new()
	var p: Polygon2D = Polygon2D.new()
	p.polygon = PackedVector2Array([Vector2.ZERO, Vector2(2, 0), Vector2(0, 2)])
	o.add_child(p)
	o.visible = true
	add_child(o)
	for i: int in 3:
		await get_tree().process_frame
	o.queue_free()


func _physics_process(delta: float) -> void:
	var surge: Surge = Combat.current.surge if Combat.current != null else null
	surge_look = surge._look if surge != null else 0.0
	step(delta, get_viewport().get_visible_rect(), get_tree().paused)
	_debug.visible = show_debug
	if show_debug:
		_debug.queue_redraw()


## One step: refresh every occluder's screen shapes and every character's rect, find what covers
## what, ease the amounts, apply fades.
func step(delta: float, view: Rect2, veiled: bool = false) -> void:
	if Occluder.all.is_empty() and _settled:
		return  # no front art here (most areas): nothing can cover anyone
	for o: Occluder in Occluder.all:
		refresh_occluder(o, view)
		o.player_behind = false
	for c: Occludable in Occludable.all:
		c.refresh()
		c.covering.clear()
		if not veiled and c.rect.size != Vector2.ZERO and view.intersects(c.rect):
			for o: Occluder in Occluder.all:
				if o.on_screen and covers(o, c):
					c.covering.append(o)
		c.amount = ease_amount(c.amount, not c.covering.is_empty(), delta, Tune.occlude_ease)
		c.outline_amount = ease_amount(c.outline_amount, outlined(c), delta, Tune.occlude_ease)
		_update_outline(c)
		if c.kind == Occludable.Kind.PLAYER:
			for o: Occluder in c.covering:
				o.player_behind = true
	for o: Occluder in Occluder.all:
		o.amount_for_player = ease_amount(o.amount_for_player, o.player_behind, delta, Tune.occlude_ease)
		if o.mode == Occluder.Mode.FADE:
			o.apply_fade(Tune.occlude_fade_alpha)
		elif o.cuts():
			_feed_holes(o)
	_settled = Occluder.all.is_empty() and Occludable.all.all(func(c: Occludable) -> bool:
		return c.amount == 0.0 and c.outline_amount == 0.0)


## No front art, and every outline has faded out.
var _settled: bool = false


## Base-resolution screen px → world px at the usual view (540 world px across the 720 base px), for
## the cut's dot spacing: the dots sit on the art in world px, so their size doesn't pulse with zoom.
const WORLD_PER_BASE: float = 540.0 / 720.0

## HALFTONE / BOTH: up to 2 holes, one per player near it, at its eased player amount.
func _feed_holes(o: Occluder) -> void:
	var vp: Viewport = get_viewport() if is_inside_tree() else null
	var fin: Transform2D = vp.get_final_transform() if vp != null else Transform2D.IDENTITY
	_holes.fill(Vector4.ZERO)
	var n: int = 0
	if o.amount_for_player > 0.0:
		for c: Occludable in Occludable.all:
			if n >= 2 or c.kind != Occludable.Kind.PLAYER or c.rect.size == Vector2.ZERO:
				continue
			if not _near(o, c.rect.get_center(), o.radius):
				continue
			var h: Vector3 = to_framebuffer(c.rect.get_center(), o.radius, fin)
			_holes[n] = Vector4(h.x, h.y, h.z, o.amount_for_player)
			n += 1
	for t: CanvasItem in o.targets:
		var m: ShaderMaterial = t.material as ShaderMaterial if is_instance_valid(t) else null
		if m == null:
			continue
		m.set_shader_parameter(&"occ_holes", _holes)
		m.set_shader_parameter(&"occ_dot", Tune.occlude_dot * WORLD_PER_BASE)


static func _near(o: Occluder, p: Vector2, r: float) -> bool:
	for sh: Dictionary in o.shapes:
		if sh.on and (sh.bounds as Rect2).grow(r).has_point(p):
			return true
	return false


## A base-resolution screen point and radius in framebuffer pixels (x, y, radius), through the
## window's stretch.
static func to_framebuffer(p: Vector2, radius: float, final_xf: Transform2D) -> Vector3:
	var q: Vector2 = final_xf * p
	return Vector3(q.x, q.y, radius * final_xf.get_scale().x)


## The halftone cut's twin (fx/depth.gdshader's occ block): is framebuffer pixel `px` kept with a
## full-strength hole at `centre`?
static func halftone_keep(px: Vector2, centre: Vector2, radius: float, spacing: float, angle: float) -> bool:
	var t: float = px.distance_to(centre) / radius
	if t >= 1.0:
		return true
	var g: Vector2 = Vector2(cos(angle) * px.x + sin(angle) * px.y, -sin(angle) * px.x + cos(angle) * px.y) / spacing
	var d: float = (Vector2(g.x - floorf(g.x), g.y - floorf(g.y)) - Vector2(0.5, 0.5)).length()
	return d < 0.72 * smoothstep(0.0, 1.0, t)


## Is c covered by an occluder that outlines (OUTLINE, BOTH)?
static func outlined(c: Occludable) -> bool:
	for o: Occluder in c.covering:
		if o.mode == Occluder.Mode.OUTLINE or o.mode == Occluder.Mode.BOTH:
			return true
	return false


## The outline of c: made the first time it shows, copies of c's drawings synced and the shader
## fed while its amount is above 0, hidden at 0.
func _update_outline(c: Occludable) -> void:
	if c.outline_amount <= 0.0 or c.rect.size == Vector2.ZERO:
		if c.outline != null:
			c.outline.visible = false
		return
	if c.outline == null:
		c.outline = OcclusionOutline.new()
		c.add_child(c.outline)
	var ol: OcclusionOutline = c.outline
	mask_slots(c, _slots)
	if not _slots.is_empty():  # (none: keep last step's mask while it fades out)
		feed_mask(ol.mat, _slots)
	ol.sync(c.sources())
	ol.visible = true
	var m: ShaderMaterial = ol.mat
	var vp: Viewport = c.get_viewport()
	m.set_shader_parameter(&"amount", c.outline_amount)
	m.set_shader_parameter(&"view_size", vp.get_visible_rect().size)
	m.set_shader_parameter(&"px_scale", vp.get_final_transform().get_scale().x)
	m.set_shader_parameter(&"boost", c.boost())
	var look: Dictionary = outline_look(c.kind)
	m.set_shader_parameter(&"outline_color", surge_color(look.color, surge_look))
	m.set_shader_parameter(&"rim_color", surge_color(look.rim, surge_look))
	m.set_shader_parameter(&"line_px", look.line)
	m.set_shader_parameter(&"rim_px", look.rim_px)


## A colour during a Surge wash at `look` (0–1): light colours go toward ink, dark toward paper,
## so the outline still reads over the paper-coloured wash.
static func surge_color(c: Color, look: float) -> Color:
	var paper: Color = Color("#ece4d0")
	var to: Color = Fx.INK if c.get_luminance() > 0.5 else paper
	return Color(c.lerp(to, clampf(look, 0.0, 1.0)), c.a)


## The outline's colours and widths for a kind of character (from Tune).
static func outline_look(kind: Occludable.Kind) -> Dictionary:
	match kind:
		Occludable.Kind.ENEMY:
			return { "color": Tune.occlude_enemy_color, "rim": Fx.INK, "line": Tune.occlude_line_px, "rim_px": Tune.occlude_rim_px }
		Occludable.Kind.NPC:
			return { "color": Tune.occlude_npc_color, "rim": Fx.INK, "line": Tune.occlude_line_px * 0.75, "rim_px": Tune.occlude_rim_px * 0.75 }
	return { "color": Tune.occlude_player_color, "rim": Fx.INK, "line": Tune.occlude_line_px, "rim_px": Tune.occlude_rim_px }


## Up to 2 shapes (occluder targets that outline and overlap c), nearest to c's centre first, into
## `into` (cleared first).
static func mask_slots(c: Occludable, into: Array[Dictionary]) -> void:
	into.clear()
	var mid: Vector2 = c.rect.get_center()
	for o: Occluder in c.covering:
		if o.mode != Occluder.Mode.OUTLINE and o.mode != Occluder.Mode.BOTH:
			continue
		for sh: Dictionary in o.shapes:
			if not sh.on or int(sh.z) <= c.z or not (sh.bounds as Rect2).intersects(c.rect):
				continue
			into.append(sh)
	if into.size() > 2:
		into.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return (a.bounds as Rect2).get_center().distance_squared_to(mid) < (b.bounds as Rect2).get_center().distance_squared_to(mid))
		into.resize(2)


## Feeds an outline material its mask: each slot's texture, screen → UV mapping and drawn part, or
## its screen rect when it has no texture.
static func feed_mask(m: ShaderMaterial, slots: Array[Dictionary]) -> void:
	m.set_shader_parameter(&"occ_count", slots.size())
	for k: int in slots.size():
		var sh: Dictionary = slots[k]
		var tex: Texture2D = sh.get("tex")
		var rect_only: bool = sh.bitmap == null or tex == null
		m.set_shader_parameter(StringName("occ_rect_only_%d" % k), rect_only)
		if rect_only:
			var b: Rect2 = sh.bounds
			m.set_shader_parameter(StringName("occ_rect_%d" % k), Vector4(b.position.x, b.position.y, b.size.x, b.size.y))
			continue
		var size: Vector2 = tex.get_size()
		var to_uv: Transform2D = uv_transform(sh.xf, size)
		var src: Rect2i = sh.src
		m.set_shader_parameter(StringName("occ_tex_%d" % k), tex)
		m.set_shader_parameter(StringName("occ_x_%d" % k), to_uv.x)
		m.set_shader_parameter(StringName("occ_y_%d" % k), to_uv.y)
		m.set_shader_parameter(StringName("occ_o_%d" % k), to_uv.origin)
		m.set_shader_parameter(StringName("occ_uv_%d" % k), Vector4(src.position.x / size.x, src.position.y / size.y,
			src.size.x / size.x, src.size.y / size.y))


## Screen → texture UV, from screen → texture pixels and the texture's size.
static func uv_transform(screen_to_px: Transform2D, tex_size: Vector2) -> Transform2D:
	return Transform2D(Vector2(1.0 / tex_size.x, 0.0), Vector2(0.0, 1.0 / tex_size.y), Vector2.ZERO) * screen_to_px


## A screen point's texture UV (the GDScript twin of the shader's mapping).
static func screen_to_uv(p: Vector2, screen_to_px: Transform2D, tex_size: Vector2) -> Vector2:
	return uv_transform(screen_to_px, tex_size) * p


## Eases 0–1 toward 1 (on) or 0 over `time` seconds.
static func ease_amount(a: float, on: bool, delta: float, time: float) -> float:
	return move_toward(a, 1.0 if on else 0.0, delta / maxf(time, 0.0001))


## Does one of o's targets, drawn above c, cover c?
static func covers(o: Occluder, c: Occludable) -> bool:
	for sh: Dictionary in o.shapes:
		if not sh.on or int(sh.z) <= c.z:
			continue
		var bounds: Rect2 = sh.bounds
		if not bounds.intersects(c.rect):
			continue
		if covered(c.rect, sh.xf, sh.bitmap, sh.src, bounds):
			return true
	return false


## Is any of a 3 × 3 grid of points in the overlap of `char_rect` and the target opaque? `xf` maps
## screen → texture pixels, `bitmap` is the texture's alpha, `src` the part of it drawn (empty: all
## of it). No bitmap (a Polygon2D, no texture): covered wherever it overlaps `bounds`.
static func covered(char_rect: Rect2, xf: Transform2D, bitmap: BitMap, src: Rect2i = Rect2i(),
		bounds: Rect2 = Rect2()) -> bool:
	if bitmap == null:
		return char_rect.intersects(bounds)
	var full: Rect2i = Rect2i(Vector2i.ZERO, bitmap.get_size())
	var drawn: Rect2i = full if src.size == Vector2i.ZERO else src.intersection(full)
	var inv: Transform2D = xf.affine_inverse()
	var q: Rect2 = Rect2(inv * Vector2(drawn.position), Vector2.ZERO)
	q = q.expand(inv * Vector2(drawn.end.x, drawn.position.y))
	q = q.expand(inv * Vector2(drawn.end))
	q = q.expand(inv * Vector2(drawn.position.x, drawn.end.y))
	var over: Rect2 = char_rect.intersection(q)
	if over.size.x <= 0.0 or over.size.y <= 0.0:
		return false
	for j: int in 3:
		for i: int in 3:
			var p: Vector2 = over.position + over.size * Vector2((i + 0.5) / 3.0, (j + 0.5) / 3.0)
			var px: Vector2 = xf * p
			var ip: Vector2i = Vector2i(floori(px.x), floori(px.y))
			if drawn.has_point(ip) and bitmap.get_bitv(ip):
				return true
	return false


## Updates o's per-target screen shapes ({ on, xf, bounds, bitmap, src, z }, reused) and whether
## any of it is on screen.
static func refresh_occluder(o: Occluder, view: Rect2) -> void:
	while o.shapes.size() < o.targets.size():
		o.shapes.append({ "on": false, "xf": Transform2D.IDENTITY, "bounds": Rect2(), "bitmap": null, "tex": null, "src": Rect2i(), "z": 0 })
	if o.shapes.size() > o.targets.size():
		o.shapes.resize(o.targets.size())
	o.on_screen = false
	for i: int in o.targets.size():
		var t: CanvasItem = o.targets[i]
		var sh: Dictionary = o.shapes[i]
		sh.on = is_instance_valid(t) and t.is_visible_in_tree()
		if not sh.on:
			continue
		sh.bounds = screen_rect(t)
		sh.z = effective_z(t)
		sh.bitmap = null
		sh.tex = null
		if t is Sprite2D and (t as Sprite2D).texture != null:
			var s: Sprite2D = t
			sh.xf = sprite_screen_to_pixel(s)
			sh.bitmap = bitmap_for(s.texture)
			sh.tex = s.texture
			sh.src = HostOutline.source_rect(s)
		if view.intersects(sh.bounds):
			o.on_screen = true


## Screen (the viewport's canvas) → texture pixels for a sprite, with its centring, offset, frame
## and flips.
static func sprite_screen_to_pixel(s: Sprite2D) -> Transform2D:
	var rect: Rect2 = s.get_rect()
	var src: Rect2i = HostOutline.source_rect(s)
	var k: Vector2 = Vector2(src.size) / Vector2(maxf(rect.size.x, 0.0001), maxf(rect.size.y, 0.0001))
	var sx: float = -k.x if s.flip_h else k.x
	var sy: float = -k.y if s.flip_v else k.y
	var ox: float = src.position.x + src.size.x + rect.position.x * k.x if s.flip_h else src.position.x - rect.position.x * k.x
	var oy: float = src.position.y + src.size.y + rect.position.y * k.y if s.flip_v else src.position.y - rect.position.y * k.y
	var local_to_px: Transform2D = Transform2D(Vector2(sx, 0.0), Vector2(0.0, sy), Vector2(ox, oy))
	return local_to_px * s.get_global_transform_with_canvas().affine_inverse()


## A drawing's bounding rect on screen (Sprite2D: its rect; Polygon2D: its points; anything with an
## occlusion_rect(): that, in its own space).
static func screen_rect(ci: CanvasItem) -> Rect2:
	var xf: Transform2D = ci.get_global_transform_with_canvas()
	var local: Rect2 = Rect2()
	if ci is Sprite2D:
		if (ci as Sprite2D).texture == null:
			return Rect2()
		local = (ci as Sprite2D).get_rect()
	elif ci is Polygon2D:
		var pg: Polygon2D = ci
		if pg.polygon.is_empty():
			return Rect2()
		local = Rect2(pg.polygon[0] + pg.offset, Vector2.ZERO)
		for v: Vector2 in pg.polygon:
			local = local.expand(v + pg.offset)
	elif ci.has_method(&"occlusion_rect"):  # (a drawing that says where it is: a Waterfall)
		local = ci.call(&"occlusion_rect")
	else:
		return Rect2()
	var r: Rect2 = Rect2(xf * local.position, Vector2.ZERO)
	r = r.expand(xf * Vector2(local.end.x, local.position.y))
	r = r.expand(xf * local.end)
	r = r.expand(xf * Vector2(local.position.x, local.end.y))
	return r


## The z a canvas item draws at: its z_index plus its parents' while relative.
static func effective_z(ci: CanvasItem) -> int:
	var z: int = 0
	var n: Node = ci
	while n is CanvasItem:
		var c: CanvasItem = n
		z += c.z_index
		if not c.z_as_relative:
			break
		n = n.get_parent()
	return z


static func bitmap_for(tex: Texture2D) -> BitMap:
	if _bitmaps.has(tex):
		return _bitmaps[tex]
	var bm: BitMap = null
	var img: Image = tex.get_image()
	if img != null:
		if img.is_compressed():
			img.decompress()
		bm = BitMap.new()
		bm.create_from_image_alpha(img, ALPHA_MIN)
	_bitmaps[tex] = bm
	return bm


func _draw_debug() -> void:
	for o: Occluder in Occluder.all:
		for sh: Dictionary in o.shapes:
			if not sh.on:
				continue
			var col: Color = Color(1.0, 0.8, 0.2, 0.9) if o.amount_for_player > 0.0 else Color(0.5, 0.8, 1.0, 0.7)
			_debug.draw_rect(sh.bounds, col, false, 1.5)
			_debug.draw_string(ThemeDB.fallback_font, (sh.bounds as Rect2).position + Vector2(4, 14),
				"%s %s" % [Occluder.Mode.keys()[o.mode], o.get_parent().name], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)
	for c: Occludable in Occludable.all:
		if c.rect.size == Vector2.ZERO:
			continue
		var col: Color = Color(1.0, 0.2, 0.2).lerp(Color(0.3, 1.0, 0.4), 1.0 - c.amount)
		_debug.draw_rect(c.rect, col, false, 2.0)
