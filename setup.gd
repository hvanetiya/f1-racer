extends Control

signal start
signal aids_requested
const UI = preload("res://race_button.gd")
const Route = preload("res://monza_route.gd")
const Data = preload("res://circuits.gd")
const MUTED := Color("#a9b5c8")
const BORDER := Color("#303c4e")
const COUNTRIES := ["ITALY", "MEXICO", "BRAZIL", "UNITED STATES", "JAPAN", "AUSTRIA", "BELGIUM"]

var garage := preload("res://garage.gd").new()
var garage_button: Button
var selected := 0
var laps := 3
var difficulty := 1
var summary := ""
var speed_label := ""
var aids_button: Button
var graphics := preload("res://graphics.gd").new()
var panel := preload("res://graphics_panel.gd").new()
var graphics_button: Button
var loading := false
var _refresh_in := 0.0
var _launch: Button
var _tracks: Array[Button] = []
var _levels: Array[Button] = []
var _maps: Array[PackedVector2Array] = []


func _ready() -> void:
	var pitch := 1196.0 / Data.NAMES.size()
	for i in Data.NAMES.size():
		var route := Route.new(i)
		var bounds := Rect2()
		for point in route.center:
			bounds = bounds.expand(point)
		var factor := minf(526.0 / bounds.size.y, 168.0 / bounds.size.x)
		var outline := PackedVector2Array()
		for j in range(0, route.count, 2):
			var p := route.center[j] - bounds.get_center()
			outline.append(Vector2(376, 398) + Vector2(-p.y, p.x) * factor)
		outline.append(outline[0])
		_maps.append(outline)
		_tracks.append(_button(Data.NAMES[i], Rect2(48 + pitch*i, 111, pitch - 12, 59), _select.bind(i)))
	_button("−", Rect2(782, 291, 70, 56), _adjust.bind(-1), 29)
	_button("+", Rect2(1122, 291, 70, 56), _adjust.bind(1), 28)
	for i in 3:
		_levels.append(_button(["Easy", "Normal", "Hard"][i], Rect2(782 + i * 139, 402, 132, 54), _level.bind(i)))
	garage.config.load_settings()
	garage_button = _button("", Rect2(472, 31, 502, 58), garage.open)
	garage.applied.connect(_garage_label)
	graphics.load_settings()
	graphics_button = _button("", Rect2(782, 499, 410, 51), panel.show)
	panel.settings = graphics
	panel.applied.connect(_summary)
	_summary()
	aids_button = _button("Driving aids & tilt    ›", Rect2(80, 525, 265, 63), aids_requested.emit, 19)
	_launch = _button("START RACE    ›", Rect2(782, 573, 410, 68), _start, 22)
	_launch.highlight(true)
	_select(selected)
	_level(difficulty)
	add_child(panel)
	add_child(garage)


func _button(title: String, rect: Rect2, action: Callable, font_size := 18) -> Button:
	var b := UI.new()
	add_child(b)
	b.configure(title, rect, action, font_size)
	return b


func _select(index: int) -> void:
	selected = index
	garage.track = index
	garage.config.predict(index)
	_garage_label()
	for i in _tracks.size():
		_tracks[i].highlight(i == selected)
	queue_redraw()


func _adjust(direction: int) -> void:
	laps = wrapi(laps + direction, 1, 11)
	queue_redraw()


func _level(index: int) -> void:
	difficulty = index
	for i in 3:
		_levels[i].highlight(i == index)


func _summary() -> void:
	var c := graphics.choices
	graphics_button.text = "%s     /     %s     /     %d FPS      ›" % [
		graphics.QUALITY[c[0]], graphics.CLARITY[c[1]] + " clarity", graphics.limit()]


func _process(dt: float) -> void:
	if loading or not is_visible_in_tree() or garage.visible:
		return
	_refresh_in -= dt
	if _refresh_in <= 0:
		_refresh_in = 1.0
		_garage_label()


func _garage_label() -> void:
	var cfg := garage.config
	var uses := cfg.available(cfg.tyre, int(Time.get_unix_time_from_system()))
	garage_button.text = "Garage   /   %s   /   %s  %d/3   /   %s   ›" % [
		cfg.COLOURS[cfg.paint], cfg.TYRES[cfg.tyre], uses, cfg.WEATHER[cfg.forecast]]
	if _launch and not loading:
		_launch.text = "START RACE    ›" if uses > 0 else "CHOOSE TYRES    ›"


func _start() -> void:
	if not garage.config.ready():
		garage.open()
		return
	if loading:
		return
	loading = true
	_launch.text = "Preparing grid…"
	queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	start.emit()


func _text(x: int, y: int, value: String, font_size: int, color := UI.WHITE) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UI.INK)
	for i in 3:
		draw_set_transform(Vector2(56 + 15*i, 40), 0.36)
		draw_rect(Rect2(0, 0, 10, 35), UI.ACCENT)
	draw_set_transform(Vector2.ZERO)
	_text(116, 72, "FORMULA SPRINT", 34)
	_text(1026, 65, "01    /    RACE SETUP", 18, MUTED)
	draw_style_box(UI.panel(Color("#161e2b"), 14, BORDER), Rect2(48, 198, 656, 474))
	draw_style_box(UI.panel(Color("#161e2b"), 14, BORDER), Rect2(734, 198, 498, 474))
	for x in range(80, 693, 32):
		draw_line(Vector2(x, 302), Vector2(x, 494), Color("#242f3f"))
	for y in range(302, 495, 32):
		draw_line(Vector2(80, y), Vector2(672, y), Color("#242f3f"))
	for i in 3:
		var stripe := Rect2(82, 230 + 8*i, 36, 8) if selected == Route.SPIELBERG else Rect2(82 + i * 12, 230, 12, 24)
		draw_rect(stripe, Color(Data.FLAGS[selected][i]))
	_text(132, 249, COUNTRIES[selected], 16, MUTED)
	_text(80, 290, "Spa-Francorchamps" if selected == Route.SPA else Data.NAMES[selected], 32)
	_text(557, 252, "%.3f km" % (Data.LENGTHS[selected] / 1000), 20)
	var line := _maps[selected]
	draw_polyline(line, Color("#080d14"), 14, true)
	draw_polyline(line, UI.WHITE, 6, true)
	draw_circle(line[0], 11, UI.INK)
	draw_circle(line[0], 7, UI.ACCENT)
	_text(373, 548, summary, 17)
	_text(373, 579, "Speed assist   " + speed_label, 17, MUTED)
	var gas_hint := "Tap right for auto gas" if speed_label == "Auto" else "Hold right for gas"
	_text(80, 634, "Tilt to steer    /    Hold left to brake    /    " + gas_hint, 18, MUTED)
	_text(782, 244, "Race options", 25)
	_text(782, 280, "LAPS", 14, MUTED)
	_text(915, 326, "%02d    /    %.1f km" % [laps, Data.LENGTHS[selected] * laps / 1000], 19)
	_text(782, 388, "DIFFICULTY", 14, MUTED)
	_text(782, 486, "GRAPHICS & FRAME RATE", 14, MUTED)

func reset_loading() -> void:
	loading = false
	garage.config.predict(selected, true)
	_garage_label()
	queue_redraw()
