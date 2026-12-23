extends RefCounted

const Geometry = preload("res://geometry.gd")
const Route = preload("res://monza_route.gd")
const GRASS := Color("#708e39")
var origin := Vector2(-528, -1152)
const STEP := 16.0
var width := 128
var rows := 128
var _height := PackedFloat32Array()


# Stamp each part of the course onto a coarse grid at load time. The verge
# next to the asphalt uses the exact road mesh, independent of this grid.
func build(parent: Node3D, route: Route, material: Material) -> void:
	var spa := route.id == Route.SPA
	if spa:
		origin = Vector2(-1776, -736)
		width = 160
		rows = 200
	var size := width * rows
	var nearest := PackedFloat32Array()
	nearest.resize(size)
	nearest.fill(INF)
	_height.resize(size)
	for i in range(0, route.count, 5):
		var cell := (route.center[i] - origin) / STEP
		for z in range(roundi(cell.y) - 9, roundi(cell.y) + 10):
			for x in range(roundi(cell.x) - 9, roundi(cell.x) + 10):
				var index := z * width + x
				var d := Vector2(x, z).distance_to(cell) * STEP
				if d < nearest[index]:
					nearest[index] = d
					_height[index] = route.altitude[i]
	var noise := FastNoiseLite.new()
	noise.seed = 54
	noise.frequency = 0.005
	noise.fractal_octaves = 3
	for k in size:
		var p := _point(k)
		var hills := noise.get_noise_2d(p.x, p.z)
		var valley := 26.0 - 0.033 * p.z + 0.018 * p.x + 39.0 * hills
		if spa:
			valley = 12 + 45 * hills
		var shoulder := _height[k] - (4.3 if spa else 2.5) + smoothstep(32, 105, nearest[k]) * (11 + hills * 18)
		_height[k] = lerpf(shoulder, valley, smoothstep(65, 135, nearest[k]))
	for pass_index in 3:
		var smoothed := _height.duplicate()
		for k in range(width + 1, size - width - 1):
			if nearest[k] > 38:
				smoothed[k] = (_height[k] * 4 + _height[k-1] + _height[k+1] + _height[k-width] + _height[k+width]) / 8
		_height = smoothed
	for row in range(0, rows - 1, 16):
		for column in range(0, width - 1, 16):
			var g := Geometry.new()
			g.surface.set_uv2(Vector2.UP)
			for z in range(row, mini(row + 16, rows - 1)):
				for x in range(column, mini(column + 16, width - 1)):
					var k := z * width + x
					g.quad(_point(k), _point(k + width), _point(k + width + 1), _point(k + 1), GRASS)
			g.bake(parent, "Horizon", material)


func _point(k: int) -> Vector3:
	return Vector3(origin.x + k % width * STEP, _height[k], origin.y + (k / width) * STEP)


# Match the two triangles used by each meadow quad, even on steep slopes.
func ground(p: Vector3) -> float:
	var cell := (Vector2(p.x, p.z) - origin) / STEP
	var k := floori(cell.x) + floori(cell.y) * width
	var f := cell - cell.floor()
	var h := _height[k] * (1.0 - maxf(f.x, f.y)) + _height[k+width+1] * minf(f.x, f.y)
	return h + _height[k+1] * maxf(0, f.x - f.y) + _height[k+width] * maxf(0, f.y - f.x)


func verge(g: Geometry, route: Route, i: int, side: int, a: float, b: float) -> void:
	var j := (i + 1) % route.count
	var start := Route.HALF_WIDTH + (Route.KERB if route.gravel[i] else 0.0)
	var inside := route.gravel[i] != side
	var p := route.at(i, (start if inside else a - 1.0) * side)
	var q := route.at(j, (start if inside else b - 1.0) * side)
	var u := route.at(i, a * side)
	var v := route.at(j, b * side)
	var drop := Vector3.DOWN * 9.0
	if side > 0:
		g.quad(p, u, v, q, GRASS)
		g.quad(u, u + drop, v + drop, v, GRASS)
	else:
		g.quad(u, p, q, v, GRASS)
		g.quad(u, v, v + drop, u + drop, GRASS)
