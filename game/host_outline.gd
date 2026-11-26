@tool
class_name HostOutline
extends RefCounted
## A node's silhouette as polygons, for effects that emit from it (EffectLayer.From.OUTLINE):
##   1. a Polygon2D child named "Outline" (hand-drawn; wins, for rigs where tracing is too much),
##   2. else every visible Sprite2D in it (itself and its descendants: a rig's parts), traced from
##      the texture's opaque pixels, grown a little, simplified and merged where they overlap,
##   3. else its own `outline()` (an Enemy without a rig: a circle of its radius),
##   4. else nothing (the emitter falls back to a circle of `from_radius`).
## Traced in the host's space at the moment it's asked (a rig's pose then); each texture is traced
## once and cached.
##   var polys: Array[PackedVector2Array] = HostOutline.of(enemy)

## Pixels of the texture with at least this alpha count as the sprite.
const ALPHA_MIN: float = 0.1
## Grown by this many texture pixels (the wisps start just off the edge) and simplified to within
## SIMPLIFY pixels.
const GROW: int = 2
const SIMPLIFY: float = 1.5
## Textures bigger than this (either side) are traced at this size and scaled back (an NPC
## painted at 2000 px would otherwise take a while; the outline doesn't need that detail).
const TRACE_MAX: int = 256

static var _traced: Dictionary = {}  ## "<texture id>|<rect>" → Array[PackedVector2Array] (texture px)


static func of(host: Node2D) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if host == null:
		return out
	var drawn: Node = host.get_node_or_null(^"Outline")
	if drawn is Polygon2D:
		var pg: Polygon2D = drawn
		var to_host: Transform2D = host.global_transform.affine_inverse() * pg.global_transform
		out.append(to_host * pg.polygon)
		return out
	var sprites: Array[Sprite2D] = []
	_sprites_in(host, sprites)
	var inv: Transform2D = host.global_transform.affine_inverse()
	for s: Sprite2D in sprites:
		for poly: PackedVector2Array in sprite_polygons(s):
			out.append(inv * s.global_transform * poly)
	if not out.is_empty():
		return merge(out)
	if host.has_method(&"outline"):
		out.assign(host.call(&"outline"))
	return out


static func _sprites_in(n: Node, into: Array[Sprite2D]) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is Sprite2D and (n as Sprite2D).texture != null:
		into.append(n)
	for c: Node in n.get_children():
		_sprites_in(c, into)


## A sprite's traced outline in its own space (its centring, offset, frame and flips applied).
static func sprite_polygons(s: Sprite2D) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var src: Rect2i = _source_rect(s)
	var rect: Rect2 = s.get_rect()
	if src.size.x <= 0 or src.size.y <= 0:
		return out
	var k: Vector2 = rect.size / Vector2(src.size)
	for poly: PackedVector2Array in texture_polygons(s.texture, src):
		var p: PackedVector2Array = []
		for v: Vector2 in poly:
			var x: float = rect.end.x - v.x * k.x if s.flip_h else rect.position.x + v.x * k.x
			var y: float = rect.end.y - v.y * k.y if s.flip_v else rect.position.y + v.y * k.y
			p.append(Vector2(x, y))
		out.append(p)
	return out


static func _source_rect(s: Sprite2D) -> Rect2i:
	var full: Vector2i = Vector2i(s.texture.get_size())
	var r: Rect2i = Rect2i(Vector2i.ZERO, full)
	if s.region_enabled:
		r = Rect2i(s.region_rect)
	var cell: Vector2i = Vector2i(r.size.x / maxi(1, s.hframes), r.size.y / maxi(1, s.vframes))
	var fc: Vector2i = Vector2i(s.frame % maxi(1, s.hframes), s.frame / maxi(1, s.hframes))
	return Rect2i(r.position + cell * fc, cell)


## The opaque area of `src` in the texture (all of it if src is empty), in px from src's corner.
static func texture_polygons(tex: Texture2D, src: Rect2i = Rect2i()) -> Array[PackedVector2Array]:
	var key: String = "%d|%s" % [tex.get_instance_id(), src]
	if _traced.has(key):
		return _traced[key]
	var out: Array[PackedVector2Array] = []
	var img: Image = tex.get_image()
	if img != null:
		if img.is_compressed():
			img.decompress()  # (get_image gives a copy)
		if src.size != Vector2i.ZERO:
			img = img.get_region(src)
		var k: float = minf(1.0, float(TRACE_MAX) / maxi(img.get_width(), img.get_height()))
		if k < 1.0:
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			img.resize(maxi(1, roundi(img.get_width() * k)), maxi(1, roundi(img.get_height() * k)), Image.INTERPOLATE_BILINEAR)
		for poly: PackedVector2Array in trace(img, GROW, SIMPLIFY):
			out.append(Transform2D.IDENTITY.scaled(Vector2.ONE / k) * poly if k < 1.0 else poly)
	_traced[key] = out
	return out


## An image's opaque area (alpha at least `alpha`) as polygons (px), grown by `grow` and simplified
## to `epsilon`. Padded first, so a sprite reaching its texture's edge still grows past it.
## (TerrainPiece.trace uses it too.)
static func trace(img: Image, grow: int = GROW, epsilon: float = SIMPLIFY, alpha: float = ALPHA_MIN) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if img == null or img.get_width() == 0 or img.get_height() == 0:
		return out
	var pad: int = grow + 1
	var src: Image = img.duplicate() as Image
	if src.is_compressed():
		src.decompress()
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)
	var big: Image = Image.create(src.get_width() + pad * 2, src.get_height() + pad * 2, false, Image.FORMAT_RGBA8)
	big.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(pad, pad))
	var bm: BitMap = BitMap.new()
	bm.create_from_image_alpha(big, alpha)
	if grow > 0:
		bm.grow_mask(grow, Rect2i(Vector2i.ZERO, bm.get_size()))
	for poly: PackedVector2Array in bm.opaque_to_polygons(Rect2i(Vector2i.ZERO, bm.get_size()), epsilon):
		if poly.size() < 3:
			continue
		var p: PackedVector2Array = []
		for v: Vector2 in poly:
			p.append(v - Vector2(pad, pad))
		out.append(p)
	return out


## Overlapping polygons joined into one (so a rig's parts give one silhouette, not edges inside
## each other). Holes are dropped.
static func merge(polys: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for poly: PackedVector2Array in polys:
		var cur: PackedVector2Array = poly
		var i: int = 0
		while i < out.size():
			var m: Array[PackedVector2Array] = Geometry2D.merge_polygons(out[i], cur)
			var outer: Array[PackedVector2Array] = []
			for q: PackedVector2Array in m:
				if not Geometry2D.is_polygon_clockwise(q) or m.size() == 1:
					outer.append(q)
			if outer.size() == 1:  # they touched: one shape now, compared again with the rest
				cur = outer[0]
				out.remove_at(i)
				i = 0
				continue
			i += 1
		out.append(cur)
	return out


## A circle of `radius` (an outline for drawn things with no sprite).
static func circle(radius: float, points: int = 20) -> PackedVector2Array:
	var p: PackedVector2Array = []
	for i: int in points:
		p.append(Vector2.from_angle(TAU * i / points) * radius)
	return p
