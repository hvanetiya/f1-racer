extends Node

# Fixed voices, preloaded samples and continuous gains avoid audio generation on the game thread.
var engine: AudioStreamPlayer
var wind: AudioStreamPlayer
var light: AudioStreamPlayer
var go: AudioStreamPlayer
var kerb: AudioStreamPlayer
var crash: AudioStreamPlayer
var shift: AudioStreamPlayer
var _previous_gear := 1
var _cooldown := 0.0


func _ready() -> void:
	engine = _voice(preload("res://audio/engine.wav"))
	wind = _voice(preload("res://audio/wind.wav"))
	light = _voice(preload("res://audio/light.wav"), false)
	go = _voice(preload("res://audio/go.wav"), false)
	light.volume_db = -14.0
	go.volume_db = -9.0
	kerb = _voice(preload("res://audio/kerb.wav"))
	crash = _voice(preload("res://audio/impact.wav"), false)
	shift = _voice(preload("res://audio/shift.wav"), false)


func _voice(sound: AudioStreamWAV, loop := true) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	add_child(voice)
	voice.stream = sound
	voice.volume_db = -70
	if loop:
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sound.loop_end = roundi(sound.get_length() * sound.mix_rate)
		voice.play()
	return voice


func _gain(voice: AudioStreamPlayer, target: float, dt: float) -> void:
	var amplitude := lerpf(db_to_linear(voice.volume_db), target, 1.0 - exp(-22.0 * dt))
	voice.volume_db = linear_to_db(maxf(amplitude, 0.0001))


func mix(car: RaceCar, dt: float, running: bool) -> void:
	var speed := car.velocity.length()
	var active := smoothstep(2, 15, speed) if running else 0.0
	engine.pitch_scale = car.rpm / 6000.0
	_gain(engine, 0.13 + 0.19 * car.throttle_input if running else 0.05, dt)
	_gain(wind, 0.17 * smoothstep(15, 95, speed) * active, dt)
	kerb.pitch_scale = clampf(speed / 30.0, 0.55, 2.6)
	_gain(kerb, 0.22 * active if is_equal_approx(car.surface_grip, 0.9) else 0.0, dt)
	_cooldown -= dt
	if car.impact > 3.0 and _cooldown <= 0 and running:
		crash.volume_db = linear_to_db(clampf(car.impact / 30.0, 0.18, 0.62))
		crash.play()
		_cooldown = 0.32
	if _previous_gear != car.gear and running:
		shift.volume_db = -15.0
		shift.play()
	_previous_gear = car.gear


func reset_grid() -> void:
	light.stop()
	go.stop()
	shift.stop()
	crash.stop()
	_previous_gear = 1
	_cooldown = 0.0


func _exit_tree() -> void:
	for voice in get_children():
		voice.stop()
