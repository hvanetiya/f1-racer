extends Node3D

const Route = preload("res://monza_route.gd")
const RacingLine = preload("res://racing_line.gd")
const Geometry = preload("res://geometry.gd")
const Scenery = preload("res://monza_scenery.gd")
const SECTION := 48 # 144 m batches for frustum and distance culling.
const GRASS_GRIP := 0.52
const GRAVEL_GRIP := 0.32
const KERB_GRIP := 0.9
const CONTACT_EDGES := [-1.31, -0.52, 0.52, 1.31, Route.HALF_WIDTH - 0.18]
const ASPHALT := Color("#4d5159")
const WHITE := Color("#f8f6e9")
const RED := Color("#dd2633")
const GREEN := Color("#078456")
const GRAVEL := Color("#c7ab82")
const ARMCO := Color("#929eab")

@export_range(0, 4) var selection := 0
var high_quality := true
var route: Route
var line: RacingLine
var distance := 0.0


func _ready() -> void:
	route = Route.new(selection)
	line = RacingLine.new(route)
	distance = route.length - 24
	var random := RandomNumberGenerator.new()
	random.seed = 5793
	var material := _grain(random)
	var grass := Geometry.new()
	grass.quad(Vector3(-3400, -0.04, 3400), Vector3(3400, -0.04, 3400),
			Vector3(3400, -0.04, -3400), Vector3(-3400, -0.04, -3400), Color(["#598631", "#758b38", "#4a8641", "#8c903f", "#448248"][route.id]))
	grass.bake(self, "GrassAndAsphalt", material)
	var scenery := Scenery.new()
	scenery.high_quality = high_quality
	scenery.prepare(route)
	for first in range(0, route.count, SECTION):
		var last := mini(first + SECTION, route.count)
		var ground := Geometry.new()
		var walls := Geometry.new()
		for i in range(first, last):
			_road(ground, walls, i)
		ground.bake(self, "GrassAndAsphalt", material)
		walls.bake(self, "Barriers")
		scenery.woodland(self, route, first, last, random)
	scenery.landmarks(self, route)


# The same segment indices and edge widths drive the meshes and the physics.
func check_rail(car: RaceCar, delta: float) -> void:
	var pos := Vector2(car.position.x, car.position.z)
	var sample := route.locate(pos, distance)
	distance = sample * route.step
	var i := floori(sample)
	var j := (i + 1) % route.count
	var t := sample - i
	var center := route.center[i].lerp(route.center[j], t)
	var offset := pos - center
	var side := 1 if offset.dot(route.right[i]) >= 0 else -1
	var limits := route.rail[i].lerp(route.rail[j], t)
	var limit := limits.y if side > 0 else limits.x
	var lateral := offset.length()
	car.surface_grip = _grip(i, lateral, side, limit)
	if lateral > limit - RaceCar.RAIL_CLEARANCE:
		car.slide_along_rail(center, offset.normalized(), limit, delta)
	car.position.y = route.height(distance)


func _grip(i: int, lateral: float, side: int, limit: float) -> float:
	if lateral <= Route.HALF_WIDTH:
		return 1.0
	if route.gravel[i] != 0:
		if lateral <= Route.HALF_WIDTH + Route.KERB:
			return KERB_GRIP
		if side == route.gravel[i] and lateral < limit - 1.0:
			return GRAVEL_GRIP
	return GRASS_GRIP


func _road(g, walls, i: int) -> void:
	var j := (i + 1) % route.count
	var edge := Route.HALF_WIDTH
	if high_quality:
		# A pair of rubbered-in tyre paths, darkest under braking. The
		# strips meet at shared vertices, without any overlapping decals.
		var left := -edge + 0.18
		var a := line.offset[i]
		var b := line.offset[j]
		var braking_load := clampf((line.speed[i] - line.speed[j]) * 0.18, 0, 0.125)
		var wear := ASPHALT.darkened(0.045 + braking_load)
		var start := left
		var end := left
		for k in 5:
			var x: float = CONTACT_EDGES[k]
			var u := a + x if k < 4 else x
			var v := b + x if k < 4 else x
			var color := wear if k == 1 or k == 3 else ASPHALT
			g.quad(route.at(i, start), route.at(i, u), route.at(j, v), route.at(j, end), color)
			start = u
			end = v
	else:
		_strip(g, i, -edge + 0.18, edge - 0.18, ASPHALT)
	for s in range(-1, 2, 2):
		_strip(g, i, (edge - 0.18) * s, edge * s, WHITE)
		var a := route.rail[i].x if s < 0 else route.rail[i].y
		var b := route.rail[j].x if s < 0 else route.rail[j].y
		if route.gravel[i] != 0:
			var kerb := edge + Route.KERB
			_strip(g, i, edge * s, (kerb - 0.27) * s, RED if i % 2 else WHITE)
			_strip(g, i, (kerb - 0.27) * s, kerb * s, GREEN)
			if route.gravel[i] == s:
				var p := route.at(i, kerb * s)
				var q := route.at(j, kerb * s)
				var u := route.at(i, (a - 1.0) * s)
				var v := route.at(j, (b - 1.0) * s)
				if s > 0:
					g.quad(p, u, v, q, GRAVEL)
				else:
					g.quad(u, p, q, v, GRAVEL)
		if high_quality and i % 4 == 0 and (route.gravel[i] or i < 100):
			var p := route.at(i, a * s, 1.05)
			var q := route.at(i + 4, route.rail[(i + 4) % route.count][0 if s < 0 else 1] * s, 1.05)
			# Catch fence posts and cables.
			walls.box(p + Vector3.UP * 1.1, Vector3(0.085, 2.2, 0.085), ARMCO)
			for h in [1.0, 2.1]:
				var mid: Vector3 = (p + q) * 0.5 + Vector3.UP * h
				walls.box(mid, Vector3(0.04, 0.04, p.distance_to(q)), ARMCO, Basis.looking_at(q - p))
		if route.height(i * route.step) > 0 or route.height(j * route.step) > 0:
			var top := route.at(i, s * a)
			var end := route.at(j, s * b)
			if route.gravel[i] != s:
				_strip(g, i, s * (edge + Route.KERB if route.gravel[i] else edge), s * minf(a, b), ARMCO)
			if s == 1:
				var down := Vector3.UP * 0.99
				walls.quad(route.at(i, -a) - down, route.at(j, -b) - down, end - down, top - down, ARMCO)
			walls.quad(top, end, end - Vector3.UP, top - Vector3.UP, ARMCO)
		var start := route.at(i, a * s, -0.05)
		var end := route.at(j, b * s, -0.05)
		if s < 0:
			_wall(walls, end, start, i)
		else:
			_wall(walls, start, end, i)


func _strip(g, i: int, x: float, y: float, color: Color) -> void:
	var low := minf(x, y)
	var high := maxf(x, y)
	g.quad(route.at(i, low), route.at(i, high), route.at(i + 1, high), route.at(i + 1, low), color)


func _wall(g, a: Vector3, b: Vector3, i: int) -> void:
	var up := Vector3.UP
	var color := ARMCO
	if route.gravel[i] or i < 106 or i > route.count - 45:
		color = Color(Route.Data.FLAGS[route.id][(i / 4) % 3])
	g.quad(a, a + up, b + up, b, color)
	g.quad(a + up, a + up * 1.12, b + up * 1.12, b + up, Color("#34414a"))


func _grain(random: RandomNumberGenerator) -> StandardMaterial3D:
	var image := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var shade := random.randf_range(0.74, 1.0) + 0.025 * sin(TAU * x / 32) * cos(TAU * y / 16)
			image.set_pixel(x, y, Color(shade, shade, shade))
	image.generate_mipmaps()
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	if high_quality:
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material
