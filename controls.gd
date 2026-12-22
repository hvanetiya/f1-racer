extends Control
class_name RaceControls

var active_touches: Dictionary = {}
var _buttons: Dictionary = {}
var _pressed: Array = []
var _roll := 0.0
var _tilt_valid := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_layout_buttons)
	_layout_buttons()


func get_steering_input(delta: float) -> float:
	var tilt := 0.0
	if OS.has_feature("android"):
		var gravity := Input.get_gravity()
		if gravity.is_zero_approx():
			gravity = Input.get_accelerometer()
		tilt = _tilt_steering(delta, Input.get_gyroscope().z, gravity)
	if _pressed.has("right") or _pressed.has("left"):
		return float(_pressed.has("right")) - float(_pressed.has("left"))
	return tilt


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
	return float(_pressed.has("throttle"))


func get_brake_input() -> float:
	return float(_pressed.has("brake"))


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
		_tilt_valid = false
		active_touches.clear()
		_pressed.clear()
		queue_redraw()


func _update_touch(index: int, point: Vector2, held: bool) -> void:
	if held:
		var previous: String = active_touches.get(index, "")
		if not previous.is_empty() and _buttons[previous].grow(RaceCar.TOUCH_MARGIN).has_point(point):
			return
		# Keep the finger ID even in the gap so dragging back works.
		var action := ""
		for key in _buttons:
			if _buttons[key].has_point(point):
				action = key
				break
		active_touches[index] = action
		if previous == action:
			return
	elif not active_touches.erase(index):
		return
	_pressed = active_touches.values()
	queue_redraw()


func _layout_buttons() -> void:
	var button_size := Vector2(104.0, 82.0)
	var margin := 28.0
	var bottom := size.y - margin - button_size.y
	_buttons = {
		"left": Rect2(Vector2(margin, bottom), button_size),
		"right": Rect2(Vector2(margin + button_size.x + 12.0, bottom), button_size),
		"brake": Rect2(Vector2(size.x - margin - button_size.x * 2.0 - 12.0, bottom), button_size),
		"throttle": Rect2(Vector2(size.x - margin - button_size.x, bottom), button_size)
	}
	queue_redraw()


func _draw() -> void:
	var labels := {
		"left": "LEFT",
		"right": "RIGHT",
		"brake": "BRAKE",
		"throttle": "THROTTLE"
	}
	for action in _buttons:
		var rect: Rect2 = _buttons[action]
		var pressed: bool = _pressed.has(action)
		var fill_color := Color(0.04, 0.04, 0.05, 0.78 if pressed else 0.48)
		draw_rect(rect, fill_color, true)
		draw_rect(rect, Color(0.9, 0.9, 0.9, 0.8), false, 2.0)
		draw_string(
			ThemeDB.fallback_font,
			Vector2(rect.position.x, rect.position.y + rect.size.y * 0.5 + 7.0),
			labels[action],
			HORIZONTAL_ALIGNMENT_CENTER,
			rect.size.x,
			18,
			Color.WHITE
		)
