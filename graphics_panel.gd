extends Control

signal applied
const UI = preload("res://race_button.gd")
const Settings = preload("res://graphics.gd")
const MUTED := Color("#a9b5c8")
const ROWS := ["Scene detail", "3D clarity", "Frame rate", "Auto-adjust", "FPS display"]
const VALUES := [Settings.QUALITY, Settings.CLARITY, ["30", "60", "90", "120"], ["Off", "On"], ["Off", "On"]]
const DETAILS := ["", "Shorter view and simpler scenery", "Textured scenery and lighter shadows", "Long shadows, edge blur and 2× MSAA", "Extended view and 4× MSAA"]
var settings: Settings
var buttons := []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for row in ROWS.size():
		var group: Array[Button] = []
		var pitch: float = 520.0 / VALUES[row].size()
		for i in VALUES[row].size():
			var b := UI.new()
			add_child(b)
			b.configure(VALUES[row][i], Rect2(264 + i * pitch, 160 + row * 103, pitch - 8, 54), _select.bind(row, i))
			group.append(b)
		buttons.append(group)
		_select(row, settings.choices[row])
	var done := UI.new()
	add_child(done)
	done.configure("DONE    ›", Rect2(1044, 33, 186, 58), close, 20)
	done.highlight(true)
	hide()


func _select(row: int, value: int) -> void:
	settings.choices[row] = value
	for i in buttons[row].size():
		buttons[row][i].highlight(i == value)
	queue_redraw()


func close() -> void:
	hide()
	settings.save()
	applied.emit()


func _text(x: int, y: int, msg: String, font_size := 18, color := UI.WHITE, width := -1) -> void:
	draw_string(UI.DISPLAY if font_size >= 32 else UI.BODY, Vector2(x, y), msg, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UI.INK)
	_text(52, 73, "Graphics & frame rate", 34)
	for rect in [Rect2(48, 124, 760, 548), Rect2(830, 124, 402, 548)]:
		draw_style_box(UI.panel(Color("#161e2b"), 14, Color("#303c4e")), rect)
	var c := settings.choices
	var hints := [
		"Auto starts at " + Settings.QUALITY[settings.suggested] + " for this device." if c[0] == 0 else DETAILS[c[0]],
		"Auto matches resolution to scene detail. HUD stays sharp." if c[1] == 0 else "Maximum 3D resolution per axis. HUD stays sharp.",
		"Limited to %d FPS by the current display mode." % settings.limit() if settings.limit() < Settings.RATE[c[2]] else "Higher targets use more power.",
		"Lowers clarity and detail if FPS drops, then tries to recover." if c[3] else "Keeps the selected settings throughout the race.",
		"Shows live FPS, scene detail and resolution during a race."
	]
	for i in ROWS.size():
		_text(78, 194 + 103*i, ROWS[i], 20)
		_text(264, 239 + 103*i, hints[i], 16, MUTED)
	_text(864, 183, "This device", 25)
	var chip := settings.cpu if not settings.cpu.is_empty() else "%d logical cores" % OS.get_processor_count()
	var names := ["PROCESSOR", "GRAPHICS PROCESSOR", "DISPLAY MODE"]
	var fields := [chip, settings.gpu if not settings.gpu.is_empty() else "Unknown", "%.0f Hz" % settings.refresh if settings.refresh > 0 else "System default"]
	for i in names.size():
		_text(864, 235 + i*87, names[i], 14, MUTED)
		var font_size := 18
		while font_size > 13 and UI.BODY.get_string_size(fields[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > 338:
			font_size -= 1
		_text(864, 265 + i*87, fields[i], font_size, UI.WHITE, 338)
	draw_line(Vector2(864, 475), Vector2(1198, 475), Color("#384353"))
	_text(864, 524, "RACE TARGET", 14, MUTED)
	_text(862, 577, "%d FPS" % settings.limit(), 40, UI.ACCENT)
	_text(864, 618, "%s detail   /   %s clarity" % [Settings.QUALITY[settings.preset()], Settings.CLARITY[c[1]]], 18)
