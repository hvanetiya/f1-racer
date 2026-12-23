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
const Graphics = preload("res://graphics.gd")
var graphics: Graphics
var _last_frame := 0
var _previous_cap := 60
var _applied_detail := 0
var chase := preload("res://chase_camera.gd").new()


func _ready() -> void:
	add_child(sound)
	if circuit is CircuitTrack:
		if not graphics:
			graphics = Graphics.new()
		_previous_cap = Engine.max_fps
		var viewport := get_viewport()
		graphics.begin(viewport.get_visible_rect().size * viewport.get_screen_transform().get_scale())
		Engine.max_fps = graphics.target
		timing.graphics = graphics
		_daylight(circuit.selection)
		_apply_graphics()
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
	_last_frame = 0
	graphics.reset_sample()
	race.auto_armed = false
	controls.reset()
	timing.show_overlay(value)
	for voice in sound.get_children():
		voice.stream_paused = value
	_last_frame = 0
	graphics.reset_sample()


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
		if delta > 0 and race.countdown == 0 and not race.finished:
			var now := Time.get_ticks_usec()
			if _last_frame > 0:
				var reading := graphics.measured
				if graphics.sample((now - _last_frame) / 1000000.0):
					_apply_graphics()
				if graphics.choices[4] and graphics.measured != reading:
					timing.queue_redraw()
			_last_frame = now
		race.present(alpha)
	car.present(alpha)
	if circuit is CircuitTrack:
		chase.follow(camera, car, circuit.route, circuit.distance, delta)
	else:
		chase.follow(camera, car, null, 0, delta)


func release_graphics() -> void:
	Engine.max_fps = _previous_cap
	get_viewport().scaling_3d_scale = 1.0
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED


func _apply_graphics() -> void:
	var level := graphics.detail
	var viewport := get_viewport()
	viewport.scaling_3d_scale = graphics.scale
	if _applied_detail == level:
		return
	_applied_detail = level
	viewport.msaa_3d = Viewport.MSAA_4X if level == 4 else (Viewport.MSAA_2X if level == 3 else Viewport.MSAA_DISABLED)
	camera.far = [0, 215, 320, 480, 610][level]
	chase.allow_blur = level >= 3
	var env: Environment = $Daylight.environment
	env.fog_density = [0, 0.0035, 0.0021, 0.00128, 0.00102][level]
	var sun: DirectionalLight3D = $Sun
	RenderingServer.directional_shadow_atlas_set_size(2048 if level >= 3 else 1024, true)
	sun.directional_shadow_max_distance = [0, 23, 36, 62, 84][level]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if level >= 3 else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_blur = 1.25 if level >= 3 else 0.7
	circuit.set_detail(level)


func _daylight(track: int) -> void:
	var sun: DirectionalLight3D = $Sun
	sun.rotation_degrees = Vector3([-39, -54, -45, -31, -38, -29, -24][track], 51, 0)
	sun.light_energy = 1.34
	sun.light_color = Color(["fff0d9", "fff4df", "fff1de", "ffdaa7", "fff1db", "ffe6bc", "ffe3be"][track])
	sun.shadow_bias = 0.05
	var env: Environment = $Daylight.environment
	env.ambient_light_color = Color("#d9e3f5")
	env.ambient_light_energy = 0.37
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.22
	env.tonemap_white = 5.0
	env.fog_light_color = Color("#e6dbc9" if track == 3 else "#cfdfeb")
	var noise := FastNoiseLite.new()
	noise.seed = 83 + track
	noise.frequency = 0.017
	noise.fractal_octaves = 5
	var cloud := NoiseTexture2D.new()
	cloud.width = 512
	cloud.height = 512
	cloud.seamless = true
	cloud.noise = noise
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://sky.gdshader")
	sky.set_shader_parameter("weather", cloud)
	sky.set_shader_parameter("hills", [0.075, 0.13, 0.09, 0.055, 0.10, 0.245, 0.18][track])
	if track == 6:
		sky.set_shader_parameter("horizon", Color("#d8e3e9"))
		sky.set_shader_parameter("zenith", Color("#1c5990"))
		sun.rotation_degrees.y = 153
		env.fog_light_color = Color("#cddcea")
	elif track == 3:
		sky.set_shader_parameter("horizon", Color("#ffd5ab"))
		sky.set_shader_parameter("zenith", Color("#32588e"))
	env.sky.sky_material = sky
