extends Node3D

signal exit_requested
var paused := false
var aids_panel: Control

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
		_daylight(circuit.high_quality, circuit.selection)
		add_child(race)
		race.setup(circuit.route, car, circuit.line)
		timing.setup(circuit.route, race)
		timing.restart_requested.connect(_restart)
		timing.toggle_requested.connect(_pause)
		timing.menu_requested.connect(exit_requested.emit)
		_restart()
	else:
		race.free()
		_process(0.0)


func _pause() -> void:
	if aids_panel and aids_panel.visible:
		return
	if circuit is CircuitTrack and not race.finished:
		_set_paused(not paused)


func _set_paused(value: bool) -> void:
	paused = value
	race.auto_armed = false
	controls.reset()
	timing.show_overlay(value)
	for voice in sound.get_children():
		voice.stream_paused = value
	race.auto_armed = false


func _notification(what: int) -> void:
	if not is_node_ready() or not is_instance_valid(circuit) or not circuit is CircuitTrack:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_pause()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if OS.has_feature("android"):
			_set_paused(true)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_P]:
		_pause()


func _restart() -> void:
	_set_paused(false)
	controls.reset()
	race.reset()
	circuit.distance = circuit.route.length + race.progress
	_camera_yaw = 0.0
	_pullback = 0.0
	circuit.check_rail(car, 0.0)
	timing.reset(circuit.distance)
	_process(0.0)


func _physics_process(delta: float) -> void:
	if paused:
		return
	if circuit is CircuitTrack:
		if race.finished:
			_set_paused(true)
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
	var gas := maxf(controls.get_throttle_input(), float(Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)))
	var brake := maxf(controls.get_brake_input(), float(Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)))
	var pedals := Vector2(gas, brake)
	if circuit is CircuitTrack:
		steering = race.steering(steering, delta)
		pedals = race.pedals(gas, brake)
	car.set_controls(steering, pedals.x, pedals.y)
	car.advance(delta)
	circuit.check_rail(car, delta)
	if circuit is CircuitTrack:
		timing.advance(circuit.distance, delta)
		race.update(circuit.distance, delta, timing.lap > race.laps)
	sound.mix(car, delta, true)


func _process(delta: float) -> void:
	if paused:
		return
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


func _daylight(high: bool, track: int) -> void:
	var viewport := get_viewport()
	var mobile := OS.has_feature("android")
	viewport.scaling_3d_scale = (0.9 if mobile else 1.0) if high else 0.70
	viewport.msaa_3d = Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED
	camera.far = 335.0 if high else 215.0
	var sun: DirectionalLight3D = $Sun
	sun.rotation_degrees = Vector3([-39, -54, -45, -31, -38][track], 51, 0)
	sun.light_energy = 1.34
	sun.light_color = Color(["fff0d9", "fff4df", "fff1de", "ffdaa7", "fff1db"][track])
	sun.directional_shadow_max_distance = 52.0 if high else 23.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if high else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_blur = 1.3 if high else 0.7
	sun.shadow_bias = 0.05
	var env: Environment = $Daylight.environment
	env.ambient_light_color = Color("#d9e3f5")
	env.ambient_light_energy = 0.46
	env.fog_density = 0.00165 if high else 0.0035
	env.fog_light_color = Color("#e6dbc9" if track == 3 else "#cfdfeb")
	var noise := FastNoiseLite.new()
	noise.seed = 83 + track
	noise.frequency = 0.024
	noise.fractal_octaves = 5
	var cloud := NoiseTexture2D.new()
	cloud.width = 256
	cloud.height = 256
	cloud.seamless = true
	cloud.noise = noise
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://sky.gdshader")
	sky.set_shader_parameter("weather", cloud)
	sky.set_shader_parameter("hills", [0.075, 0.13, 0.09, 0.055, 0.10][track])
	if track == 3:
		sky.set_shader_parameter("horizon", Color("#ffd5ab"))
		sky.set_shader_parameter("zenith", Color("#32588e"))
	env.sky.sky_material = sky
