extends MultiMeshInstance3D

const RacingLine = preload("res://racing_line.gd")
const Geometry = preload("res://geometry.gd")
const COUNT := 62 # About 180 m of road in one draw call.
const CLEAR := Color("#24ef98")
const LIFT := Color("#ffc12b")
const BRAKE := Color("#ff3446")

var line: RacingLine
var current := CLEAR
var _first := -1
var _speed := -1.0


func _init(plan: RacingLine) -> void:
	name = "RacingGuide"
	line = plan
	var g := Geometry.new()
	var nose := Vector3(0, 0, -1.35)
	var tail := Vector3(0, 0, 0.15)
	var left := Vector3(-0.68, 0, -0.27)
	var right := Vector3(0.68, 0, -0.27)
	g.quad(left + Vector3.BACK * 1.5, tail, nose, left, Color.WHITE)
	g.quad(tail, right + Vector3.BACK * 1.5, right, nose, Color.WHITE)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = g.mesh(material)
	multimesh.instance_count = COUNT
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# Advance the window only when crossing a sample. Use the actual sloped
# road at Suzuka so the arrows follow the correct level at the crossover.
func refresh(distance: float, speed: float) -> void:
	var route := line.route
	var first := posmod(roundi(distance / route.step), route.count)
	if first == _first and absf(speed - _speed) < 0.25:
		return
	current = cue(first, speed)
	for slot in COUNT:
		var i := (first + slot) % route.count
		if first != _first:
			var next := (i + 1) % route.count
			var a := route.at(i, line.offset[i], 0.04)
			var b := route.at(next, line.offset[next], 0.04)
			var axes := Basis.looking_at(b - a)
			axes.z *= a.distance_to(b) / 3.0
			multimesh.set_instance_transform(slot, Transform3D(axes, (a + b) * 0.5))
		multimesh.set_instance_color(slot, cue(i, speed))
	_first = first
	_speed = speed


func cue(i: int, speed: float) -> Color:
	var route := line.route
	var preview := roundi(speed * 0.5 / route.step)
	if speed >= line.brake_limit[i]:
		return BRAKE
	if speed >= minf(line.brake_limit[i] * 0.95, line.brake_limit[(i + preview) % route.count]):
		return LIFT
	return CLEAR
