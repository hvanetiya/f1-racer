extends Button

const BODY = preload("res://branding/barlow-Barlow-SemiBold.ttf")
const DISPLAY = preload("res://branding/barlowcondensed-BarlowCondensed-BoldItalic.ttf")
const LOGO = preload("res://branding/mark.svg")
const ACCENT := Color("#ff6337")
const INK := Color("#0b1019")
const WHITE := Color("#f7f9fb")
var _finger := -1


static func panel(color: Color, radius := 8, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1)
	style.border_color = border
	return style


func configure(title: String, rect: Rect2, callback: Callable, font_size := 18) -> void:
	add_theme_font_override("font", BODY)
	text = title
	position = rect.position
	size = rect.size
	focus_mode = Control.FOCUS_NONE
	add_theme_font_size_override("font_size", font_size)
	pressed.connect(callback)
	highlight(false)


func highlight(active: bool) -> void:
	var color := ACCENT if active else Color("#1d2532")
	var line := ACCENT if active else Color("#384353")
	var font_color := INK if active else WHITE
	add_theme_stylebox_override("normal", panel(color, 4, line))
	add_theme_stylebox_override("hover", panel(color.lightened(0.09), 7, line))
	add_theme_stylebox_override("pressed", panel(color.lightened(0.22), 7, line))
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		add_theme_color_override(state, font_color)


# Gameplay consumes native touches. Keep the same path for Android UI buttons.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		accept_event()
		if disabled:
			return
		if event.pressed and not event.canceled:
			_finger = event.index
			modulate = Color(0.8, 0.8, 0.8)
		elif event.index == _finger:
			_finger = -1
			modulate = Color.WHITE
			if not event.canceled and Rect2(Vector2.ZERO, size).has_point(event.position):
				pressed.emit()
