extends RefCounted

const Route = preload("res://monza_route.gd")
const Car = preload("res://car.gd")
const LIMIT := Route.HALF_WIDTH - 2.0 # Tyres, plus space for small steering errors.
const LATERAL := 0.78 # Leave grip available for braking and acceleration.

var route: Route
var offset := PackedFloat32Array()
var speed := PackedFloat32Array()
var brake_limit := PackedFloat32Array()
var seconds := INF
var traction := 1.0


func _init(path: Route, grip_factor := 1.0) -> void:
	traction = grip_factor
	route = path
	# Balance a wide, low-curvature line against a shorter, tighter lap.
	for tension in [0.0, 0.0004]:
		var candidate := _optimise(tension)
		var braking := PackedFloat32Array()
		var profile := _speeds(candidate, braking)
		var time := _lap_time(candidate, profile)
		if time < seconds:
			offset = candidate
			speed = profile
			brake_limit = braking
			seconds = time


func _positions(lanes: PackedFloat32Array) -> PackedVector2Array:
	var points := route.center.duplicate()
	for i in route.count:
		points[i] += route.right[i] * lanes[i]
	return points


# Signed inverse radius of the circle through three consecutive samples.
static func _curvature(a: Vector2, b: Vector2, c: Vector2) -> float:
	var ab := b - a
	var bc := c - b
	return 2.0 * ab.cross(bc) / maxf(0.001, ab.length() * bc.length() * a.distance_to(c))


# Projected relaxation of curvature differences. Start with broad turns,
# then refine the chicanes at full resolution. Wrap every pass over the seam.
func _optimise(tension: float) -> PackedFloat32Array:
	var lanes := PackedFloat32Array()
	lanes.resize(route.count)
	for span in [12, 6, 3, 1]:
		var n := ceili(float(route.count) / span)
		var indices := PackedInt32Array()
		var points := PackedVector2Array()
		var curve := PackedFloat32Array()
		curve.resize(n)
		for j in n:
			var i := roundi(float(j * route.count) / n)
			indices.append(i)
			points.append(route.center[i] + route.right[i] * lanes[i])
		for iteration in 10:
			for j in n:
				curve[j] = _curvature(points[j - 1], points[j], points[(j + 1) % n])
			for j in n:
				var i := indices[j]
				var next := (j + 1) % n
				var adjacent := (curve[j - 1] + curve[next]) * 0.5
				var spacing2 := points[j].distance_to(points[j - 1]) * points[j].distance_to(points[next])
				var pull := minf(0.25, tension * spacing2)
				var shift := (curve[j] * (1.0 + pull) - adjacent) * spacing2 * 0.18
				lanes[i] = clampf(lanes[i] + shift, -LIMIT, LIMIT)
				points[j] = route.center[i] + route.right[i] * lanes[i]
		# Seed the next finer grid by interpolating the lateral offsets.
		if span > 1:
			for j in n:
				var start := indices[j]
				var end := indices[j + 1] if j + 1 < n else route.count
				for k in range(start + 1, end):
					lanes[k] = lerpf(lanes[start], lanes[end % route.count], float(k - start) / (end - start))
	return lanes


# Work in squared speed so each step uses v² = u² + 2as. Start at the
# slowest apex, propagate braking backwards and available power forwards.
func _speeds(lanes: PackedFloat32Array, braking: PackedFloat32Array, factor := traction) -> PackedFloat32Array:
	var points := _positions(lanes)
	var v2 := PackedFloat32Array()
	var bends := PackedFloat32Array()
	var ds := PackedFloat32Array()
	var apex := 0
	var top: float = Car.GEARS.back()
	for i in route.count:
		var next := (i + 1) % route.count
		var k := absf(_curvature(points[i - 2], points[i], points[(i + 2) % route.count]))
		bends.append(k)
		ds.append(points[i].distance_to(points[next]))
		# v² / radius <= usable fraction of mechanical grip + aero load.
		var limit := Car.GRIP * factor * LATERAL / maxf(0.0001, k - Car.DOWNFORCE * factor * LATERAL)
		v2.append(minf(top * top, limit))
		if v2[i] < v2[apex]:
			apex = i
	for direction in [-1, 1]:
		var i := apex
		for step in route.count:
			var j: int = posmod(i + direction, route.count)
			var grip := (Car.GRIP + Car.DOWNFORCE * v2[i]) * factor
			var side := bends[i] * v2[i]
			var spare := sqrt(maxf(0.0, grip * grip - side * side))
			var drag := Car.ROLLING_DRAG + Car.AIR_DRAG * v2[i]
			var force := minf(Car.BRAKING, 0.78 * spare) + drag
			if direction > 0:
				var drive := minf(Car.DRIVE, Car.POWER / maxf(1.0, sqrt(v2[i])))
				force = minf(0.55 * spare, drive * 0.94) - drag
			var length := ds[j] if direction < 0 else ds[i]
			v2[j] = minf(v2[j], v2[i] + 2.0 * force * length)
			i = j
		if direction < 0:
			# Warnings depend on the approach speed, even after a slow exit.
			for k in route.count:
				braking.append(sqrt(v2[k]))
	for i in route.count:
		v2[i] = sqrt(v2[i])
	return v2


func _lap_time(lanes: PackedFloat32Array, profile: PackedFloat32Array) -> float:
	var points := _positions(lanes)
	var time := 0.0
	for i in route.count:
		time += 2.0 * points[i].distance_to(points[i - 1]) / (profile[i] + profile[i - 1])
	return time


func lane_at(distance: float) -> float:
	return _sample(offset, distance)


func brake_speed_at(distance: float) -> float:
	return _sample(brake_limit, distance)


func _sample(values: PackedFloat32Array, distance: float) -> float:
	var sample := wrapf(distance, 0, route.length) / route.step
	var i := floori(sample)
	return lerpf(values[i], values[(i + 1) % route.count], sample - i)
