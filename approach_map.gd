extends RefCounted

# Perspective projection of a moving strip of the actual 3D course. One
# indexed canvas mesh keeps the background transparent without another camera.
const Race = preload("res://race.gd")
const CENTER := Vector2(156, 540)
const BACK := 16.0
const AHEAD := 248.0
const SAMPLES := 67
const SECTION := [-6.0, -5.0, 5.0, 6.0, 6.0]
const TINT := [Color.WHITE, Color("#fafcff"), Color("#d8e8fa"), Color.WHITE, Color("#547291")]
const PLAYER := Color("#ffce18")
const OPPONENT := Color("#ff343d")

var _origin: Vector3
var _forward: Vector3
var _right: Vector3
var _vertices := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func _init() -> void:
	var n := SECTION.size()
	_vertices.resize(SAMPLES * n)
	_colors.resize(SAMPLES * n)
	for i in SAMPLES - 1:
		for j in n - 1:
			var k := i * n + j
			_indices.append_array(PackedInt32Array([k, k+1, k+n, k+n, k+1, k+n+1]))


func _project(point: Vector3, metres: float) -> Vector2:
	var local := point - _origin
	var depth := local.dot(_forward)
	# Compress the far end, including the return leg of a hairpin.
	var scale := 3.45 / (1.0 + maxf(-18.0, metres * 0.45 + depth * 0.55) * 0.011)
	return CENTER + scale * Vector2(local.dot(_right), -0.69 * depth - local.y * 0.65)


func _opacity(pos: Vector2, distance: float) -> float:
	var edge := 1.0 - smoothstep(104, 132, absf(pos.x - CENTER.x))
	var end := 1.0 - smoothstep(160, AHEAD, distance)
	return edge * end * (1.0 - smoothstep(565, 584, pos.y))


func render(canvas: Control, race: Race, station: float) -> void:
	var route := race.route
	_origin = route.point(station)
	_forward = route.point(station + 6) - route.point(station - 6)
	_forward.y = 0
	_forward = _forward.normalized()
	_right = _forward.cross(Vector3.UP)
	for i in SAMPLES:
		var d := lerpf(-BACK, AHEAD, float(i) / (SAMPLES - 1))
		var p := route.point(station + d)
		var across := (route.point(station + d, 1.0) - p).normalized()
		var opacity := _opacity(_project(p, d), d) * smoothstep(-BACK, -8, d)
		for j in SECTION.size():
			var k := i * SECTION.size() + j
			var local := p + across * float(SECTION[j])
			var pos := _project(local, d)
			if j == 4:
				pos += Vector2(1.0, 4.0) * (1.0 - smoothstep(-BACK, AHEAD, d))
			_vertices[k] = pos
			_colors[k] = Color(TINT[j], opacity * (0.84 if j in [1, 2] else 1.0))
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(), _indices, _vertices, _colors)
	for rival in race.rivals:
		var d := race.gap(race.progress, rival.progress)
		if rival.finished or d < -12.0 or d >= AHEAD:
			continue
		var point := route.point(station + d, rival.lane)
		var pos := _project(point, d)
		var opacity := _opacity(pos, d) * smoothstep(-13, -7, d)
		if opacity > 0.01:
			var nose := _project(point - rival.current.basis.z * 2, d + 2)
			_arrow(canvas, pos, nose - pos, Color(OPPONENT, opacity), lerpf(10, 5, smoothstep(0, 140, d)))
	var player := race.player
	var lane := clampf((player.position - _origin).dot(_right), -5.4, 5.4)
	var facing := Vector3(sin(player.heading), 0, -cos(player.heading))
	_arrow(canvas, CENTER + Vector2(lane * 3.45, 0), Vector2(facing.dot(_right), -facing.dot(_forward)), PLAYER, 14)


func _arrow(canvas: Control, center: Vector2, direction: Vector2, color: Color, radius: float) -> void:
	var nose := direction.normalized()
	var wing := nose.orthogonal() * 0.74
	for outline in [true, false]:
		var r := radius + 2.4 if outline else radius
		var c := Color("#111b2b", color.a * 0.86) if outline else color
		var p := center + Vector2.DOWN * (1.5 if outline else 0.0)
		canvas.draw_colored_polygon(PackedVector2Array([p + nose*r, p + (wing - nose*0.82)*r,
			p - nose*r*0.48, p - (wing + nose*0.82)*r]), c)
