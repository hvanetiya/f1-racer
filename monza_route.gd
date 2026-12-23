extends RefCounted

# Metres along the clockwise Grand Prix circuit, measured from the control line.
const LENGTH := 5793.0
const STEP := 3.0
const COUNT := 1931
const HALF_WIDTH := 6.0
const KERB := 1.15
const LINE := Vector2(0, 300)
const CELL := 48.0

# Entry and exit distances for kerbs, run-off and gravel.
# Positive side = right. Gravel goes on the outside of the bend.
const CORNERS := [
	[894, 942, -1], [942, 1014, 1], [1290, 1770, -1],
	[2091, 2142, 1], [2142, 2211, -1],
	[2442, 2637, -1], [2802, 2931, -1],
	[3882, 3972, 1], [3972, 4068, -1], [4068, 4200, 1],
	[5040, 5520, -1],
]

var length := LENGTH
var step := STEP
var count := COUNT
var title := "Monza"
var key_name := "monza"
var center := PackedVector2Array()
var right := PackedVector2Array()
var rail := PackedVector2Array() # Left and right offsets, both positive.
var gravel := PackedInt32Array()
var _path := Curve2D.new()
var _cells := {}


func _init() -> void:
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

	var baked := _path.get_baked_length()
	var perimeter := 0.0
	for i in COUNT:
		var p := _path.sample_baked(baked * i / COUNT) - LINE
		if i > 0:
			perimeter += p.distance_to(center[-1])
		center.append(p)
	perimeter += center[-1].length()
	# Normalise the actual polygon length, including the closing segment.
	for i in COUNT:
		center[i] *= LENGTH / perimeter
		var cell := Vector2i((center[i] / CELL).floor())
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var key := cell + Vector2i(dx, dz)
				if not _cells.has(key):
					_cells[key] = []
				_cells[key].append(i)

	for i in COUNT:
		var tangent := (center[(i + 1) % COUNT] - center[i - 1]).normalized()
		right.append(Vector2(-tangent.y, tangent.x))
		_set_runoff(i * STEP)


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
	var sample := wrapf(metres, 0, LENGTH) / STEP
	var i := floori(sample)
	return at(i, offset).lerp(at(i + 1, offset), sample - i)


func direction(metres: float) -> Vector3:
	return (point(metres + 1.5) - point(metres - 1.5)).normalized()


func at(i: int, offset := 0.0, height := 0.0) -> Vector3:
	i = posmod(i, COUNT)
	var p := center[i] + right[i] * offset
	return Vector3(p.x, height, p.y)


func axes(i: int) -> Basis:
	var r := right[posmod(i, COUNT)]
	return Basis(Vector3(r.x, 0, r.y), Vector3.UP, Vector3(-r.y, 0, r.x))


# Nearest segment and fraction. Only search centre samples in adjacent grid cells.
func locate(pos: Vector2) -> float:
	var key := Vector2i((pos / CELL).floor())
	var nearest := 0
	var best := INF
	# Some scenery queries land farther from the circuit than a driving cell.
	var candidates: Array = _cells[key] if _cells.has(key) else range(COUNT)
	for i in candidates:
		var d := pos.distance_squared_to(center[i])
		if d < best:
			best = d
			nearest = i
	var sample := float(nearest)
	for i in range(nearest - 1, nearest + 1):
		var edge := center[(i + 1) % COUNT] - center[i]
		var t := clampf((pos - center[i]).dot(edge) / edge.length_squared(), 0, 1)
		var d := pos.distance_squared_to(center[i] + edge * t)
		if d < best:
			best = d
			sample = i + t
	return wrapf(sample, 0.0, COUNT)
