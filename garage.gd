extends Control

signal applied
const UI = preload("res://race_button.gd")
const Formula = preload("res://formula.gd")
const Weekend = preload("res://weekend.gd")
const MUTED := Color("#a9b5c8")
const PANEL := Color("#161e2b")
const BORDER := Color("#36465a")
var config := Weekend.new()
var track := 0
var _weather: Array[Button] = []
var _tyres: Array[Button] = []
var _paints: Array[Button] = []
var _model: Formula
var _preview: SubViewport
var _last_second := 0
var _preview_paint := -1
var _preview_tyre := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_button("DONE    ›", Rect2(1044, 33, 186, 58), close, 20).highlight(true)
	for i in 5:
		var text: String = "Auto" if i == 0 else Weekend.WEATHER[i-1]
		_weather.append(_button(text, Rect2(632 + i * 116, 190, 108, 53), _choose_weather.bind(i)))
	for i in 4:
		_tyres.append(_button(Weekend.TYRES[i], Rect2(658, 384 + 61*i, 140, 49), _choose_tyre.bind(i)))
	for i in Formula.PAINT.size():
		var b := _button("", Rect2(82 + i * 58, 517, 48, 48), _choose_paint.bind(i))
		_paints.append(b)
	hide()
	set_process(false)


func _button(title: String, rect: Rect2, action: Callable, font_size := 18) -> Button:
	var b := UI.new()
	add_child(b)
	b.configure(title, rect, action, font_size)
	return b


func open() -> void:
	if not _preview and DisplayServer.get_name() != "headless":
		_showroom()
	show()
	set_process(true)
	_refresh()


func close() -> void:
	if not visible:
		return
	hide()
	set_process(false)
	config.save()
	applied.emit()


func _process(_dt: float) -> void:
	var now := int(Time.get_unix_time_from_system())
	if now != _last_second:
		_last_second = now
		_refresh()


func _choose_weather(i: int) -> void:
	config.mode = i
	config.predict(track)
	_refresh()


func _choose_tyre(i: int) -> void:
	config.tyre = i
	_refresh()


func _choose_paint(i: int) -> void:
	config.paint = i
	_refresh()


func _refresh() -> void:
	for i in _weather.size():
		_weather[i].highlight(i == config.mode)
	var now := int(Time.get_unix_time_from_system())
	for i in _tyres.size():
		_tyres[i].highlight(i == config.tyre)
		_tyres[i].disabled = config.available(i, now) == 0
	for i in _paints.size():
		var style := UI.panel(Formula.PAINT[i], 11, Color.WHITE if config.paint == i else BORDER)
		style.set_border_width_all(4 if config.paint == i else 1)
		for state in ["normal", "hover", "pressed"]:
			_paints[i].add_theme_stylebox_override(state, style)
	if _preview and (_preview_paint != config.paint or _preview_tyre != config.tyre):
		_preview_paint = config.paint
		_preview_tyre = config.tyre
		_model.set_paint(config.paint)
		_model.set_compound(config.tyre)
		_preview.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()


# Render the same chassis as the race. No viewport updates while driving.
func _showroom() -> void:
	_preview = SubViewport.new()
	_preview.size = Vector2i(844, 476)
	_preview.transparent_bg = true
	_preview.own_world_3d = true
	_preview.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_preview)
	var display := TextureRect.new()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.position = Vector2(62, 186)
	display.size = Vector2(506, 286)
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.texture = _preview.get_texture()
	add_child(display)
	_model = Formula.new()
	_preview.add_child(_model)
	_model.build(RaceCar.FRONT_ARM, RaceCar.REAR_ARM, RaceCar.WHEEL_RADIUS)
	var camera := Camera3D.new()
	_preview.add_child(camera)
	camera.position = Vector3(6.7, 3.5, -4.7)
	camera.look_at(Vector3(0, 0.43, 0))
	camera.fov = 24.5
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("#d9e8ff")
	camera.environment.ambient_light_energy = 0.65
	for angle in [-40, 145]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = Vector3(-43, angle, 0)
		lamp.light_energy = 1.8
		_preview.add_child(lamp)


func _text(x: int, y: int, value: String, font_size := 18, color := UI.WHITE) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UI.INK)
	_text(50, 73, "Race garage", 34)
	draw_style_box(UI.panel(PANEL, 14, BORDER), Rect2(48, 122, 529, 549))
	draw_style_box(UI.panel(PANEL, 14, BORDER), Rect2(600, 122, 632, 549))
	_text(82, 170, "Car colour", 24)
	_text(82, 483, Weekend.COLOURS[config.paint], 26)
	_text(82, 620, "Carbon fibre    /    Single-seater", 18, MUTED)
	_text(632, 169, "Weather", 24)
	if config.mode == 0:
		_text(812, 166, "Auto   /   %d%% chance of rain" % Weekend.RAIN_CHANCE[track], 17, MUTED)
	_text(632, 281, "%s race    /    Best grip on %s" % [Weekend.WEATHER[config.forecast], Weekend.TYRES[config.recommended()]], 20)
	draw_line(Vector2(632, 305), Vector2(1198, 305), BORDER, 1.0)
	for col in [[632,"TYRES"], [829,"GRIP"], [933,"USES"], [1070,"NEXT USE"]]:
		_text(col[0], 353, col[1], 15, MUTED)
	var now := int(Time.get_unix_time_from_system())
	for i in 4:
		var y := 408 + 61 * i
		draw_circle(Vector2(637, y), 10, Weekend.RINGS[i])
		draw_circle(Vector2(637, y), 6, UI.INK)
		_text(829, y+7, "%d%%" % roundi(100 * Weekend.GRIP[config.forecast][i]), 19, Color("#66e5b7") if i == config.recommended() else UI.WHITE)
		var available := config.available(i, now)
		for j in 3:
			draw_style_box(UI.panel(Weekend.RINGS[i] if j < available else BORDER, 3), Rect2(933 + j * 26, y - 7, 21, 14))
		var wait := config.next_use(i, now)
		_text(1070, y+7, "%02d:%02d" % [wait / 60, wait % 60] if wait else "Full", 18, MUTED)
	_text(632, 649, "One use at lights out. Each tyre refills one use every 10 min.", 16, MUTED)
