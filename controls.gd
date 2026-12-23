extends Control
class_name RaceControls

var active_touches: Dictionary = {}
var _roll := 0.0
var _tilt_valid := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func get_steering_input(delta: float) -> float:
	if not OS.has_feature("android"):
		return 0.0
	var gravity := Input.get_gravity()
	if gravity.is_zero_approx():
		gravity = Input.get_accelerometer()
	return _tilt_steering(delta, Input.get_gyroscope().z, gravity)


func _tilt_steering(delta: float, gyro_z: float, gravity: Vector3) -> float:
	# Clockwise is right. Gravity anchors the angle when the phone stops moving.
	var down := Vector2(gravity.x, -gravity.y)
	if down.length() < RaceCar.TILT_MIN_GRAVITY:
		_tilt_valid = false
		return 0.0
	var measured := atan2(down.x, down.y)
	if not _tilt_valid:
		_roll = measured
		_tilt_valid = true
	else:
		var rate := RaceCar.TILT_FALLBACK if is_zero_approx(gyro_z) else RaceCar.TILT_CORRECTION
		_roll = lerp_angle(_roll - gyro_z * delta, measured, 1.0 - exp(-rate * delta))
	var degrees := rad_to_deg(_roll)
	var amount := inverse_lerp(RaceCar.TILT_DEAD_ZONE, RaceCar.TILT_FULL_LOCK, absf(degrees))
	return signf(degrees) * clampf(amount, 0.0, 1.0)


func get_throttle_input() -> float:
	return float(active_touches.find_key("throttle") != null)


func get_brake_input() -> float:
	return float(active_touches.find_key("brake") != null)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_update_touch(event.index, event.position, event.pressed and not event.canceled)
	elif event is InputEventScreenDrag and active_touches.has(event.index):
		_update_touch(event.index, event.position, true)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_update_touch(-1, event.position, event.pressed)
	elif event is InputEventMouseMotion and active_touches.has(-1):
		_update_touch(-1, event.position, true)
	else:
		return
	accept_event()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		reset()


func reset() -> void:
	_tilt_valid = false
	active_touches.clear()


func _update_touch(index: int, point: Vector2, held: bool) -> void:
	if not held:
		active_touches.erase(index)
		return
	# Keep a held pedal steady if a thumb drifts across the centre line.
	var offset := point.x - size.x * 0.5
	if active_touches.has(index) and absf(offset) < RaceCar.TOUCH_MARGIN:
		return
	active_touches[index] = "brake" if offset < 0.0 else "throttle"
