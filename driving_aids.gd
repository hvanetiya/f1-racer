extends Control

signal applied
const UI = preload("res://race_button.gd")
const LEVELS := ["Off", "Light", "Strong"]
const SPEEDS := ["Off", "Limit", "Auto"]
const NAMES := ["Steering assist", "Brake assist", "Speed assist", "Racing line"]
const OPTIONS := [LEVELS, LEVELS, SPEEDS, ["Off", "On"]]
const HINTS := [
	["You steer every corner.", "Small corrections. Tilt to pass freely.", "More help in bends. Tilt to override."],
	["You control all braking.", "Adds partial braking when approaching too fast.", "Brakes earlier and harder for tight corners."],
	["You control the throttle.", "Hold gas. Power eases off before corners.", "Tap gas to start. Hold brake to slow or stop."],
	["Hide the arrows and corner prompts.", "Green for gas, amber to lift, red to brake."]
]
const MUTED := Color("#a9b5c8")
const CENTRE := Vector2(966, 293)
const PANEL := Color("#161e2b")

var save_path := "user://driving.cfg"
var tilt := preload("res://tilt.gd").new()
var choices: Array[int] = [1, 2, 1, 1]
var buttons := []
var _centre: Button
var _preview := 0.0
var _drag := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var config := ConfigFile.new()
	if not save_path.is_empty() and config.load(save_path) == OK:
		for i in choices.size():
			choices[i] = clampi(config.get_value("aids", NAMES[i], choices[i]), 0, OPTIONS[i].size() - 1)
		tilt.full_lock = clampf(config.get_value("tilt", "lock", tilt.full_lock), RaceCar.TILT_MIN_LOCK, RaceCar.TILT_MAX_LOCK)
		tilt.neutral = clampf(config.get_value("tilt", "neutral", 0.0), -PI, PI)
	for row in choices.size():
		var group: Array[Button] = []
		var width: float = 374.0 / OPTIONS[row].size()
		for i in OPTIONS[row].size():
			var rect := Rect2(290 + i * width, 158 + row * 128, width - 8, 54)
			group.append(_button(OPTIONS[row][i], rect, _select.bind(row, i)))
		buttons.append(group)
		_select(row, choices[row])
	_button("−", Rect2(746, 475, 78, 54), _adjust.bind(5.0), 30)
	_button("+", Rect2(1108, 475, 78, 54), _adjust.bind(-5.0), 28)
	_centre = _button("Set neutral", Rect2(746, 584, 213, 55), tilt.centre)
	_button("Reset tilt", Rect2(972, 584, 214, 55), _reset)
	_button("DONE    ›", Rect2(1044, 33, 186, 58), close, 20).highlight(true)
	hide()
	set_process(false)


func _button(title: String, rect: Rect2, callback: Callable, font_size := 18) -> Button:
	var b := UI.new()
	add_child(b)
	b.configure(title, rect, callback, font_size)
	return b


func open() -> void:
	tilt.valid = false
	_drag = false
	_preview = 0.0
	show()
	set_process(true)


func close() -> void:
	if not visible:
		return
	var config := ConfigFile.new()
	for i in choices.size():
		config.set_value("aids", NAMES[i], choices[i])
	config.set_value("tilt", "lock", tilt.full_lock)
	config.set_value("tilt", "neutral", tilt.neutral)
	if not save_path.is_empty() and config.save(save_path) != OK:
		push_warning("Driving settings could not be saved.")
	hide()
	set_process(false)
	applied.emit()


func _select(row: int, selected: int) -> void:
	choices[row] = selected
	for i in buttons[row].size():
		buttons[row][i].highlight(i == selected)
	queue_redraw()


func _adjust(amount: float) -> void:
	tilt.full_lock = clampf(tilt.full_lock + amount, RaceCar.TILT_MIN_LOCK, RaceCar.TILT_MAX_LOCK)


func _reset() -> void:
	tilt.neutral = 0.0
	tilt.full_lock = RaceCar.TILT_FULL_LOCK
	_preview = 0.0


func _process(delta: float) -> void:
	tilt.read(delta)
	_centre.disabled = not tilt.valid
	_centre.modulate.a = 1.0 if tilt.valid else 0.45
	if not _drag:
		_preview = tilt.degrees()
	queue_redraw()


# The same response curve can be tried even on a computer with no sensors.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		_drag = event.pressed and event.position.distance_to(CENTRE) <= 140.0
	elif not (event is InputEventMouseMotion or event is InputEventScreenDrag):
		return
	if _drag:
		_preview = clampf((event.position.x - CENTRE.x) / 122, -1, 1) * tilt.full_lock
		accept_event()


func _text(x: float, y: float, label: String, size_px: int, color := UI.WHITE, width := -1.0) -> void:
	var alignment := HORIZONTAL_ALIGNMENT_CENTER if width > 0 else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(UI.DISPLAY if size_px >= 32 else UI.BODY, Vector2(x, y), label, alignment, width, size_px, color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UI.INK)
	draw_rect(Rect2(50, 40, 6, 43), UI.ACCENT)
	_text(76, 74, "Driving aids & tilt", 34)
	draw_style_box(UI.panel(PANEL, 14), Rect2(48, 120, 638, 553))
	draw_style_box(UI.panel(PANEL, 14), Rect2(702, 120, 530, 553))
	for i in choices.size():
		var y := 192 + 128 * i
		_text(80, y, NAMES[i], 21)
		_text(80, y + 54, HINTS[i][choices[i]], 17, MUTED)
		if i < 3:
			draw_line(Vector2(80, y + 83), Vector2(652, y + 83), Color("#303c4e"))
	_text(746, 166, "Tilt sensitivity", 23)
	_text(1020, 165, "LIVE PREVIEW", 15, MUTED, 168)
	var turn := tilt.steering(_preview)
	draw_arc(CENTRE, 93, 0, TAU, 72, Color("#090f18"), 14, true)
	for i in range(-10, 11):
		var spoke := Vector2.UP.rotated(i * PI / 15.0)
		var active := signf(turn) == signi(i) and absf(turn) >= absf(i / 10.0)
		draw_line(CENTRE + spoke * 83, CENTRE + spoke * 99, UI.ACCENT if active else Color("#46536a"), 4, true)
	draw_set_transform(CENTRE, turn * PI * 2.0 / 3.0)
	draw_rect(Rect2(-5, -103, 10, 26), UI.ACCENT)
	draw_set_transform(Vector2.ZERO)
	_text(846, 292, "%d%%" % roundi(absf(turn) * 100), 32, UI.WHITE, 240)
	_text(846, 322, "%+.1f°" % _preview, 19, MUTED, 240)
	var hint := "Hold the phone straight, then set neutral." if tilt.valid else "No tilt signal. Drag the dial to preview."
	_text(723, 433, hint, 17, MUTED, 486)
	_text(830, 510, "%d° for full lock" % tilt.full_lock, 21, UI.WHITE, 272)
	_text(746, 555, "Less sensitive", 15, MUTED)
	_text(1070, 555, "More sensitive", 15, MUTED)
