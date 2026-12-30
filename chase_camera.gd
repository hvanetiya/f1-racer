extends RefCounted

const Route = preload("res://monza_route.gd")
var _yaw := 0.0
var _speed := 0.0
var _pitch := 0.0
var _turn := 0.0
var _braking := 0.0
var _edges: Array[ColorRect] = []
var allow_blur := true
var _blur: ShaderMaterial


# Only the two outer strips sample the screen. Draw them before the HUD.
func install_edges(layer: CanvasLayer) -> void:
	_blur = ShaderMaterial.new()
	_blur.shader = preload("res://speed_edges.gdshader")
	for left in [0.0, 0.75]:
		var edge := ColorRect.new()
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		edge.material = _blur
		edge.hide()
		layer.add_child(edge)
		layer.move_child(edge, 0)
		edge.anchor_left = left
		edge.anchor_right = left + 0.25
		edge.anchor_bottom = 1.0
		_edges.append(edge)


func follow(camera: Camera3D, car: RaceCar, route: Route, distance: float, dt: float) -> void:
	var snap := dt == 0.0
	var follow_rate := 1.0 if snap else 1.0 - exp(-RaceCar.CAMERA_RESPONSE * dt)
	var settle := 1.0 if snap else 1.0 - exp(-5.0 * dt)
	var velocity := car.velocity.length()
	var speed := smoothstep(4.0, 88.0, velocity)
	var heading := car.model.rotation.y
	var forward := Vector3.FORWARD.rotated(Vector3.UP, heading)
	var turn := clampf(car.acceleration.y / 36.0, -1, 1)
	var bend := 0.0
	var slope := 0.0
	if route:
		# Only look into bends ahead when travelling along the course. Don't
		# swing towards the racing line while the driver is making a pass.
		var here := route.direction(distance)
		var next := route.direction(distance + 9.0 + velocity * 0.42)
		var aligned := smoothstep(0.65, 0.96, forward.dot(here)) * smoothstep(5, 20, velocity)
		bend = clampf(here.signed_angle_to(next, Vector3.UP), -0.62, 0.62) * aligned
		slope = (here.y * 0.8 + next.y * 0.2) * forward.dot(here)
	_speed = lerpf(_speed, speed, settle)
	_turn = lerpf(_turn, turn, settle)
	_braking = lerpf(_braking, clampf(-car.acceleration.x / 33.0, 0, 1), settle)
	_pitch = lerpf(_pitch, slope, follow_rate)
	_yaw = lerp_angle(_yaw, heading + bend * 0.29, follow_rate)
	# Keep the car in the lower third. Rise under braking to reveal the
	# apex, then drop and widen smoothly as the driver builds speed.
	var boom := _yaw - 0.135 * _turn
	var height := lerpf(RaceCar.CAMERA_HEIGHT, RaceCar.FAST_HEIGHT, _speed) + 0.52 * _braking + absf(_turn) * 0.16
	var reach := RaceCar.CAMERA_DISTANCE - 0.81 * _speed + 0.12 * _braking
	var behind := Vector3.BACK.rotated(Vector3.UP, boom)
	camera.position = car.model.global_position + behind * reach
	camera.position.y += height - _pitch * reach
	camera.position += Vector3.RIGHT.rotated(Vector3.UP,boom)*sin(car.road_bank)*height*0.55
	camera.fov = lerpf(RaceCar.CAMERA_FOV, RaceCar.FAST_FOV, _speed) - 2.0 * _braking
	# Project the rear diffuser to a fixed safe margin as the lens changes.
	var half_fov := deg_to_rad(camera.fov) * 0.5
	var framing := atan((RaceCar.CAMERA_FRAMING * 2.0 - 1.0) * tan(half_fov))
	var pitch := framing - atan2(height, reach - 2.3)
	camera.rotation = Vector3(pitch + _pitch, boom - 0.061 * _turn, _turn * 0.022 - car.road_bank*0.44)
	if _blur:
		var strength := smoothstep(0.32, 1.0, _speed) if allow_blur else 0.0
		for edge in _edges:
			edge.visible = strength > 0.01
		if strength > 0.01:
			_blur.set_shader_parameter("strength", strength)
