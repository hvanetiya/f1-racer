extends Node3D

const Route = preload("res://monza_route.gd")
const RacingLine = preload("res://racing_line.gd")
const Geometry = preload("res://geometry.gd")
const Scenery = preload("res://monza_scenery.gd")
const Hillside = preload("res://hillside.gd")
const SECTION := 48 # 144 m batches for frustum and distance culling.
const GRASS_GRIP := 0.52
const GRAVEL_GRIP := 0.32
const KERB_GRIP := 0.9
const CONTACT_EDGES := [-1.00, -0.60, 0.60, 1.00, Route.HALF_WIDTH - 0.18]
const ASPHALT := Color("#4d5159")
const WHITE := Color("#f8f6e9")
const RED := Color("#dd2633")
const GREEN := Color("#078456")
const GRAVEL := Color("#c7ab82")
const ARMCO := Color("#929eab")

@export_range(0, 7) var selection := 0
const Weekend = preload("res://weekend.gd")
var weekend: Weekend
var high_quality := true
var surface_material: ShaderMaterial
static var _surface_texture: ImageTexture
var terrain: Hillside
var route: Route
var line: RacingLine
var distance := 0.0


func _ready() -> void:
	route = Route.new(selection)
	line = RacingLine.new(route, weekend.traction() if weekend else 1.0)
	distance = route.length - 24
	var scenery := Scenery.new()
	scenery.high_quality = high_quality
	if selection == Route.RIDGE:
		preload("res://cape_ridge.gd").new().build(self, route, high_quality)
		scenery.finish_line(self, route)
		return
	var random := RandomNumberGenerator.new()
	random.seed = 5793
	var material: Material = _surface() if high_quality else _grain(random)
	if weekend and weekend.forecast == Weekend.RAIN:
		if surface_material:
			surface_material.set_shader_parameter("wet", true)
		else:
			material.roughness = 0.49
			material.albedo_color = Color("#c1cddd")
	if selection in [Route.SPIELBERG, Route.SPA]:
		terrain = Hillside.new()
		terrain.build(self, route, material)
		scenery.terrain = terrain
	else:
		var grass := Geometry.new()
		grass.surface.set_uv2(Vector2.UP)
		var palette := ["#598631", "#758b38", "#4a8641", "#8c903f", "#448248"]
		grass.quad(Vector3(-3400, -0.04, 3400), Vector3(3400, -0.04, 3400),
			Vector3(3400, -0.04, -3400), Vector3(-3400, -0.04, -3400), Color(palette[route.id]))
		grass.bake(self, "GrassAndAsphalt", material)
	scenery.prepare(route)
	for first in range(0, route.count, SECTION):
		var last := mini(first + SECTION, route.count)
		var ground := Geometry.new()
		ground.surface.set_uv2(Vector2.UP)
		var walls := Geometry.new()
		for i in range(first, last):
			_road(ground, walls, i)
		ground.bake(self, "GrassAndAsphalt", material)
		walls.bake(self, "Barriers")
		scenery.woodland(self, route, first, last, random)
	scenery.landmarks(self, route)


func set_detail(level: int) -> void:
	if surface_material:
		surface_material.set_shader_parameter("full_detail", level >= 3)
	for child in get_children():
		if child is MultiMeshInstance3D:
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if level >= 3 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			child.visibility_range_end = 155 if level == 1 else 0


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
	car.surface_grip = 1.0 if route.id == Route.RIDGE else _grip(i, lateral, side, limit)
	if lateral > limit - RaceCar.RAIL_CLEARANCE:
		car.slide_along_rail(center, offset.normalized(), limit, delta)
	car.road_bank = route.bank(distance)
	car.position.y = route.height(distance) - minf(lateral,limit-RaceCar.RAIL_CLEARANCE)*side*tan(car.road_bank)
	if terrain or route.id in [4, Route.RIDGE]:
		var tangent := route.direction(distance)
		var facing := Vector3(sin(car.heading), 0, -cos(car.heading))
		car.road_angle = atan(tangent.y * facing.dot(tangent))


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
		var wear := ASPHALT.darkened(0.032 + braking_load * 0.59)
		var start := left
		var end := left
		for k in 5:
			var x: float = CONTACT_EDGES[k]
			var u := a + x if k < 4 else x
			var v := b + x if k < 4 else x
			var color := wear if k == 1 or k == 3 else ASPHALT
			var points := [route.at(i, start), route.at(i, u), route.at(j, v), route.at(j, end)]
			var normal: Vector3 = (points[1] - points[0]).cross(points[3] - points[0]).normalized()
			var t := fmod(i * route.step, 1.0 / 0.024)
			var coords := [Vector2(start-a, t), Vector2(u-a, t), Vector2(v-b, t+route.step), Vector2(end-b, t+route.step)]
			g.surface.set_color(color)
			g.surface.set_normal(normal)
			for index in [0, 2, 1, 0, 3, 2]:
				var p: Vector3 = points[index]
				g.surface.set_uv(Vector2(p.x, p.z) * 0.2)
				g.surface.set_uv2(coords[index])
				g.surface.add_vertex(p)
			start = u
			end = v
		g.surface.set_uv2(Vector2.UP)
	else:
		_strip(g, i, -edge + 0.18, edge - 0.18, ASPHALT)
	for s in range(-1, 2, 2):
		_strip(g, i, (edge - 0.18) * s, edge * s, WHITE)
		var a := route.rail[i].x if s < 0 else route.rail[i].y
		var b := route.rail[j].x if s < 0 else route.rail[j].y
		if route.gravel[i] != 0:
			var kerb := edge + Route.KERB
			_strip(g, i, edge * s, (kerb - 0.27) * s, RED if i % 2 else (Color("#ffcf24") if selection == Route.SPA else WHITE))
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
		if terrain:
			terrain.verge(g, route, i, s, a, b)
		if high_quality and i % 4 == 0 and (route.gravel[i] or i < 100 or i > route.count - 55 or terrain):
			var p := route.at(i, a * s, 1.05)
			var q := route.at(i + 4, route.rail[(i + 4) % route.count][0 if s < 0 else 1] * s, 1.05)
			# Catch fence posts and cables.
			walls.box(p + Vector3.UP * 1.1, Vector3(0.085, 2.2, 0.085), ARMCO)
			for h in [1.0, 2.1]:
				var mid: Vector3 = (p + q) * 0.5 + Vector3.UP * h
				walls.box(mid, Vector3(0.04, 0.04, p.distance_to(q)), ARMCO, Basis.looking_at(q - p))
		if route.id == 4 and (route.altitude[i] > 0 or route.altitude[j] > 0):
			var top := route.at(i, s * a)
			var end := route.at(j, s * b)
			if route.gravel[i] != s:
				_strip(g, i, s * (edge + Route.KERB if route.gravel[i] else edge), s * minf(a, b), ARMCO)
			if s == 1:
				var down := Vector3.UP * 0.99
				walls.quad(route.at(i, -a) - down, route.at(j, -b) - down, end - down, top - down, ARMCO)
			walls.quad(top, end, end - Vector3.UP, top - Vector3.UP, ARMCO)
		# Drainage slots, reflectors and distance markers create close,
		# regular motion cues along otherwise featureless straights.
		if high_quality and i % 8 == 0 and not route.gravel[i]:
			var axes := route.axes(i)
			walls.box(route.at(i, s * (a - 0.06), 0.76), Vector3(0.08, 0.4, 0.19), WHITE, axes)
			walls.box(route.at(i, s * (a - 0.09), 0.85), Vector3(0.08, 0.12, 0.22), RED, axes)
			var start := route.at(i, s * (edge + 0.22), 0.002)
			for slot in 4:
				walls.box(start + axes.z * (slot * 0.13), Vector3(0.28, 0.012, 0.07), Color("#464e4a"), axes)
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
		if selection == Route.SPA:
			color = RED if (i / 5) % 2 else Color("#ffd443")
	if high_quality:
		var base := color.darkened(0.32)
		g.quad(a, a + up * 0.19, b + up * 0.19, b, base)
		g.quad(a + up * 0.19, a + up, b + up, b + up * 0.19, color)
		if color == ARMCO:
			for h in [0.35, 0.67]:
				var lip := up.cross(a.direction_to(b)) * 0.055
				g.quad(a + h*up, a + h*up + lip + up*0.1, b + h*up + lip + up*0.1, b + h*up, base)
	else:
		g.quad(a, a + up, b + up, b, color)
	g.quad(a + up, a + up * 1.12, b + up * 1.12, b + up, Color("#34414a"))


func _surface() -> ShaderMaterial:
	if not _surface_texture:
		var rng := RandomNumberGenerator.new()
		rng.seed = 2017
		var noise := FastNoiseLite.new()
		noise.seed = 418
		noise.frequency = 0.035
		noise.fractal_octaves = 4
		var height := noise.get_seamless_image(384, 384)
		var pixels := Image.create(384, 384, false, Image.FORMAT_RGB8)
		for y in 384:
			for x in 384:
				pixels.set_pixel(x, y, Color(rng.randf(), height.get_pixel(x, y).r, float(rng.randf() < 0.045)))
		pixels.generate_mipmaps()
		_surface_texture = ImageTexture.create_from_image(pixels)
	surface_material = ShaderMaterial.new()
	surface_material.shader = preload("res://circuit_surface.gdshader")
	surface_material.set_shader_parameter("detail_map", _surface_texture)
	return surface_material


func _grain(random: RandomNumberGenerator) -> StandardMaterial3D:
	var size := 128
	var image := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var grain := random.randf_range(0.74, 1.0)
			var shade := grain + 0.03 * sin(TAU * x / size) * cos(TAU * y / (size / 2))
			image.set_pixel(x, y, Color(shade, shade, shade))
	image.generate_mipmaps()
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	return material


var start_lights: Array[StandardMaterial3D] = []


func set_lights(count: int) -> void:
	for i in start_lights.size():
		start_lights[i].albedo_color = Color(2.8,0.012,0.006,1) if i < count else Color("#32161d")
