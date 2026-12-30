extends RefCounted

# Project the centreline into the HUD. No track mesh or secondary camera.
const Race = preload("res://race.gd")
const CENTER := Vector2(167, 521)
const BACK := 16.0
const AHEAD := 254.0
const SAMPLES := 91
const PLAYER := Color("#ffce0b")
const OPPONENT := Color("#ff293e")
const OUTLINE := Color("#101c30")
var _origin: Vector3
var _forward: Vector3
var _right: Vector3
var _pitch: float
var _cos_pitch: float
var _bank_sin: float
var _bank_cos: float
var _zoom: float
var _vertices := PackedVector2Array()
var _colors := PackedColorArray()


func _init() -> void:
	_vertices.resize(SAMPLES)
	_colors.resize(SAMPLES)


func _camera(race: Race, station: float) -> void:
	var route := race.route
	var speed := smoothstep(8, 86, race.player.velocity.length())
	_origin = route.point(station)
	var tangent := route.point(station + 9) - route.point(station - 9)
	tangent.y = 0
	tangent = tangent.normalized()
	var side := tangent.cross(Vector3.UP)
	# A longer sight line at speed. Ease into bends using the course itself,
	# so neither gyro noise nor an abrupt lane change can spin the map.
	var look := route.point(station + 45 + 40 * speed) - _origin
	var bend := clampf(look.normalized().dot(side), -0.84, 0.84)
	_forward = (tangent + side * (0.19 * bend)).normalized()
	_right = _forward.cross(Vector3.UP)
	_bank_sin = sin(-0.17 * bend)
	_bank_cos = cos(-0.17 * bend)
	_pitch = lerpf(0.65, 0.50, speed)
	_cos_pitch = sqrt(1.0 - _pitch * _pitch)
	_zoom = lerpf(5.15, 6.25, speed)


func _project(point: Vector3, metres: float) -> Vector2:
	var local := point - _origin
	var depth := local.dot(_forward)
	# Perspective divide with a minimum depth on the return leg of hairpins.
	var distance := maxf(depth * _cos_pitch + local.y * _pitch, metres * 0.35)
	var scale := _zoom * 66.0 / maxf(44.0, 66.0 + distance)
	var screen := Vector2(local.dot(_right), -depth * _pitch - local.y * _cos_pitch)
	return CENTER + scale * Vector2(screen.x * _bank_cos - screen.y * _bank_sin,
		screen.y * _bank_cos + screen.x * _bank_sin)


func _opacity(pos: Vector2, distance: float) -> float:
	var edge := 1.0 - smoothstep(124, 162, absf(pos.x - CENTER.x))
	var end := 1.0 - smoothstep(174, AHEAD, distance)
	return edge * end * (1.0 - smoothstep(550, 582, pos.y)) * smoothstep(238, 286, pos.y)


func render(canvas: Control, race: Race, station: float) -> void:
	_camera(race, station)
	var route := race.route
	for i in SAMPLES:
		var d := lerpf(-BACK, AHEAD, float(i) / (SAMPLES - 1))
		var pos := _project(route.point(station+d),d)
		_vertices[i] = pos
		_colors[i] = Color(Color.WHITE, _opacity(pos,d)*smoothstep(-BACK,-9,d))
	canvas.draw_polyline_colors(_vertices,_colors,4.0,true)
	for rival in race.rivals:
		var d := race.gap(race.progress, rival.progress)
		if rival.finished or d < -13.0 or d >= AHEAD:
			continue
		var p := route.point(station + d)
		var pos := _project(p, d)
		var opacity := _opacity(pos, d) * smoothstep(-14, -8, d)
		if opacity > 0.05:
			var nose := _project(p - rival.current.basis.z * 2, d + 2)
			_arrow(canvas, pos, nose - pos, Color(OPPONENT, opacity), lerpf(7.5, 5.5, smoothstep(12, 150, d)))
	var player := race.player
	var forward := Vector3(sin(player.heading), 0, -cos(player.heading))
	_arrow(canvas, CENTER, _project(_origin + forward * 2, 2) - CENTER, PLAYER, 13)


func _arrow(canvas: Control, center: Vector2, direction: Vector2, color: Color, radius: float) -> void:
	var nose := direction.normalized()
	var wing := nose.orthogonal() * 0.79
	# Long pointed nose, swept wings and two differently lit faces.
	var under := center - nose * 0.9
	var r := radius + 3.0
	canvas.draw_colored_polygon(PackedVector2Array([under + nose*r*1.32, under + (wing - nose*0.83)*r,
		under - nose*r*0.46, under - (wing + nose*0.83)*r]), Color(OUTLINE, color.a))
	var tip := center + nose * radius * 1.26
	var tail := center - nose * radius * 0.29
	var left := center - (wing + nose*0.75) * radius
	var right := center + (wing - nose*0.75) * radius
	canvas.draw_colored_polygon(PackedVector2Array([tip, left, tail]), color.lightened(0.19))
	canvas.draw_colored_polygon(PackedVector2Array([tip, tail, right]), color)
