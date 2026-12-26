extends GdUnitTestSuite
## Solids.bake fills its grid row by row; it has to agree with testing each cell's middle.
## (Not right on an edge: there it can go either way.)


func test_the_grid_matches_the_shapes() -> void:
	var size: Vector2 = Vector2(400, 300)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	for n: int in 20:
		var s: Solids = Solids.new()
		for k: int in 3:
			var at: Vector2 = Vector2(rng.randf_range(-20, 420), rng.randf_range(-20, 320))
			var poly: PackedVector2Array = []
			for i: int in 11:
				poly.append(at + Vector2.from_angle(TAU * i / 11.0) * rng.randf_range(20.0, 130.0))
			s.add(poly)
		s.bake(size)
		var wrong: int = 0
		for y: int in int(size.y / Solids.CELL):
			for x: int in int(size.x / Solids.CELL):
				var p: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5)) * Solids.CELL
				if s.has_point_fast(p) != s.has_point(p) and s.nearest_edge(p, 0.05).is_empty():
					wrong += 1
		assert_int(wrong).is_equal(0)
