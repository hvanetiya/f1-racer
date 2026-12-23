extends Node3D

const RaceCar = preload("res://car.gd")
const RaceControls = preload("res://controls.gd")
const CircuitTrack = preload("res://monza.gd")

@onready var car: RaceCar = $Car
@onready var circuit := $Circuit
@onready var timing := $HUD/Timing
@onready var camera: Camera3D = $ChaseCamera
@onready var controls: RaceControls = $HUD/Controls

var sound := preload("res://race_audio.gd").new()
var race := preload("res://race.gd").new()
var _camera_yaw := 0.0
var _pullback := 0.0


func _ready() -> void:
	add_child(sound)
	camera.fov = RaceCar.CAMERA_FOV
	if circuit is CircuitTrack:
		add_child(race)
		race.setup(circuit.route, car)
		timing.setup(circuit.route, race)
		timing.restart_requested.connect(_restart)
		_restart()
	else:
		race.free()
		_process(0.0)


func _restart() -> void:
	controls.reset()
	race.reset()
	circuit.distance = circuit.route.length + race.progress
	_camera_yaw = 0.0
	_pullback = 0.0
	circuit.check_rail(car, 0.0)
	timing.reset(circuit.distance)
	_process(0.0)


func _physics_process(delta: float) -> void:
	if circuit is CircuitTrack:
		if race.finished:
			sound.mix(car, delta, false)
			return
		if race.countdown > 0.0:
			race.countdown = maxf(0.0, race.countdown - delta)
			sound.mix(car, delta, false)
			timing.queue_redraw()
			return
	var steering := controls.get_steering_input(delta)
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		steering -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		steering += 1.0

	car.set_controls(
		clampf(steering, -1.0, 1.0),
		maxf(controls.get_throttle_input(), float(Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W))),
		maxf(controls.get_brake_input(), float(Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)))
	)
	car.advance(delta)
	circuit.check_rail(car, delta)
	if circuit is CircuitTrack:
		timing.advance(circuit.distance, delta)
		race.update(circuit.distance, delta, timing.lap > race.laps)
	sound.mix(car, delta, true)


func _process(delta: float) -> void:
	var alpha := Engine.get_physics_interpolation_fraction()
	if circuit is CircuitTrack:
		if race.finished:
			alpha = 1.0
		race.present(alpha)
	car.present(alpha)
	if circuit is CircuitTrack and circuit.route.id == 4:
		var slope: Vector3 = circuit.route.direction(circuit.distance)
		var facing := Vector3.FORWARD.rotated(Vector3.UP, car.model.rotation.y)
		car.model.rotation.x = asin(slope.y) * facing.dot(slope)
	var blend := 1.0 - exp(-RaceCar.CAMERA_RESPONSE * delta)
	_camera_yaw = lerp_angle(_camera_yaw, car.model.rotation.y, blend)
	var behind := Vector3.BACK.rotated(Vector3.UP, _camera_yaw)
	_pullback = lerpf(_pullback, minf(car.velocity.length() / 95.0, 1.0), 1.0 - exp(-3.0 * delta))
	camera.position = car.model.global_position + behind * (RaceCar.CAMERA_DISTANCE + _pullback)
	camera.position.y += RaceCar.CAMERA_HEIGHT + 0.42 * _pullback
	camera.rotation = Vector3(RaceCar.CAMERA_PITCH, _camera_yaw, 0)
