extends RefCounted

const Hillside = preload("res://hillside.gd")
const Foliage = preload("res://foliage.gd")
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
var terrain: Hillside


# One shared, faceted tree, instanced in cullable groups along both sides.
func _tree_mesh() -> ArrayMesh:
	var g := Geometry.new()
	var up := Vector3.UP
	g.tube(Vector3.ZERO, up * 5, 0.34, 0.24, Color("#634638"), 4)
	_canopy(g, Vector3(0, 7.9, 0), 4.05, 0.0)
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


# Staggered rings of branches break up the silhouettes against the sky.
func _spruce() -> ArrayMesh:
	var g := Geometry.new()
	g.tube(Vector3.DOWN, Vector3.UP * 9, 0.27, 0.1, Color("#544536"), 5)
	var layers := 3
	var sides := 7
	for layer in layers:
		var f := float(layer) / layers
		var base := Vector3.UP * (1.2 + 10.0 * f)
		var top := base + Vector3.UP * (6.5 - 2.0 * f)
		var ring := PackedVector3Array()
		for j in sides:
			var ray := Vector3.RIGHT.rotated(Vector3.UP, j * TAU / sides + layer * 0.88)
			var size := (3.65 - 2.94 * f) * (1.0 if j % 2 else 0.7)
			ring.append(base + ray * size + Vector3.UP * (0.42 * sin(j * 7.1 + layer)))
		for j in sides:
			var color := Color("#123930").lerp(Color("#497341"), f).darkened(0.09 * (1 + cos(j * 4.0)))
			g.triangle(top, ring[j - 1], ring[j], color)
			g.triangle(base + Vector3.DOWN * 0.42, ring[j], ring[j-1], Color("#142f29"))
	return g.mesh()


func prepare(route: Route) -> void:
	if high_quality:
		_tree = Foliage.mesh(terrain != null)
	else:
		_tree = _spruce() if terrain else _tree_mesh()
	if route.id == Route.SPA:
		route.braking = [[247, -1], [2284, -1], [2870, -1], [3625, 1], [4340, -1], [4780, -1], [6620, -1]]
		route.stands = [[6934, -1], [0, -1], [70, -1], [142, -1], [635, -1], [710, -1],
			[815, -1], [1060, -1], [1150, -1], [2190, -1], [6510, -1]]
	elif terrain:
		route.braking = [[330, -1], [1274, -1], [2086, -1], [2580, 1], [2910, 1], [3650, -1], [3884, -1]]
		route.stands = [[4240, -1], [4310, -1], [61, -1], [130, -1], [465, -1], [539, -1],
			[1160, -1], [1230, -1], [2000, -1], [3420, -1], [3490, -1], [3780, -1]]
	elif route.id == 0:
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
			var meadow := route.id == Route.SPIELBERG and s > 0 and (metres < 1060 or metres > 3170)
			for row in (3 if terrain and high_quality else 2):
				if meadow and row < 2:
					continue
				if not high_quality and row == 1 and i % 6 != 0:
					continue
				if clear and (row == 0 or (terrain and row == 1 and s > 0)):
					continue
				var depth := rng.randf_range(7, 16) if row == 0 else rng.randf_range(31, 49)
				var p := route.at(i + row, s * (offset + depth), -0.1)
				if row == 2:
					p = route.at(i, s * (offset + rng.randf_range(68, 104)))
				p.y = terrain.ground(p) - 0.35 if terrain else -0.1
				# Inside normals can cross the next apex at tight chicanes.
				if route.id != 0 or (metres > 810 and metres < 1080) or (metres > 2010 and metres < 2250):
					var pos := Vector2(p.x, p.z)
					var nearest := roundi(route.locate(pos)) % route.count
					var gap := pos - route.center[nearest]
					var rails := route.rail[nearest]
					var limit := rails.y if gap.dot(route.right[nearest]) > 0 else rails.x
					if gap.length() < limit + 7:
						continue
				var scale := rng.randf_range(0.78, 1.31) + row * 0.32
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
	finish_line(parent, route)
	_pits(parent, route)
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
		var axes := route.axes(i)
		if terrain:
			axes = Basis.looking_at(route.direction(i * route.step))
		_grandstand(parent, route.at(i, s * (offset + 6)), axes, s)
	for zone in route.braking:
		var signs := Geometry.new()
		for distance in [200, 150, 100, 50]:
			var i := roundi((zone[0] - distance) / route.step)
			var axes := route.axes(i)
			var base := route.at(i, zone[1] * (route.rail[i][0 if zone[1] < 0 else 1] - 0.82), 2.25)
			signs.box(base, Vector3(2.4, 1.25, 0.1), WHITE, axes)
			signs.box(base - Vector3.UP * 0.9 - axes.z * 0.15, Vector3(0.14, 1.8, 0.14), DARK, axes)
			_label(parent, str(distance), base + axes.z * 0.065, axes, DARK, 0.016)
		signs.bake(parent, "BrakingBoards")


func _label(parent: Node3D, text: String, pos: Vector3, axes: Basis, color: Color, scale: float) -> void:
	var label := Label3D.new()
	label.font = preload("res://race_button.gd").DISPLAY
	label.text = text
	label.transform = Transform3D(axes, pos)
	label.font_size = 60
	label.pixel_size = scale
	label.modulate = color
	label.outline_size = 0
	label.double_sided = false
	label.visibility_range_end = 205
	parent.add_child(label)


func finish_line(parent: Node3D, route: Route) -> void:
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
			var center := Vector3(9.8 * s + j - 1, 6.38, 0.39)
			var size := Vector3(1, 1.35, 0.06)
			if route.id == Route.SPIELBERG:
				center = Vector3(s * 9.8, 6.38 + (j-1) * 0.45, 0.39)
				size = Vector3(2.55, 0.45, 0.06)
			var bands: Array = ["ff632e","ffffff","15456d"] if route.id == Route.RIDGE else Route.Data.FLAGS[route.id]
			g.box(center, size, Color(bands[j]))
	g.box(Vector3(0, 6.38, 0), Vector3(24.6, 2.28, 0.7), DARK)
	g.box(Vector3(0, 7.55, 0), Vector3(24.65, 0.15, 0.77), RED)
	g.box(Vector3(0, 5.22, 0), Vector3(24.65, 0.12, 0.77), SILVER)
	_label(parent, route.title.to_upper(), Vector3(-5.75,6.38,0.40), Basis.IDENTITY, WHITE, 0.014)
	_label(parent, "FORMULA SPRINT", Vector3(5.75,6.38,0.40), Basis.IDENTITY, WHITE, 0.014)
	# The five lamp clusters stay mounted on the timing gantry all race.
	g.box(Vector3(0,6.36,0.43),Vector3(5.9,2.18,0.2),Color("#05070b"))
	for i in 5:
		var bulbs := Geometry.new()
		for y in [5.89,6.84]:
			var p := Vector3((i-2)*1.14,y,0.57)
			g.tube(p,p+Vector3.BACK*0.095,0.47,0.46,Color("#354050"),24)
			bulbs.tube(p+Vector3.BACK*0.1,p+Vector3.BACK*0.16,0.4,0.4,Color.WHITE,24)
		var lens := StandardMaterial3D.new()
		lens.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lens.albedo_color = Color("#32161d")
		var lamp := bulbs.bake(parent,"StartLamp%d" % i,lens)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.visibility_range_end = 260
		parent.start_lights.append(lens)
	g.bake(parent, "TimingLine")


func _grandstand(parent: Node3D, start: Vector3, axes: Basis, side: int) -> void:
	var g := Geometry.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(start)
	if terrain:
		g.box(start + axes * Vector3(side * 4, -2.4, 0), Vector3(9, 5.4, 62), Color("#46514a"), axes)
	var shirts := [RED, Color("#e77b29"), WHITE, DARK, Color("#ffc031"), Color("#3866af")]
	var faces := [Color("#d5a077"), Color("#986343"), Color("#714733"), Color("#e9bb92")]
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
			var across := axes.z * side * 0.26
			var up := Vector3.UP * rng.randf_range(0.55, 0.84)
			var shirt: Color = shirts[rng.randi_range(0, shirts.size() - 1)]
			var shade := rng.randf_range(0.08, 0.41) if high_quality else 0.0
			g.quad(base - across * 0.78, base + across * 0.78, base + up + across,
					base + up - across, shirt.darkened(shade))
			if high_quality:
				var neck := base + up
				var head := neck + Vector3.UP * 0.235
				var half := across * 0.43
				g.quad(neck-half, neck+half, head+half*0.86, head-half*0.86, faces[rng.randi_range(0, 3)])
				if seat % 3 == 0:
					g.quad(head-half, head+half, head+half+Vector3.UP*0.08, head-half+Vector3.UP*0.08, shirt)
	if high_quality:
		for height in [0.97, 1.53]:
			g.box(start - axes.x * side * 0.58 + Vector3.UP * height, Vector3(0.07, 0.06, 62), SILVER, axes)
		for i in range(-30, 31, 3):
			g.box(start + axes.z * i - axes.x * side * 0.58 + Vector3.UP * 0.78, Vector3(0.09, 1.56, 0.09), SILVER, axes)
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


func _pits(parent: Node3D, route: Route) -> void:
	var g := Geometry.new()
	g.box(Vector3(18, -0.02, -82), Vector3(10, 0.04, 260), Color("#656a71"))
	g.box(Vector3(14.4, 0.01, -82), Vector3(0.18, 0.02, 260), WHITE)
	g.box(Vector3(30, 4, -82), Vector3(14, 8, 240), DARK)
	for i in 30:
		var z := 34.0 - i * 8.0
		g.box(Vector3(22.95, 2.1, z), Vector3(0.25, 4.2, 7.2), SILVER)
		g.box(Vector3(22.9, 6.7, z), Vector3(0.32, 2.3, 7.7), Color("#41607a"))
		g.box(Vector3(22.75, 4.55, z), Vector3(0.6, 0.52, 7.98), Color(Route.Data.FLAGS[route.id][i % 3]))
		if high_quality:
			# Recessed garage doors, ventilation strips and a band of reflected sky.
			for slot in 6:
				g.box(Vector3(22.816, 0.48 + slot * 0.62, z), Vector3(0.03, 0.045, 7.2), Color("#607083"))
			g.box(Vector3(22.785, 3.76, z), Vector3(0.12, 0.38, 6.7), DARK)
			g.box(Vector3(22.718, 3.86, z), Vector3(0.02, 0.09, 6.52), Color("#6d849c"))
			g.box(Vector3(22.72, 7.38, z), Vector3(0.09, 0.7, 7.7), Color("#7d9cb7"))
			g.box(Vector3(22.69, 6.05, z), Vector3(0.11, 0.55, 7.7), Color("#24374a"))
			for beam in 4:
				g.box(Vector3(22.68, 6.71, z + 2 * beam - 3.0), Vector3(0.12, 2.3, 0.09), SILVER)
			g.box(Vector3(22.69, 2.1, z + 3.7), Vector3(0.28, 4.2, 0.4), DARK)
			g.box(Vector3(21, 5.64, z), Vector3(0.05, 0.08, 8), SILVER)
			g.box(Vector3(21, 5.24, z), Vector3(0.06, 0.84, 0.06), SILVER)
	for h in [5.0, 8.2]:
		g.box(Vector3(28, h, -82), Vector3(17, 0.42, 242), WHITE)
	if terrain:
		g.box(Vector3(24, -1.6, -82), Vector3(22, 3.2, 260), SILVER)
		for bay in 10:
			var z := 26.0 - bay * 24.0
			for side in [-1, 1]:
				g.box(Vector3(27, 9.8, z+side*6), Vector3(21, 0.37, 12.45), WHITE, Basis(Vector3.RIGHT, side * 0.26))
			g.tube(Vector3(23, 8, z), Vector3(17, 11.3, z), 0.21, 0.09, SILVER)
	var pits := g.bake(parent, "PitBuilding")
	if route.id == Route.SPA:
		pits.position.z = 65.0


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
		Route.SPA:
			# Endurance pit garages along the descent to Eau Rouge.
			for i in range(196, 290, 4):
				var axes := Basis.looking_at(route.direction(i * route.step))
				var p := route.at(i, 22)
				g.box(p, Vector3(12, 12, 12.4), DARK, axes)
				g.box(p + axes * Vector3(-6.15, 2, 0), Vector3(0.4, 3.9, 11.4), SILVER, axes)
				g.box(p + axes * Vector3(-6, 5, 0), Vector3(0.4, 1.8, 11.5), Color("#47758d"), axes)
				if high_quality:
					for j in [-4, 0, 4]:
						g.box(p + axes * Vector3(-6.42, 2.5, j), Vector3(0.2, 5, 0.25), DARK, axes)
						g.box(p + axes * Vector3(-6.42, 2.92, j + 1.6), Vector3(0.2, 0.55, 2.8), Color("#40556b"), axes)
					g.box(p + axes * Vector3(-6.26, 5.5, 0), Vector3(0.08, 0.38, 11.5), Color("#a9becb"), axes)
				g.box(p + axes * Vector3(-1, 6.3, 0), Vector3(15, 0.44, 12.5), WHITE, axes)
				g.box(p + axes * Vector3(-8.4, 6.3, 0), Vector3(0.24, 0.6, 12.45), RED, axes)
			# A timber chalet with a pitched roof beyond the left verge.
			var base := route.point(954, -39)
			base.y = terrain.ground(base)
			g.box(base, Vector3(14, 14, 10), Color("#884232"))
			for side in [-1, 1]:
				g.box(base + Vector3(4 * side, 9, 0), Vector3(9.6, 0.5, 12), DARK, Basis(Vector3.BACK, -side*0.45))
				for window in 3:
					g.box(base + Vector3(4.4 * side, 2 + window * 1.8, -5), Vector3(2, 1.1, 0.2), WHITE)
			for distance in [1320, 2160, 6380]:
				var i := roundi(distance / route.step)
				var axes := route.axes(i)
				var c := route.at(i, 0, 6.5)
				for side in [-1, 1]:
					g.box(c + axes * Vector3(12*side, -3.25, 0), Vector3(0.55, 6.5, 1.3), DARK, axes)
				g.box(c, Vector3(25, 2, 1.3), DARK, axes)
				g.box(c + Vector3.UP, Vector3(25, 0.16, 1.4), Color("#ffce26"), axes)
				_label(parent, "SPA   /   FRANCORCHAMPS", c + axes.z * 0.68, axes, WHITE, 0.022)
		Route.SPIELBERG:
			# Open steel arch in the infield, seen across the long climb.
			var base := route.point(738, 79)
			base.y = terrain.ground(base)
			for i in 24:
				var a := PI * i / 24.0
				var b := PI * (i + 1) / 24.0
				var p := base + Vector3(32*cos(a), 39*sin(a) - 3, 0)
				var q := base + Vector3(32*cos(b), 39*sin(b) - 3, 0)
				g.tube(p, q, 1.1, 1.1, SILVER)
				g.tube(p + Vector3.BACK*3, q + Vector3.BACK*3, 1.1, 1.1, DARK)
				g.tube(p, q + Vector3.BACK*3, 0.33, 0.33, WHITE, 4)
	g.bake(parent, "Landmark")
