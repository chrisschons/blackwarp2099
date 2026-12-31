@tool
class_name InkTendril
extends Node2D
## One ink tendril (plans/planet-core.md PC6): a sprawling path from `start` loosely toward
## `target`, shapes stacked along it (each drawn over the last), faded before the plane, a
## warp tear at the end. The maths are static (tested); the drawing is one ArrayMesh, rebuilt
## when anything changes. Every vertex carries its shape's u in UV.x (for PC7's parallax and PC9's
## sway and pulse, done in a shader so the mesh needn't be rebuilt each frame).

const HARMONICS: int = 5  # harmonics 2–6
const SHADER: Shader = preload("res://fx/ink_tendril.gdshader")
const BLOB_SHADER: Shader = preload("res://fx/ink_blob.gdshader")

@export var def: InkTendrilDef:
	set(v):
		if def != null and def.changed.is_connected(_queue_build):
			def.changed.disconnect(_queue_build)
		def = v
		if def != null:
			def.changed.connect(_queue_build)
		_queue_build()
@export var seed: int = 4:
	set(v):
		seed = v
		_queue_build()
@export_tool_button("Reroll", "RandomNumberGenerator") var reroll_button: Callable = func() -> void: seed = randi() % 100000
## Where it starts and what it heads for (loosely), local px.
@export var start: Vector2 = Vector2(180, 690):
	set(v):
		start = v
		_queue_build()
@export var target: Vector2 = Vector2(1750, 140):
	set(v):
		target = v
		_queue_build()
## The frame (the bench's): soft walls top and bottom, and it stops well past the edges. Zero: none.
@export var frame: Vector2 = Vector2(1440, 810):
	set(v):
		frame = v
		_queue_build()
## The target look: white outlines.
@export var white_lines: bool = true:
	set(v):
		white_lines = v
		_queue_build()

var _mesh: ArrayMesh  ## the shapes before the blob (all of them with no blob)
var _front: Node2D  ## the shapes from the blob on, drawn after it
var _blob: Node2D
var _queued: bool = false
var shape_count: int = 0
var vertex_count: int = 0
var build_usec: int = 0


func _ready() -> void:
	_build()


func _queue_build() -> void:
	if _queued or not is_inside_tree():
		return
	_queued = true
	_build.call_deferred()


func _build() -> void:
	_queued = false
	var t0: int = Time.get_ticks_usec()
	_mesh = null
	shape_count = 0
	vertex_count = 0
	if def != null:
		var walls: Rect2 = Rect2(Vector2.ZERO, frame) if frame != Vector2.ZERO else Rect2()
		var s: Dictionary = make(seed, def, start, target, walls)
		_ensure_material()
		_set_parts(s)
		shape_count = (s.u as PackedFloat32Array).size()
		if _mesh.get_surface_count() > 0:
			vertex_count = _mesh.surface_get_array_len(0)
	build_usec = Time.get_ticks_usec() - t0
	queue_redraw()


## The back mesh here, then the blob (at the plane shape) and the front mesh over it, as children.
func _set_parts(s: Dictionary) -> void:
	for n: Node2D in [_blob, _front]:
		if n != null:
			n.queue_free()
	_blob = null
	_front = null
	var at: int = s.get("blob_at", -1)
	if at < 0:
		_mesh = mesh_of(s, def, white_lines)
		return
	_mesh = mesh_of(s, def, white_lines, 0, at)
	_blob = blob_drawer(def, s.blob_spec, white_lines)
	_blob.position = (s.pos as PackedVector2Array)[at]
	add_child(_blob, false, INTERNAL_MODE_BACK)
	var front_mesh: ArrayMesh = mesh_of(s, def, white_lines, at)
	_front = Node2D.new()
	_front.name = "Front"
	_front.use_parent_material = true
	_front.draw.connect(func() -> void:
		if front_mesh.get_surface_count() > 0:
			_front.draw_mesh(front_mesh, null))
	add_child(_front, false, INTERNAL_MODE_BACK)


func _draw() -> void:
	if _mesh != null:
		draw_mesh(_mesh, null)


## Its material (the tear; the shader's motion stays at rest here).
func _ensure_material() -> void:
	if def == null:
		return
	var mat: ShaderMaterial = material as ShaderMaterial
	if mat == null or mat.shader != SHADER:
		mat = material_for(def)
		material = mat
	else:
		set_look(mat, def)
	mat.set_shader_parameter(&"root_fade", 0.0)  # (only the core's start hides behind the globe)


# ---------------- the path ----------------

## The path: grown in def.step px steps from `from` toward `to` (loosely): calm runs with a little
## drift, broken by bursts (curl, zigzag, hook), likelier further along; then smoothed. `walls`
## (non-empty: the bench) keeps it off the top and bottom and stops it well past the edges.
static func sprawl(rng: RandomNumberGenerator, def: InkTendrilDef, from: Vector2, to: Vector2,
		walls: Rect2 = Rect2()) -> PackedVector2Array:
	var p: Vector2 = from
	var h: float = (to - p).angle() + rng.randf_range(-def.start_spread, def.start_spread)
	var pts: PackedVector2Array = PackedVector2Array([p])
	var burst: Dictionary = {}
	var drift: float = 0.0
	var length: float = 0.0
	var has_walls: bool = walls.size != Vector2.ZERO
	while length < def.max_length:
		var u: float = length / def.max_length
		if burst.is_empty():
			drift = drift * def.drift_keep + rng.randfn(0.0, def.drift_noise)
			h += drift + angle_difference(h, (to - p).angle()) * def.steer
			if has_walls and p.x < walls.end.x - 100.0:
				var m: float = maxf(def.wall_margin, 1.0)
				if p.y < walls.position.y + m:
					h += angle_difference(h, PI / 2.0 * 0.3) * 0.06 * (1.0 - (p.y - walls.position.y) / m)
				elif p.y > walls.end.y - m:
					h += angle_difference(h, -PI / 2.0 * 0.3) * 0.06 * ((p.y - (walls.end.y - m)) / m)
			if rng.randf() < def.burst_chance.x + def.burst_chance.y * u:
				burst = new_burst(rng, def)
		else:
			burst.i = int(burst.i) + 1
			h += burst_turn(burst)
			if int(burst.i) >= int(burst.n):
				burst = {}
		p += Vector2.from_angle(h) * def.step
		length += def.step
		pts.append(p)
		if has_walls and (p.x > walls.end.x + 260.0 or p.y < walls.position.y - 400.0 or p.y > walls.end.y + 400.0):
			break
	return rounded(smoothed(pts, def.smooth_passes), def.path_smooth / maxf(def.step, 0.01))


## A new burst: { kind (0 curl, 1 zigzag, 2 hook), n steps, i, side, rate, flip }.
static func new_burst(rng: RandomNumberGenerator, def: InkTendrilDef) -> Dictionary:
	var pick: float = rng.randf() * (def.curl_weight + 2.0)
	var kind: int = 0 if pick < def.curl_weight else (1 if pick < def.curl_weight + 1.0 else 2)
	return { "kind": kind, "n": rng.randi_range(def.burst_steps.x, def.burst_steps.y), "i": 0,
		"side": -1.0 if rng.randf() < 0.5 else 1.0, "rate": rng.randf_range(def.burst_rate.x, def.burst_rate.y),
		"flip": rng.randi_range(def.zigzag_flip.x, def.zigzag_flip.y) }


## A burst's turn at its step i (1..n; the zigzag flips its side every `flip` steps). 0 outside.
static func burst_turn(b: Dictionary) -> float:
	var i: int = b.i
	var n: int = b.n
	if i <= 0 or i > n:
		return 0.0
	var rate: float = b.rate
	match int(b.kind):
		0:
			return float(b.side) * rate * sin(PI * i / n) * 1.6
		1:
			if i % int(b.flip) == 0:
				b.side = -float(b.side)
			return float(b.side) * rate * 0.9
		_:
			return float(b.side) * rate * 2.2 * maxf(0.0, 1.0 - i / (n * 0.4))


## `passes` of a [1, 2, 1] / 4 average (the ends stay put).
static func smoothed(pts: PackedVector2Array, passes: int) -> PackedVector2Array:
	var a: PackedVector2Array = pts
	for _k: int in passes:
		if a.size() < 3:
			break
		var b: PackedVector2Array = a.duplicate()
		for i: int in range(1, a.size() - 1):
			b[i] = (a[i - 1] + a[i] * 2.0 + a[i + 1]) * 0.25
		a = b
	return a


## The path rounded off over about `spread` points (a Gaussian's sigma, as three running averages,
## so a wide one costs no more). Near the ends the window narrows, so they stay put.
static func rounded(pts: PackedVector2Array, spread: float) -> PackedVector2Array:
	var w: int = roundi(spread)  # (three averages of 2w + 1 points: sigma ≈ w)
	var n: int = pts.size()
	if w < 1 or n < 3:
		return pts
	var a: PackedVector2Array = pts
	for _k: int in 3:
		# (summed from the first point, to keep the sums small)
		var sum: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
		sum.resize(n + 1)
		for i: int in n:
			sum[i + 1] = sum[i] + (a[i] - pts[0])
		var b: PackedVector2Array = a.duplicate()
		for i: int in range(1, n - 1):
			var h: int = mini(w, mini(i, n - 1 - i))
			b[i] = pts[0] + (sum[i + h + 1] - sum[i - h]) / float(2 * h + 1)
		a = b
	return a


# ---------------- the shapes ----------------

## Where the shapes go: every spacing_first px, easing to spacing_rest over spacing_ease. Returns
## [positions, u (share of the length)].
static func place(pts: PackedVector2Array, def: InkTendrilDef) -> Array:
	var cum: PackedFloat32Array = PackedFloat32Array([0.0])
	for i: int in range(1, pts.size()):
		cum.append(cum[i - 1] + pts[i - 1].distance_to(pts[i]))
	var total: float = cum[cum.size() - 1]
	var pos: PackedVector2Array = PackedVector2Array()
	var us: PackedFloat32Array = PackedFloat32Array()
	if pts.size() < 2 or total <= 0.0:
		return [pos, us]
	var s: float = 0.0
	var j: int = 0
	while s <= total:
		while j < cum.size() - 2 and cum[j + 1] < s:
			j += 1
		var f: float = (s - cum[j]) / maxf(cum[j + 1] - cum[j], 1e-6)
		pos.append(pts[j].lerp(pts[j + 1], f))
		var u: float = s / total
		us.append(u)
		s += spacing_at(u, def)
	return [pos, us]


static func spacing_at(u: float, def: InkTendrilDef) -> float:
	return lerpf(def.spacing_first, def.spacing_rest, smoothstep(def.spacing_ease.x, def.spacing_ease.y, u))


## How much the outline deforms at u: 0 before deform_from, 1 at the end.
static func deform_at(u: float, def: InkTendrilDef) -> float:
	return pow(maxf((u - def.deform_from) / maxf(1.0 - def.deform_from, 1e-4), 0.0), def.deform_power)


## The radius at u with wobble noise `wob` (−1..1).
static func radius_at(u: float, wob: float, def: InkTendrilDef) -> float:
	var base: float
	if u < def.plane:
		base = lerpf(def.radius_start, def.radius_plane, u / maxf(def.plane, 1e-4))
	else:
		base = lerpf(def.radius_plane, def.radius_end, (u - def.plane) / maxf(1.0 - def.plane, 1e-4))
	base += def.grow * deform_at(u, def)
	return base * (1.0 + def.wobble * (1.0 - smoothstep(def.wobble_settle, 1.0, u)) * wob)


## Smooth value noise over `table` at v (wraps).
static func noise_at(table: PackedFloat32Array, v: float) -> float:
	var i0: int = floori(v)
	var f: float = v - i0
	f = f * f * (3.0 - 2.0 * f)
	var n: int = table.size()
	return lerpf(table[posmod(i0, n)], table[posmod(i0 + 1, n)], f)


## One tendril from a seed: { path, pos, u, r, coef (HARMONICS × 2 per shape, already × deform) }.
static func make(seed: int, def: InkTendrilDef, from: Vector2, to: Vector2, walls: Rect2 = Rect2()) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	var path: PackedVector2Array = sprawl(rng, def, from, to, walls)
	var pl: Array = place(path, def)
	var pos: PackedVector2Array = pl[0]
	var us: PackedFloat32Array = pl[1]
	var table: PackedFloat32Array = PackedFloat32Array()
	for _k: int in 256:
		table.append(rng.randf_range(-1.0, 1.0))
	var walk: PackedFloat32Array = PackedFloat32Array()
	walk.resize(HARMONICS * 2)
	var rs: PackedFloat32Array = PackedFloat32Array()
	var coef: PackedFloat32Array = PackedFloat32Array()
	for i: int in us.size():
		var u: float = us[i]
		if u >= def.deform_from:
			for k: int in HARMONICS:
				var st: float = def.harmonic_steps[k] if k < def.harmonic_steps.size() else 0.0
				walk[k * 2] = walk[k * 2] * def.damp + rng.randfn(0.0, st)
				walk[k * 2 + 1] = walk[k * 2 + 1] * def.damp + rng.randfn(0.0, st)
		var env: float = deform_at(u, def)
		rs.append(radius_at(u, noise_at(table, u * def.wobble_scale / def.wobble_period), def))
		for k: int in HARMONICS * 2:
			coef.append(walk[k] * env * def.deform_amount)
	var sc: Dictionary = scatter(seed, pos, us, def)
	var out: Dictionary = { "path": path, "pos": sc.pos, "u": us, "r": rs, "coef": coef, "skip": sc.skip,
		"rot": sc.rot, "squash": sc.squash }
	if def.blob and us.size() > 0:
		var half: int = plane_index(us, def.plane)
		out.blob_at = half
		out.blob_spec = blob_spec(seed, rs[half] * def.blob_size)
	return out


## The last stretch's scatter (its own random numbers, so the rest of the tendril stays as it was):
## { pos (some slid along the path), skip (dropped), rot, squash } per shape. See InkTendrilDef's End.
static func scatter(seed: int, pos: PackedVector2Array, us: PackedFloat32Array, def: InkTendrilDef) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([seed, "scatter"])
	var m: int = us.size()
	var moved: PackedVector2Array = pos.duplicate()
	var skip: PackedByteArray = PackedByteArray()
	skip.resize(m)
	var rot: PackedFloat32Array = PackedFloat32Array()
	rot.resize(m)
	var squash: PackedFloat32Array = PackedFloat32Array()
	squash.resize(m)
	for i: int in m:
		if us[i] < def.scatter_from or i == m - 1 or i == 0:
			continue
		var t: float = (us[i] - def.scatter_from) / maxf(1.0 - def.scatter_from, 1e-4)
		skip[i] = 1 if rng.randf() < def.scatter_skip * t else 0
		var along: Vector2 = (pos[mini(i + 1, m - 1)] - pos[i - 1]).normalized()
		moved[i] = pos[i] + along * rng.randf_range(-1.0, 1.0) * def.scatter_gap * t * spacing_at(us[i], def)
		rot[i] = rng.randf() * TAU
		squash[i] = rng.randf() * def.scatter_squash * t
	return { "pos": moved, "skip": skip, "rot": rot, "squash": squash }


## The first shape at or past the plane.
static func plane_index(us: PackedFloat32Array, plane: float) -> int:
	for i: int in us.size():
		if us[i] >= plane:
			return i
	return us.size() - 1


# ---------------- the metablob (PC6b) ----------------

## The metablob's balls for a shape of radius r, from the tendril's seed: (angle, distance, radius,
## phase) each, the first on the shape (1.5 r), then 5 of 0.6–1.0 r spread evenly round it (± 0.4
## rad), 1.6–2.4 r out. fx/ink_blob.gdshader drifts them round from there.
static func blob_spec(seed: int, r: float, salt: String = "blob") -> Array[Vector4]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([seed, salt])
	var out: Array[Vector4] = [Vector4(0.0, 0.0, r * 1.5, 0.0)]
	var a0: float = rng.randf() * TAU
	for k: int in 5:
		var a: float = a0 + k * TAU / 5.0 + rng.randf_range(-0.4, 0.4)
		out.append(Vector4(a, r * rng.randf_range(1.6, 2.4), r * rng.randf_range(0.6, 1.0), 0.0))
	for k: int in out.size():
		out[k].w = rng.randf() * TAU
	return out


## The balls (x, y, radius) at rest round `c` (blob_spec's, unmoved).
static func blob_balls(seed: int, c: Vector2, r: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for b: Vector4 in blob_spec(seed, r):
		var p: Vector2 = c + Vector2.from_angle(b.x) * b.y
		out.append(Vector3(p.x, p.y, b.z))
	return out


## How far from its middle the blob can reach as it moves (half its quad's side).
static func blob_extent(spec: Array[Vector4], motion: float) -> float:
	var e: float = 0.0
	for b: Vector4 in spec:
		e = maxf(e, b.y * (1.0 + motion) + b.z * (1.0 + motion) * 2.0)
	return e


## The material that draws a tendril's animated blob (fx/ink_blob.gdshader).
static func blob_material(def: InkTendrilDef, spec: Array[Vector4], white: bool, fill: Color = Color(0, 0, 0, 0),
		line_width: float = -1.0) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = BLOB_SHADER
	var packed: PackedVector4Array = PackedVector4Array()
	for b: Vector4 in spec:
		packed.append(b)
	packed.resize(6)
	mat.set_shader_parameter(&"balls", packed)
	mat.set_shader_parameter(&"speed", def.blob_speed)
	mat.set_shader_parameter(&"motion", def.blob_motion)
	mat.set_shader_parameter(&"fill", def.blob_color if fill.a <= 0.0 else fill)
	mat.set_shader_parameter(&"line", def.line_white if white else def.line)
	mat.set_shader_parameter(&"line_width", def.blob_line if line_width < 0.0 else line_width)
	mat.set_shader_parameter(&"hit_color", def.hit_color)
	return mat


## A node that draws a blob (spec, at its own origin) with blob_material (fill / line_width: the
## def's blob_color / blob_line when not given).
static func blob_drawer(def: InkTendrilDef, spec: Array[Vector4], white: bool, fill: Color = Color(0, 0, 0, 0),
		line_width: float = -1.0) -> Node2D:
	var n: Node2D = Node2D.new()
	n.name = "Blob"
	n.material = blob_material(def, spec, white, fill, line_width)
	var e: float = blob_extent(spec, def.blob_motion)
	n.draw.connect(func() -> void: n.draw_rect(Rect2(-e, -e, e * 2.0, e * 2.0), Color.WHITE))
	return n


## The metaball field at p: Σ rᵢ² / dᵢ² (the edge is at 1).
static func blob_field(balls: Array[Vector3], p: Vector2) -> float:
	var f: float = 0.0
	for b: Vector3 in balls:
		f += b.z * b.z / maxf(p.distance_squared_to(Vector2(b.x, b.y)), 1e-4)
	return f


## The field's edge (1) as closed outlines (marching squares on a grid a tenth of the middle ball's
## radius fine, the crossings placed linearly): one per island.
static func blob_contour(balls: Array[Vector3]) -> Array[PackedVector2Array]:
	var box: Rect2 = Rect2(Vector2(balls[0].x, balls[0].y), Vector2.ZERO)
	for b: Vector3 in balls:
		box = box.merge(Rect2(b.x - b.z * 2.0, b.y - b.z * 2.0, b.z * 4.0, b.z * 4.0))
	var cell: float = maxf(balls[0].z / 10.0, 1.0)
	var nx: int = int(ceil(box.size.x / cell)) + 1
	var ny: int = int(ceil(box.size.y / cell)) + 1
	var f: PackedFloat32Array = PackedFloat32Array()
	f.resize(nx * ny)
	for y: int in ny:
		for x: int in nx:
			f[y * nx + x] = blob_field(balls, box.position + Vector2(x, y) * cell) - 1.0
	# (edges keyed by their grid edge: a segment from one crossing to the next, chained into loops)
	var next: Dictionary = {}
	var at: Dictionary = {}
	for y: int in ny - 1:
		for x: int in nx - 1:
			var v: Array[float] = [f[y * nx + x], f[y * nx + x + 1], f[(y + 1) * nx + x + 1], f[(y + 1) * nx + x]]
			var corner: Array[Vector2i] = [Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x + 1, y + 1), Vector2i(x, y + 1)]
			var cut: Array = []  # [edge key, point] round the cell, where the sign changes
			for e: int in 4:
				var a: float = v[e]
				var b: float = v[(e + 1) % 4]
				if (a > 0.0) != (b > 0.0):
					var ca: Vector2i = corner[e]
					var cb: Vector2i = corner[(e + 1) % 4]
					var key: Vector4i = Vector4i(mini(ca.x, cb.x), mini(ca.y, cb.y), maxi(ca.x, cb.x), maxi(ca.y, cb.y))
					var t: float = a / (a - b)
					cut.append([key, box.position + (Vector2(ca) + Vector2(cb - ca) * t) * cell])
			# (pair them so the inside stays on one side: going round the cell, each cut that leaves
			# the inside joins the next that enters it)
			var n: int = cut.size()
			if n == 2 or n == 4:
				var outs: Array[bool] = []
				for e: int in 4:
					if (v[e] > 0.0) != (v[(e + 1) % 4] > 0.0):
						outs.append(v[e] > 0.0)  # leaving the inside here
				for j: int in n:
					if outs[j]:
						continue
					# (an entering cut joins the next leaving one round the cell)
					var o: int = (j + 1) % n
					while not outs[o]:
						o = (o + 1) % n
					next[cut[j][0]] = cut[o][0]
					at[cut[j][0]] = cut[j][1]
					at[cut[o][0]] = cut[o][1]
	var loops: Array[PackedVector2Array] = []
	var seen: Dictionary = {}
	for k0: Variant in next.keys():
		if seen.has(k0):
			continue
		var loop: PackedVector2Array = PackedVector2Array()
		var k1: Variant = k0
		while k1 != null and not seen.has(k1):
			seen[k1] = true
			loop.append(at[k1])
			k1 = next.get(k1)
		if loop.size() >= 3:
			loops.append(loop)
	return loops


## A shape's outline: `n` points round `c` at radius r × (1 + Σ a cos kθ + b sin kθ), k 2–6, never
## under min_scale × r. `coef` from offset `o` in the packed array.
static func outline(c: Vector2, r: float, coef: PackedFloat32Array, o: int, n: int, min_scale: float,
		rot: float = 0.0, squash: float = 0.0) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	out.resize(n)
	for j: int in n:
		var th: float = TAU * j / n
		var m: float = 1.0
		for k: int in HARMONICS:
			var hk: float = (k + 2) * th
			m += coef[o + k * 2] * cos(hk) + coef[o + k * 2 + 1] * sin(hk)
		var q: Vector2 = Vector2.from_angle(th) * r * maxf(m, min_scale)
		out[j] = c + (Vector2(q.x * (1.0 + squash), q.y * (1.0 - squash)).rotated(rot) if squash > 0.0 or rot != 0.0 else q)
	return out


## How many points round a shape of radius r (fewer while it's still a circle).
static func points_for(r: float, round_shape: bool, def: InkTendrilDef) -> int:
	var k: float = def.points_per_px * (def.circle_points if round_shape else 1.0)
	return clampi(int(r * k), def.points.x, def.points.y)


# ---------------- drawing ----------------

## The tendril (shapes from..to − 1; to −1: the end) as one mesh, shapes in order (each over the
## last): per shape an outline fan (the outline grown by half the line width) then the fill fan
## (shrunk by half). Per vertex: UV (the shape's u, 0 at its middle → 1 at its edge) and CUSTOM0
## (its middle x, y, u, tear: 0 none → 1 the full tear; the core's shader moves and swells by it).
## `bg`: the colour faded toward before the plane (alpha 0: def.background).
static func mesh_of(s: Dictionary, def: InkTendrilDef, white: bool, from: int = 0, to: int = -1,
		bg: Color = Color(0, 0, 0, 0)) -> ArrayMesh:
	var pos: PackedVector2Array = s.pos
	var us: PackedFloat32Array = s.u
	var rs: PackedFloat32Array = s.r
	var coef: PackedFloat32Array = s.coef
	var m: int = us.size()
	var stop: int = m if to < 0 else mini(to, m)
	var tears: PackedFloat32Array = tear_levels(m, def)
	var skips: PackedByteArray = s.get("skip", PackedByteArray())
	var rots: PackedFloat32Array = s.get("rot", PackedFloat32Array())
	var squashes: PackedFloat32Array = s.get("squash", PackedFloat32Array())
	var custom: PackedFloat32Array = PackedFloat32Array()
	var verts: PackedVector2Array = PackedVector2Array()
	var cols: PackedColorArray = PackedColorArray()
	var uvs: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	var line_c: Color = def.line_white if white else def.line
	var back: Color = def.background if bg.a <= 0.0 else Color(bg, 1.0)
	var faded_fill: Color = def.fill.lerp(back, def.plane_fade)
	var faded_line: Color = line_c.lerp(back, def.plane_fade)
	for i: int in range(maxi(from, 0), stop):
		var last: bool = i == m - 1
		var before: bool = us[i] < def.plane
		var fc: Color = def.fill if tears[i] > 0.0 or not before else faded_fill
		var lc: Color = faded_line if before else line_c
		var lw: float = (def.cap_line if last else def.line_width) * 0.5
		var round_shape: bool = us[i] < def.deform_from
		var n: int = points_for(rs[i] + lw, round_shape, def)
		if skips.size() > i and skips[i] != 0:
			continue
		var ring: PackedVector2Array = outline(pos[i], rs[i], coef, i * HARMONICS * 2, n, def.min_scale,
			rots[i] if rots.size() > i else 0.0, squashes[i] if squashes.size() > i else 0.0)
		for pass_i: int in 2:
			var grow_by: float = lw if pass_i == 0 else -lw
			var col: Color = lc if pass_i == 0 else fc
			if pass_i == 0 and lw <= 0.0:
				continue
			var base: int = verts.size()
			var tv: float = tears[i] if pass_i == 1 else 0.0
			verts.append(pos[i])
			cols.append(col)
			uvs.append(Vector2(us[i], 0.0))
			custom.append_array([pos[i].x, pos[i].y, us[i], tv])
			for j: int in n:
				var d: Vector2 = ring[j] - pos[i]
				var l: float = d.length()
				verts.append(pos[i] + d * (maxf(l + grow_by, 0.0) / maxf(l, 1e-4)))
				cols.append(col)
				uvs.append(Vector2(us[i], 1.0))
				custom.append_array([pos[i].x, pos[i].y, us[i], tv])
			for j: int in n:
				idx.append(base)
				idx.append(base + 1 + j)
				idx.append(base + 1 + (j + 1) % n)
	var mesh: ArrayMesh = ArrayMesh.new()
	if verts.is_empty():
		return mesh
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_CUSTOM0] = custom
	arr[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


## How strong the tear is on each of `m` shapes (PC8): 1 the last, then weaker over the tear_before
## shapes before it, 0 the rest.
static func tear_levels(m: int, def: InkTendrilDef) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(m)
	if not def.show_tear:
		return out
	for k: int in mini(def.tear_before + 1, m):
		out[m - 1 - k] = 1.0 - float(k) / float(def.tear_before + 1)
	return out


## The material that draws a tendril's tear (and, in the core, moves it): fx/ink_tendril.gdshader
## with the def's tear settings.
static func material_for(def: InkTendrilDef) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	set_look(mat, def)
	return mat


static func set_look(mat: ShaderMaterial, def: InkTendrilDef) -> void:
	mat.set_shader_parameter(&"plane", def.plane)
	mat.set_shader_parameter(&"front_parallax", def.front_parallax)
	mat.set_shader_parameter(&"root_fade", def.root_fade)
	mat.set_shader_parameter(&"fade_dot", def.fade_dot)
	mat.set_shader_parameter(&"fade_world", def.fade_world)
	mat.set_shader_parameter(&"break_speed", def.break_speed)
	mat.set_shader_parameter(&"break_time", def.break_time)
	mat.set_shader_parameter(&"tear_window", def.tear_window)
	mat.set_shader_parameter(&"tear_band", def.tear_band)
	mat.set_shader_parameter(&"tear_dot", def.tear_dot)
	mat.set_shader_parameter(&"tear_crawl", def.tear_crawl)
	mat.set_shader_parameter(&"fog_a", def.tear_fog_a)
	mat.set_shader_parameter(&"fog_b", def.tear_fog_b)
	mat.set_shader_parameter(&"sway_hold", def.sway_hold)
	mat.set_shader_parameter(&"swell_ease", def.swell_ease)
	mat.set_shader_parameter(&"heat_front", def.heat_front)
	mat.set_shader_parameter(&"heat_behind", def.heat_behind)


## The pulse's settings on a tendril's material (PC9); null: still.
static func set_pulse(mat: ShaderMaterial, pulse: PulseDef) -> void:
	mat.set_shader_parameter(&"sway", pulse.sway if pulse != null else 0.0)
	mat.set_shader_parameter(&"swell", pulse.swell if pulse != null else 0.0)
	mat.set_shader_parameter(&"pulse_color", pulse.color if pulse != null else 0.0)
	mat.set_shader_parameter(&"big_shift", pulse.big_shift if pulse != null else 0.0)
	mat.set_shader_parameter(&"big_strength", pulse.big_strength if pulse != null else 0.0)
	if pulse == null:
		return
	mat.set_shader_parameter(&"sway_period", pulse.sway_period)
	mat.set_shader_parameter(&"pulse_speed", pulse.pulse_speed)
	mat.set_shader_parameter(&"pulse_spacing", pulse.pulse_spacing)
	mat.set_shader_parameter(&"sharpness", pulse.sharpness)
	mat.set_shader_parameter(&"hot", pulse.hot)
	mat.set_shader_parameter(&"max_crossing_swell", pulse.max_crossing_swell)
	mat.set_shader_parameter(&"big_speed", pulse.big_speed)
	mat.set_shader_parameter(&"big_width", pulse.big_width)
	mat.set_shader_parameter(&"big_ease", pulse.big_ease)
