extends RefCounted

const Geometry = preload("res://geometry.gd")
const Route = preload("res://monza_route.gd")
const WHITE := Color("#f4f4ef")
const RED := Color("#d42538")
const GREEN := Color("#008552")
const DARK := Color("#192332")
const SILVER := Color("#a8b5bc")
const STANDS := [
	[33, -1], [108, -1], [183, -1], [840, -1], [1059, 1],
	[3852, 1], [4272, -1], [4980, -1], [5697, -1],
]
const BRAKING := [[912, -1], [2109, 1], [2469, -1], [2832, -1], [3909, 1], [5073, -1]]

var high_quality := true
var _tree: ArrayMesh


# One shared, faceted tree, instanced in cullable groups along both sides.
func _tree_mesh() -> ArrayMesh:
	var g := Geometry.new()
	var up := Vector3.UP
	g.tube(Vector3.ZERO, up * 5, 0.34, 0.24, Color("#634638"), 4)
	_canopy(g, Vector3(0, 7.9, 0), 4.05, 0.0)
	if high_quality:
		for j in 3:
			var angle := j * 2.09
			var offset := Vector3(cos(angle), 0, sin(angle)) * 2.54
			var centre := offset + up * (5.34 + j * 0.92)
			g.tube(up * 2.1, centre, 0.14, 0.05, Color("#584331"), 4)
			_canopy(g, centre, 2.36, angle)
	return g.mesh()


func _canopy(g, centre: Vector3, radius: float, phase: float) -> void:
	var rim := PackedVector3Array()
	var top := PackedVector3Array()
	for i in 8:
		var radial := Vector3.RIGHT.rotated(Vector3.UP, phase + i * TAU / 8)
		var outer := radial * (0.94 + 0.13 * sin(phase + i * 5))
		rim.append(centre + radius * (outer + Vector3.UP * (-0.32 + 0.19 * cos(i * 3))))
		top.append(centre + radius * (outer * 0.76 + Vector3.UP * (0.42 + 0.14 * sin(i * 3))))
	for i in 8:
		var shade := 0.08 + 0.08 * sin(i * 5 + phase)
		g.triangle(centre - Vector3.UP * radius, rim[i], rim[i - 1], Color("#153f2c"))
		g.quad(rim[i - 1], rim[i], top[i], top[i - 1], Color("#377340").darkened(shade))
		g.triangle(centre + Vector3.UP * radius, top[i - 1], top[i], Color("#78a73a").darkened(shade))


func prepare(route: Route) -> void:
	_tree = _tree_mesh()
	if route.id == 0:
		route.braking = BRAKING
		route.stands = STANDS
	else:
		route.stands = [[36, -1], [111, -1], [route.length - 50, -1]]
		for zone in route.braking:
			if zone[0] > 400 and absf(route.curvature(roundi((zone[0] - 115) / route.step))) < 0.003:
				route.stands.append([zone[0] - 115, zone[1]])


func woodland(parent: Node3D, route: Route, first: int, last: int, rng: RandomNumberGenerator) -> void:
	var placements: Array[Transform3D] = []
	for i in range(first, last, 2):
		for s in range(-1, 2, 2):
			var offset := route.rail[i].x if s < 0 else route.rail[i].y
			var metres := i * route.step
			var clear := metres < 345 or metres > route.length - 175
			for stand in route.stands:
				if stand[1] == s and absf(metres - stand[0]) < 48:
					clear = true
			for row in 2:
				if not high_quality and row == 1 and i % 6 != 0:
					continue
				if row == 0 and clear:
					continue
				var depth := rng.randf_range(7, 16) if row == 0 else rng.randf_range(31, 49)
				var p := route.at(i + row, s * (offset + depth), -0.1)
				p.y = -0.1
				# Inside normals can cross the next apex at tight chicanes.
				if route.id != 0 or (metres > 810 and metres < 1080) or (metres > 2010 and metres < 2250):
					var pos := Vector2(p.x, p.z)
					var nearest := roundi(route.locate(pos)) % route.count
					var gap := pos - route.center[nearest]
					var rails := route.rail[nearest]
					var limit := rails.y if gap.dot(route.right[nearest]) > 0 else rails.x
					if gap.length() < limit + 7:
						continue
				var scale := rng.randf_range(0.82, 1.44) + row * 0.38
				var axes := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * scale)
				placements.append(Transform3D(axes, p))
	if placements.is_empty():
		return
	var trees := MultiMesh.new()
	trees.transform_format = MultiMesh.TRANSFORM_3D
	trees.use_colors = true
	trees.mesh = _tree
	trees.instance_count = placements.size()
	for i in placements.size():
		trees.set_instance_transform(i, placements[i])
		trees.set_instance_color(i, Color(rng.randf_range(0.6, 1), rng.randf_range(0.68, 1), 0.83))
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = trees
	if not high_quality:
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(batch)


func landmarks(parent: Node3D, route: Route) -> void:
	_finish(parent, route)
	_pits(parent)
	_local_landmarks(parent, route)
	if route.id == 4:
		var supports := Geometry.new()
		for dist in [4660, 4720]:
			var i := roundi(dist / route.step)
			for side in [-1, 1]:
				supports.box(route.at(i, side * 9, -4.5), Vector3(2, 7, 2), SILVER, route.axes(i))
		supports.bake(parent, "Overpass")
	if route.id == 0:
		# The old banked oval crosses the approach to Ascari.
		var bridge := Geometry.new()
		var index := roundi(3594.0 / route.step)
		var bridge_axes := route.axes(index)
		var foot := route.at(index)
		for side in [-1, 1]:
			bridge.box(foot + bridge_axes.x * (side * 14) + Vector3.UP * 3.2, Vector3(1.3, 6.5, 8), SILVER, bridge_axes)
		bridge.box(foot + Vector3.UP * 6.6, Vector3(56, 1.4, 8.5), SILVER, bridge_axes)
		bridge.box(foot + Vector3.UP * 7.7, Vector3(56, 1.0, 8.5), DARK, bridge_axes)
		bridge.bake(parent, "SerraglioBridge")
	for stand in route.stands:
		var i := roundi(stand[0] / route.step)
		var s: int = stand[1]
		var offset := route.rail[i].x if s < 0 else route.rail[i].y
		_grandstand(parent, route.at(i, s * (offset + 6)), route.axes(i), s)
	for zone in route.braking:
		var signs := Geometry.new()
		for distance in [200, 150, 100, 50]:
			var i := roundi((zone[0] - distance) / route.step)
			var axes := route.axes(i)
			var base := route.at(i, zone[1] * (route.rail[i][0 if zone[1] < 0 else 1] + 0.2), 1.85)
			signs.box(base, Vector3(2.4, 1.25, 0.1), WHITE, axes)
			signs.box(base - Vector3.UP * 0.9, Vector3(0.14, 1.8, 0.14), DARK, axes)
			_label(parent, str(distance), base + axes.z * 0.065, axes, DARK, 0.016)
		signs.bake(parent, "BrakingBoards")


func _label(parent: Node3D, text: String, pos: Vector3, axes: Basis, color: Color, scale: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.transform = Transform3D(axes, pos)
	label.font_size = 60
	label.pixel_size = scale
	label.modulate = color
	label.outline_size = 0
	label.double_sided = false
	label.visibility_range_end = 205
	parent.add_child(label)


func _finish(parent: Node3D, route: Route) -> void:
	var g := Geometry.new()
	for i in 24:
		for row in 2:
			var p := Vector3((i - 11.5) * 0.5, 0.012, (row - 0.5) * 0.5)
			g.box(p, Vector3(0.5, 0.01, 0.5), WHITE if (i + row) % 2 else DARK)
	for s in range(-1, 2, 2):
		g.box(Vector3(s * 12, 3.5, 0), Vector3(0.46, 7, 0.55), DARK)
		for i in 6:
			var p := Vector3(3.2 * s, 0.012, 12 + i * 16 + s * 4)
			g.box(p, Vector3(2.9, 0.01, 0.16), WHITE)
			for x in [-1.4, 1.4]:
				g.box(p + Vector3(x, 0, 0.58), Vector3(0.1, 0.01, 1.16), WHITE)
		for j in 3:
			g.box(Vector3(8.2 * s + j - 1, 6.38, 0.39), Vector3(1, 1.35, 0.06), Color(Route.Data.FLAGS[route.id][j]))
	g.box(Vector3(0, 6.38, 0), Vector3(24.6, 2.28, 0.7), DARK)
	g.box(Vector3(0, 7.55, 0), Vector3(24.65, 0.15, 0.77), RED)
	g.box(Vector3(0, 5.22, 0), Vector3(24.65, 0.12, 0.77), SILVER)
	_label(parent, route.title.to_upper(), Vector3(0, 6.38, 0.38), Basis.IDENTITY, WHITE, 0.031)
	g.bake(parent, "TimingLine")


func _grandstand(parent: Node3D, start: Vector3, axes: Basis, side: int) -> void:
	var g := Geometry.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(start)
	var shirts := [RED, RED, WHITE, DARK, Color("#ffc031"), Color("#3866af")]
	for row in 10:
		var h := 1.25 + row * 0.61
		var p := start + axes.x * (row * 0.85 * side)
		g.box(p + Vector3.UP * h * 0.5, Vector3(0.86, h, 62), DARK, axes)
		g.box(p + Vector3.UP * h, Vector3(0.85, 0.31, 62), WHITE if row == 5 else RED, axes)
		# Low-cost patches of spectators separated by aisles.
		for seat in range(-30, 31, 1 if high_quality else 3):
			if seat % 10 == 0 or rng.randf() < 0.22:
				continue
			var base := p + axes.z * seat + Vector3.UP * (h + 0.15)
			var across := axes.z * side * 0.32
			var up := Vector3.UP * rng.randf_range(0.55, 0.84)
			g.quad(base - across, base + across, base + up + across * 0.8,
					base + up - across * 0.8, shirts[rng.randi_range(0, shirts.size() - 1)])
	for i in range(-3, 4):
		var p := start + axes.z * (i * 10)
		g.box(p + axes.x * (8.4 * side) + Vector3.UP * 5.2, Vector3(0.27, 10.4, 0.27), SILVER, axes)
		g.box(p + Vector3.UP * 10.1 + axes.x * (side * 3.4), Vector3(11, 0.38, 0.27), DARK, axes)
		for row in 10:
			g.box(p + axes.x * (row * 0.85 * side) + Vector3.UP * (1.45 + row * 0.61),
					Vector3(0.87, 0.2, 1.1), SILVER, axes)
	g.box(start + axes * Vector3(3.5 * side, 10.5, 0), Vector3(12, 0.45, 64), WHITE, axes)
	g.box(start + axes * Vector3(-2.5 * side, 10.3, 0), Vector3(0.15, 0.65, 64), RED, axes)
	g.bake(parent, "Grandstand")


func _pits(parent: Node3D) -> void:
	var g := Geometry.new()
	g.box(Vector3(18, -0.02, -82), Vector3(10, 0.04, 260), Color("#656a71"))
	g.box(Vector3(14.4, 0.01, -82), Vector3(0.18, 0.02, 260), WHITE)
	g.box(Vector3(30, 4, -82), Vector3(14, 8, 240), DARK)
	for i in 30:
		var z := 34.0 - i * 8.0
		g.box(Vector3(22.95, 2.1, z), Vector3(0.25, 4.2, 7.2), SILVER)
		g.box(Vector3(22.9, 6.7, z), Vector3(0.32, 2.3, 7.7), Color("#41607a"))
		g.box(Vector3(22.75, 4.55, z), Vector3(0.6, 0.52, 7.98), [GREEN, WHITE, RED][i % 3])
	for h in [5.0, 8.2]:
		g.box(Vector3(28, h, -82), Vector3(17, 0.42, 242), WHITE)
	g.bake(parent, "PitBuilding")


# Original simplified silhouettes, placed beyond the racing surface.
func _local_landmarks(parent: Node3D, route: Route) -> void:
	var g := Geometry.new()
	match route.id:
		0:
			# Timing pylon, facing the grandstands.
			g.box(Vector3(18, 10, -36), Vector3(1.2, 20, 1.2), SILVER)
			g.box(Vector3(18, 15, -36), Vector3(4, 13, 2), DARK)
			for row in 7:
				g.box(Vector3(18, 10.5 + row * 1.5, -34.96), Vector3(3, 0.48, 0.1), WHITE if row else RED)
		1:
			# Twin banks of seats through the stadium section.
			for side in [-1, 1]:
				_grandstand(parent, Vector3(142 + side * 29, 0, 184), Basis.IDENTITY, side)
				for row in 6:
					var p := Vector3(142 + side * (42 + row * 2), 5 + row, 177)
					g.box(p, Vector3(2.1, 11 + row, 68), [RED, WHITE, GREEN][row % 3])
		2:
			var rng := RandomNumberGenerator.new()
			rng.seed = 900
			for i in 20:
				var base := Vector3(83 + rng.randf_range(0, 28), 0, i * 19 - 306)
				var h := rng.randf_range(27, 72)
				g.box(base + Vector3.UP * h * 0.5, Vector3(15, h, 15), Color("#96a4b1"))
				for floor_index in range(6, int(h), 4):
					g.box(base + Vector3.UP * floor_index, Vector3(15.2, 1.5, 15.2), Color("#566780"))
		3:
			var base := Vector3(-139, 0, 188)
			g.box(base + Vector3.UP * 36, Vector3(5, 72, 6), WHITE)
			g.box(base + Vector3.UP * 70, Vector3(18, 3, 14), DARK)
			for rib in range(-5, 6):
				var foot := base + Vector3(rib, 0, 14)
				g.tube(foot, foot + Vector3(0, 72, -10), 0.42, 0.42, RED, 5)
				g.tube(foot + Vector3(0, 72, -10), foot + Vector3(0, 75, -22), 0.42, 0.42, RED, 5)
		4:
			var pivot := Vector3(-73, 36, 144)
			for s in [-1, 1]:
				g.tube(pivot + Vector3(s * 16, -36, 0), pivot, 1.3, 0.8, WHITE)
			for i in 24:
				var p := pivot + Vector3.UP.rotated(Vector3.BACK, TAU * i / 24) * 29
				var q := pivot + Vector3.UP.rotated(Vector3.BACK, TAU * (i + 1) / 24) * 29
				g.tube(pivot, p, 0.13, 0.13, WHITE, 4)
				g.tube(p, q, 0.42, 0.42, RED, 5)
				g.box(p, Vector3(2.7, 3.4, 3), [RED, WHITE, Color("#3789ae")][i % 3])
	g.bake(parent, "Landmark")
