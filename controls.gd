extends Control
class_name RaceControls

var active_touches: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func get_steering_input() -> float:
	var steering := 0.0
	if active_touches.values().has("left"):
		steering -= 1.0
	if active_touches.values().has("right"):
		steering += 1.0
	return steering


func get_throttle_input() -> float:
	return 1.0 if active_touches.values().has("throttle") else 0.0


func get_brake_input() -> float:
	return 1.0 if active_touches.values().has("brake") else 0.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_assign_touch(event.index, event.position)
		else:
			active_touches.erase(event.index)
		accept_event()
		queue_redraw()
	elif event is InputEventScreenDrag and active_touches.has(event.index):
		_assign_touch(event.index, event.position)
		accept_event()
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_assign_touch(-1, event.position)
		else:
			active_touches.erase(-1)
		accept_event()
		queue_redraw()
	elif event is InputEventMouseMotion and active_touches.has(-1):
		_assign_touch(-1, event.position)
		accept_event()
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		active_touches.clear()
		queue_redraw()


func _assign_touch(index: int, point: Vector2) -> void:
	var action := ""
	for name in _button_rects():
		if _button_rects()[name].has_point(point):
			action = name
			break

	if action.is_empty():
		active_touches.erase(index)
	else:
		active_touches[index] = action


func _button_rects() -> Dictionary:
	var button_size := Vector2(104.0, 82.0)
	var margin := 28.0
	var bottom := size.y - margin - button_size.y
	return {
		"left": Rect2(Vector2(margin, bottom), button_size),
		"right": Rect2(Vector2(margin + button_size.x + 12.0, bottom), button_size),
		"brake": Rect2(Vector2(size.x - margin - button_size.x * 2.0 - 12.0, bottom), button_size),
		"throttle": Rect2(Vector2(size.x - margin - button_size.x, bottom), button_size)
	}


func _draw() -> void:
	var labels := {
		"left": "LEFT",
		"right": "RIGHT",
		"brake": "BRAKE",
		"throttle": "THROTTLE"
	}
	var pressed_actions := active_touches.values()
	for action in _button_rects():
		var rect: Rect2 = _button_rects()[action]
		var pressed: bool = pressed_actions.has(action)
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
