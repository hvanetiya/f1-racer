extends Control

signal start
const UI = preload("res://race_button.gd")
const Route = preload("res://monza_route.gd")
const Data = preload("res://circuits.gd")
const MUTED := Color("#a9b5c8")
const BORDER := Color("#303c4e")
const COUNTRIES := ["ITALY", "MEXICO", "BRAZIL", "UNITED STATES", "JAPAN"]

var selected := 0
var laps := 3
var difficulty := 1
var assist := 2
var show_line := true
var _assists: Array[Button] = []
var _guides: Array[Button] = []
var high_quality := not OS.has_feature("android")
var _quality: Array[Button] = []
var loading := false
var _launch: Button
var _tracks: Array[Button] = []
var _levels: Array[Button] = []
var _maps: Array[PackedVector2Array] = []


func _ready() -> void:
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
		_tracks.append(_button(Data.NAMES[i], Rect2(48 + 239*i, 111, 227, 59), _select.bind(i)))
	_button("−", Rect2(782, 291, 70, 56), _adjust.bind(-1), 29)
	_button("+", Rect2(1122, 291, 70, 56), _adjust.bind(1), 28)
	for i in 3:
		_assists.append(_button(["Off", "Light", "Strong"][i], Rect2(80 + i * 111, 535, 104, 54), _assist.bind(i)))
		_levels.append(_button(["Easy", "Normal", "Hard"][i], Rect2(782 + i * 139, 402, 132, 54), _level.bind(i)))
	for i in 2:
		_guides.append(_button(["Off", "On"][i], Rect2(441 + i * 119, 535, 112, 54), _guide.bind(i)))
		_quality.append(_button(["Low", "High"][i], Rect2(782 + i * 208, 499, 202, 51), _preset.bind(i)))
	_assist(assist)
	_guide(int(show_line))
	_preset(int(high_quality))
	_launch = _button("START RACE    ›", Rect2(782, 573, 410, 68), _start, 22)
	_launch.highlight(true)
	_select(selected)
	_level(difficulty)


func _button(title: String, rect: Rect2, action: Callable, font_size := 18) -> Button:
	var b := UI.new()
	add_child(b)
	b.configure(title, rect, action, font_size)
	return b


func _select(index: int) -> void:
	selected = index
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


func _assist(index: int) -> void:
	assist = index
	for i in _assists.size():
		_assists[i].highlight(i == assist)


func _guide(index: int) -> void:
	show_line = index == 1
	_guides[0].highlight(not show_line)
	_guides[1].highlight(show_line)


func _preset(index: int) -> void:
	high_quality = index == 1
	_quality[0].highlight(not high_quality)
	_quality[1].highlight(high_quality)


func _start() -> void:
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
	_text(116, 72, "F1 RACER", 34)
	_text(1026, 65, "01    /    RACE SETUP", 18, MUTED)
	draw_style_box(UI.panel(Color("#161e2b"), 14, BORDER), Rect2(48, 198, 656, 474))
	draw_style_box(UI.panel(Color("#161e2b"), 14, BORDER), Rect2(734, 198, 498, 474))
	for x in range(80, 693, 32):
		draw_line(Vector2(x, 302), Vector2(x, 494), Color("#242f3f"))
	for y in range(302, 495, 32):
		draw_line(Vector2(80, y), Vector2(672, y), Color("#242f3f"))
	for i in 3:
		draw_rect(Rect2(82 + i * 12, 230, 12, 24), Color(Data.FLAGS[selected][i]))
	_text(132, 249, COUNTRIES[selected], 16, MUTED)
	_text(80, 290, Data.NAMES[selected], 32)
	_text(557, 252, "%.3f km" % (Data.LENGTHS[selected] / 1000), 20)
	var line := _maps[selected]
	draw_polyline(line, Color("#080d14"), 14, true)
	draw_polyline(line, UI.WHITE, 6, true)
	draw_circle(line[0], 11, UI.INK)
	draw_circle(line[0], 7, UI.ACCENT)
	_text(80, 524, "STEERING ASSIST", 14, MUTED)
	_text(441, 524, "RACING LINE", 14, MUTED)
	_text(80, 634, "Tilt to steer    /    Hold left to brake    /    Hold right for gas", 18, MUTED)
	_text(782, 244, "Race options", 25)
	_text(782, 280, "LAPS", 14, MUTED)
	_text(915, 326, "%02d    /    %.1f km" % [laps, Data.LENGTHS[selected] * laps / 1000], 19)
	_text(782, 388, "DIFFICULTY", 14, MUTED)
	_text(782, 486, "GRAPHICS", 14, MUTED)

func reset_loading() -> void:
	loading = false
	_launch.text = "START RACE    ›"
	queue_redraw()
