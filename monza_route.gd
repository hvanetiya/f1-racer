extends RefCounted

# Metres along the clockwise Grand Prix circuit, measured from the control line.
const Data = preload("res://circuits.gd")
const HALF_WIDTH := 6.0
const KERB := 1.15
const LINE := Vector2(0, 300)
const CELL := 48.0
const SPIELBERG := 5
const SPA := 6
const RIDGE := 7
# Spa in race direction. La Source, the Eau Rouge compression, Raidillon,
# Kemmel, Les Combes, Bruxelles, Pouhon, Stavelot and the Bus Stop.
const SPA_PROFILE := [
	Vector3(0, 0, 0), Vector3(180, 0, 0), Vector3(260, -1, -0.03),
	Vector3(430, -12, -0.085), Vector3(750, -36, -0.057),
	Vector3(855, -40, -0.03), Vector3(901, -41, 0),
	Vector3(974, -33, 0.164), Vector3(1097, -12, 0.17),
	Vector3(1175, -2, 0.055), Vector3(1330, 6, 0.061),
	Vector3(1900, 45, 0.062), Vector3(2230, 61.2, 0),
	Vector3(2370, 59, -0.016), Vector3(2510, 56, -0.039),
	Vector3(2910, 28, -0.057), Vector3(3190, 16, -0.028),
	Vector3(3590, -6, -0.04), Vector3(3970, -16, -0.015),
	Vector3(4360, -23, -0.024), Vector3(4790, -35, -0.01),
	Vector3(4970, -36, 0), Vector3(5440, -26, 0.036),
	Vector3(5960, -9, 0.015), Vector3(6310, -6, 0.018),
	Vector3(6600, 1, 0), Vector3(6820, 0, 0), Vector3(7004, 0, 0)
]
# Approximate distance, altitude above grid, gradient. Hermite interpolation
# keeps the road tangent continuous through the crests and across the line.
const PROFILE := [
	Vector3(0, 0, 0), Vector3(124, 0, 0), Vector3(235, 7, 0.10),
	Vector3(345, 14, 0), Vector3(566, 10, 0), Vector3(875, 28, 0.044),
	Vector3(1080, 43, 0.11), Vector3(1230, 60, 0.12), Vector3(1310, 65, 0),
	Vector3(1550, 49, -0.091), Vector3(1810, 34, -0.025), Vector3(2110, 19, -0.04),
	Vector3(2330, 12, 0), Vector3(2660, 21, 0.028), Vector3(3010, 30, 0),
	Vector3(3460, 25, -0.018), Vector3(3650, 17, -0.072),
	Vector3(3875, 3, -0.027), Vector3(4110, 0, 0), Vector3(4318, 0, 0)
]

# Entry and exit distances for kerbs, run-off and gravel.
# Positive side = right. Gravel goes on the outside of the bend.
const CORNERS := [
	[894, 942, -1], [942, 1014, 1], [1290, 1770, -1],
	[2091, 2142, 1], [2142, 2211, -1],
	[2442, 2637, -1], [2802, 2931, -1],
	[3882, 3972, 1], [3972, 4068, -1], [4068, 4200, 1],
	[5040, 5520, -1],
]

var id := 0
var length: float
var step: float
var count: int
var gates := PackedFloat32Array()
var braking := []
var stands := []
var title := "Monza"
var key_name := "monza"
var center := PackedVector2Array()
var right := PackedVector2Array()
var rail := PackedVector2Array() # Left and right offsets, both positive.
var gravel := PackedInt32Array()
var banking := PackedFloat32Array()
var altitude := PackedFloat32Array()
var _path := Curve2D.new()
var _cells := {}


func _init(selection := 0) -> void:
	id = selection
	if id == RIDGE:
		title = "Cape Ridge"
		key_name = "cape_ridge"
		length = 5460.0
	else:
		title = Data.NAMES[id]
		key_name = Data.IDS[id]
		length = Data.LENGTHS[id]
	count = roundi(length / 3)
	step = length / count
	_path.bake_interval = 0.5
	if id == RIDGE:
		# Integrate a smooth heading wave. Opposite halves cancel exactly.
		var p := LINE
		for i in count:
			_path.add_point(p)
			var t := TAU * (i+0.5) / count
			# Linked reverse bends, long sweepers and two fast banked hooks.
			var angle := t - 0.81*sin(2*t) + 0.22*sin(4*t) + 0.18*sin(6*t) - 0.12*sin(8*t)
			p += Vector2(sin(angle),-cos(angle))*step
		_path.add_point(LINE)
	elif id == 0:
		_monza()
	else:
		var points: Array = Data.POINTS[id]
		for i in range(0, points.size(), 2):
			_path.add_point(Vector2(points[i], points[i + 1]) + LINE)
		_path.add_point(LINE)
	_sample()
	if id == 0:
		for turn in CORNERS:
			gates.append(turn[0])
	else:
		for i in range(1, 17):
			gates.append(length * i / 17.0)


func _monza() -> void:
	# Hand-fitted cubic curves in the XZ plane. The start straight faces -Z.
	_path.bake_interval = 0.5
	_path.add_point(LINE)

	# Timing line to the end of the pit straight
	_to(Vector2(0, 0), Vector2(0, -300), Vector2(0, -608))

	# T1–2 · Variante del Rettifilo
	_to(Vector2(0, -617), Vector2(7, -624), Vector2(16, -624))
	_to(Vector2(19, -624), Vector2(22, -624), Vector2(25, -624))
	_to(Vector2(37, -624), Vector2(45, -636), Vector2(41, -648))

	# T3 · Curva Grande (Biassono)
	_to(Vector2(29, -684), Vector2(0, -750), Vector2(0, -806))
	_to(Vector2(0, -850), Vector2(0, -890), Vector2(0, -935))
	_to(Vector2(0, -1096), Vector2(144, -1220), Vector2(319, -1249))
	_to(Vector2(433, -1268), Vector2(547, -1287), Vector2(661, -1306))

	# T4–5 · Variante della Roggia
	_to(Vector2(674, -1308.17), Vector2(678, -1316), Vector2(681, -1329))
	_to(Vector2(684, -1342), Vector2(689, -1348), Vector2(703, -1353))

	# T6–7 · Lesmo
	_to(Vector2(786, -1382.64), Vector2(908, -1436), Vector2(972, -1460))
	_to(Vector2(1019, -1477.625), Vector2(1067, -1458), Vector2(1077, -1405))
	_to(Vector2(1091, -1330.8), Vector2(1105, -1256.6), Vector2(1119, -1182.4))
	_to(Vector2(1123, -1161.2), Vector2(1118, -1146), Vector2(1099, -1133.3))

	# Serraglio
	_to(Vector2(1006, -1071.14), Vector2(913, -1009), Vector2(820, -947))
	_to(Vector2(771, -914.33), Vector2(742, -880.28), Vector2(702, -838))
	_to(Vector2(583, -712.2), Vector2(464, -586.4), Vector2(345, -460.6))

	# T8–10 · Variante Ascari
	_to(Vector2(326, -440.5), Vector2(323, -431), Vector2(331, -402))
	_to(Vector2(345, -351.25), Vector2(320, -310), Vector2(295, -290))
	_to(Vector2(277, -275.6), Vector2(274, -266), Vector2(273, -226))

	# Back straight and T11 · Parabolica, opening out onto the pit straight
	_to(Vector2(265.5, 74), Vector2(258, 374), Vector2(250.5, 674))
	_to(Vector2(249, 734), Vector2(215, 780), Vector2(166, 780))
	_to(Vector2(80, 780), Vector2(0, 688), Vector2(0, 581))
	_to(Vector2(0, 500), Vector2(0, 400), Vector2(0, 300))


func _sample() -> void:
	var baked := _path.get_baked_length()

	for i in count:
		var p := _path.sample_baked(baked * i / count) - LINE

		center.append(p)
	if id != 0:
		# Smooth the source polyline, then restore even arc-length spacing.
		for pass_index in 4:
			var smoothed := center.duplicate()
			for i in count:
				smoothed[i] = (center[i - 2] + center[i - 1] + center[i] + center[(i + 1) % count] + center[(i + 2) % count]) / 5
			center = smoothed
		var curve := Curve2D.new()
		curve.bake_interval = 1.0
		for point in center:
			curve.add_point(point)
		curve.add_point(center[0])
		for i in count:
			center[i] = curve.sample_baked(curve.get_baked_length() * i / count) - curve.get_point_position(0)
	var perimeter := 0.0
	for i in count:
		perimeter += center[i].distance_to(center[i - 1])
	# Normalise the actual polygon length, including the closing segment.
	for i in count:
		center[i] *= length / perimeter
		var cell := Vector2i((center[i] / CELL).floor())
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var key := cell + Vector2i(dx, dz)
				if not _cells.has(key):
					_cells[key] = []
				_cells[key].append(i)

	for i in count:
		var tangent := (center[(i + 1) % count] - center[i - 1]).normalized()
		right.append(Vector2(-tangent.y, tangent.x))
		altitude.append(_elevation(i * step))
		if id == RIDGE:
			gravel.append(0)
			rail.append(Vector2(10,10))
			var turn := curvature(i,14)
			var ramp := smoothstep(65,230,minf(i*step,length-i*step))
			banking.append(clampf(turn*99,-0.46,0.46)*ramp)
		elif id == 0:
			_set_runoff(i * step)
		else:
			_corner(i)


func curvature(i: int, span := 3) -> float:
	var entry := center[i] - center[i - span]
	var exit := center[(i + span) % count] - center[i]
	return entry.angle_to(exit) / (span * step)


func _corner(i: int) -> void:
	var bend := curvature(i)
	var side := -signi(roundi(bend * 1000.0)) if absf(bend) > 0.003 else 0
	gravel.append(side)
	var extra := 11.0 * smoothstep(0.003, 0.019, absf(bend))
	var inner := clampf(0.87 / maxf(absf(curvature(i, 1)), 0.001), 8.0, 13.0)
	rail.append(Vector2(13 + extra, inner) if bend > 0 else Vector2(inner, 13 + extra))
	if absf(bend) > 0.014 and (braking.is_empty() or i * step - braking[-1][0] > 320):
		braking.append([i * step, side])


func bank(metres: float) -> float:
	if banking.is_empty():
		return 0.0
	var sample := wrapf(metres,0,length)/step
	var i := floori(sample)
	return lerpf(banking[i],banking[(i+1)%count],sample-i)


func height(metres: float) -> float:
	var sample := wrapf(metres, 0, length) / step
	var i := floori(sample)
	return lerpf(altitude[i], altitude[(i + 1) % count], sample - i)


func _elevation(metres: float) -> float:
	if id == RIDGE:
		var t := TAU * metres / length
		return 16.0*(1.0-cos(3*t)) + 5.0*(1.0-cos(7*t)) + 8.0*(1.0-cos(t))
	if id == SPIELBERG or id == SPA:
		var profile := SPA_PROFILE if id == SPA else PROFILE
		for i in range(1, profile.size()):
			var b: Vector3 = profile[i]
			if metres <= b.x:
				var a: Vector3 = profile[i - 1]
				var span := b.x - a.x
				var t := (metres - a.x) / span
				return lerpf(a.y, b.y, smoothstep(0, 1, t)) + span * t * (1 - t) * ((1 - t) * a.z - t * b.z)
	if id != 4:
		return 0.0
	# Suzuka's back straight crosses above the Degner exit.
	return 8.0 * (1.0 - smoothstep(32, 215, absf(metres - 4695)))


func _to(handle_out: Vector2, handle_in: Vector2, end: Vector2) -> void:
	var last := _path.point_count - 1
	_path.set_point_out(last, handle_out - _path.get_point_position(last))
	_path.add_point(end, handle_in - end)


func _set_runoff(metres: float) -> void:
	var side := 0
	var offsets := Vector2(13, 13)
	for turn in CORNERS:
		if metres >= turn[0] and metres < turn[1]:
			side = turn[2]
		# Taper the rail back in before the inside of the next chicane.
		var margin := minf(metres - turn[0], turn[1] - metres)
		var extra := 10.0 if turn[1] - turn[0] < 100 else 20.0
		var width := extra * smoothstep(0.0, 0.45 * (turn[1] - turn[0]), margin)
		if turn[2] < 0:
			offsets.x += width
		else:
			offsets.y += width
	rail.append(offsets)
	gravel.append(side)


func point(metres: float, offset := 0.0) -> Vector3:
	var sample := wrapf(metres, 0, length) / step
	var i := floori(sample)
	return at(i, offset).lerp(at(i + 1, offset), sample - i)


func direction(metres: float) -> Vector3:
	return (point(metres + 1.5) - point(metres - 1.5)).normalized()


func at(i: int, offset := 0.0, height := 0.0) -> Vector3:
	i = posmod(i, count)
	var p := center[i] + right[i] * offset
	if id == RIDGE:
		height -= offset*tan(banking[i])
	return Vector3(p.x, height + altitude[i], p.y)


func axes(i: int) -> Basis:
	var r := right[posmod(i, count)]
	return Basis(Vector3(r.x, 0, r.y), Vector3.UP, Vector3(-r.y, 0, r.x))


# Nearest segment and fraction. Only search centre samples in adjacent grid cells.
func locate(pos: Vector2, last_metres := -1.0) -> float:
	var key := Vector2i((pos / CELL).floor())
	var nearest := 0
	var best := INF
	# Some scenery queries land farther from the circuit than a driving cell.
	var candidates: Array = _cells[key] if _cells.has(key) else range(count)
	for i in candidates:
		if id == 4 and last_metres >= 0 and absf(wrapf(i * step - last_metres, -length / 2, length / 2)) > 1600:
			continue
		var d := pos.distance_squared_to(center[i])
		if d < best:
			best = d
			nearest = i
	var sample := float(nearest)
	for i in range(nearest - 1, nearest + 1):
		var edge := center[(i + 1) % count] - center[i]
		var t := clampf((pos - center[i]).dot(edge) / edge.length_squared(), 0, 1)
		var d := pos.distance_squared_to(center[i] + edge * t)
		if d < best:
			best = d
			sample = i + t
	return wrapf(sample, 0.0, count)
