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
var chase := preload("res://chase_camera.gd").new()


func _ready() -> void:
	add_child(sound)
	if circuit is CircuitTrack:
		_daylight(circuit.high_quality, circuit.selection)
		if circuit.high_quality:
			chase.install_edges($HUD)
		add_child(race)
		race.setup(circuit.route, car, circuit.line)
		timing.setup(circuit.route, race)
		controls.throttle_pressed.connect(_try_launch)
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


func _notification(what: int) -> void:
	if not is_node_ready() or not is_instance_valid(circuit) or not circuit is CircuitTrack:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_pause()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if OS.has_feature("android"):
			_set_paused(true)


func _try_launch() -> void:
	if not paused and circuit is CircuitTrack:
		race.request_launch()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and event.keycode in [KEY_W, KEY_UP]:
		_try_launch()
	if event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_P]:
		_pause()


func _restart() -> void:
	_set_paused(false)
	controls.reset()
	race.reset()
	sound.reset_grid()
	circuit.distance = circuit.route.length + race.progress
	circuit.check_rail(car, 0.0)
	timing.reset(circuit.distance)
	_process(0.0)


func _physics_process(delta: float) -> void:
	if paused:
		return
	var gas := maxf(controls.get_throttle_input(), float(Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)))
	if circuit is CircuitTrack:
		if race.finished:
			_set_paused(true)
			return
		if race.countdown > 0.0:
			if race.tick_grid(delta, gas > 0):
				if race.countdown == 0:
					sound.go.play()
				else:
					sound.light.play()
			sound.mix(car, delta, false)
			timing.queue_redraw()
			return
	var steering := controls.get_steering_input(delta)
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		steering -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		steering += 1.0
	var brake := maxf(controls.get_brake_input(), float(Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)))
	var pedals := Vector2(gas, brake)
	if circuit is CircuitTrack:
		steering = race.steering(steering, delta)
		pedals = race.pedals(gas, brake)
		pedals.x *= race.launch_power()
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
	if circuit is CircuitTrack:
		chase.follow(camera, car, circuit.route, circuit.distance, delta)
	else:
		chase.follow(camera, car, null, 0, delta)


func _daylight(high: bool, track: int) -> void:
	var viewport := get_viewport()
	# Cap 3D pixel count on QHD phones. HUD and steering stay native.
	var pixels := viewport.get_visible_rect().size * viewport.get_screen_transform().get_scale()
	var scale := sqrt(2550000.0 / maxf(1.0, pixels.x * pixels.y))
	viewport.scaling_3d_scale = minf(scale, 1.0) if high else minf(0.70, scale * 0.72)
	viewport.msaa_3d = Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED
	camera.far = 480.0 if high else 215.0
	var sun: DirectionalLight3D = $Sun
	sun.rotation_degrees = Vector3([-39, -54, -45, -31, -38, -29, -24][track], 51, 0)
	sun.light_energy = 1.34
	sun.light_color = Color(["fff0d9", "fff4df", "fff1de", "ffdaa7", "fff1db", "ffe6bc", "ffe3be"][track])
	RenderingServer.directional_shadow_atlas_set_size(2048 if high else 1024, true)
	sun.directional_shadow_max_distance = 62.0 if high else 23.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if high else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_blur = 1.3 if high else 0.7
	sun.shadow_bias = 0.05
	var env: Environment = $Daylight.environment
	env.ambient_light_color = Color("#d9e3f5")
	env.ambient_light_energy = 0.46
	env.fog_density = 0.00128 if high else 0.0035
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
	sky.set_shader_parameter("hills", [0.075, 0.13, 0.09, 0.055, 0.10, 0.245, 0.18][track])
	if track == 6:
		sky.set_shader_parameter("horizon", Color("#ffdeb9"))
		sky.set_shader_parameter("zenith", Color("#285988"))
		sun.rotation_degrees.y = 153
		env.fog_light_color = Color("#e4d9c7")
	elif track == 3:
		sky.set_shader_parameter("horizon", Color("#ffd5ab"))
		sky.set_shader_parameter("zenith", Color("#32588e"))
	env.sky.sky_material = sky
