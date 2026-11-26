class_name Occlusion
extends Node
## Which characters are hidden behind front art (plans/occlusion.md OC1). Owned by Combat (made if
## the area has none). Each physics step, in screen space: every Occludable's rect against every
## on-screen Occluder's targets drawn above it; covered when one of a 3 × 3 grid of points in the
## overlap is opaque in the target's texture. Each character's `amount` eases toward covered
## (Tune.occlude_ease); each occluder's `amount_for_player` toward "a player is behind it" (the fade
## and, later, the halftone follow that). F1 (the debug readout) also shows the quads and rects.

## Draw the occluders' quads and the characters' rects (red while covered). Follows F1.
static var show_debug: bool = false
## Alpha of each texture (alpha over ALPHA_MIN counts), built once per texture that has an occluder.
static var _bitmaps: Dictionary = {}
const ALPHA_MIN: float = 0.5

var _debug_layer: CanvasLayer
var _debug: Node2D


func _ready() -> void:
	_debug_layer = CanvasLayer.new()
	_debug_layer.layer = 6
	add_child(_debug_layer)
	_debug = Node2D.new()
	_debug.draw.connect(_draw_debug)
	_debug_layer.add_child(_debug)


func _physics_process(delta: float) -> void:
	step(delta, get_viewport().get_visible_rect())
	_debug.visible = show_debug
	if show_debug:
		_debug.queue_redraw()


## One step: refresh every occluder's screen shapes and every character's rect, find what covers
## what, ease the amounts, apply fades.
func step(delta: float, view: Rect2) -> void:
	for o: Occluder in Occluder.all:
		refresh_occluder(o, view)
		o.player_behind = false
	for c: Occludable in Occludable.all:
		c.refresh()
		c.covering.clear()
		if c.rect.size != Vector2.ZERO and view.intersects(c.rect):
			for o: Occluder in Occluder.all:
				if o.on_screen and covers(o, c):
					c.covering.append(o)
		c.amount = ease_amount(c.amount, not c.covering.is_empty(), delta, Tune.occlude_ease)
		if c.kind == Occludable.Kind.PLAYER:
			for o: Occluder in c.covering:
				o.player_behind = true
	for o: Occluder in Occluder.all:
		o.amount_for_player = ease_amount(o.amount_for_player, o.player_behind, delta, Tune.occlude_ease)
		if o.mode == Occluder.Mode.FADE:
			o.apply_fade(Tune.occlude_fade_alpha)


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
		o.shapes.append({ "on": false, "xf": Transform2D.IDENTITY, "bounds": Rect2(), "bitmap": null, "src": Rect2i(), "z": 0 })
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
		if t is Sprite2D and (t as Sprite2D).texture != null:
			var s: Sprite2D = t
			sh.xf = sprite_screen_to_pixel(s)
			sh.bitmap = bitmap_for(s.texture)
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


## A drawing's bounding rect on screen (Sprite2D: its rect; Polygon2D: its points).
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
