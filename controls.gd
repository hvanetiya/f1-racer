extends Control
class_name RaceControls

signal throttle_pressed

var active_touches: Dictionary = {}
var tilt := preload("res://tilt.gd").new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func get_steering_input(delta: float) -> float:
	return tilt.read(delta)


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
	tilt.valid = false
	active_touches.clear()


func _update_touch(index: int, point: Vector2, held: bool) -> void:
	if not held:
		active_touches.erase(index)
		return
	# Keep a held pedal steady if a thumb drifts across the centre line.
	var offset := point.x - size.x * 0.5
	if active_touches.has(index) and absf(offset) < RaceCar.TOUCH_MARGIN:
		return
	var pedal := "brake" if offset < 0.0 else "throttle"
	var pressed_gas: bool = pedal == "throttle" and active_touches.get(index, "") != "throttle"
	active_touches[index] = pedal
	# Catch even a tap that starts and ends between two physics ticks.
	if pressed_gas:
		throttle_pressed.emit()
