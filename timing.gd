extends Control

signal aids_requested
signal restart_requested
signal toggle_requested
signal menu_requested
const UI = preload("res://race_button.gd")
var overlay: ColorRect
var resume: Button
var aids_button: Button
var pause_button: Button

const Route = preload("res://monza_route.gd")
var save_path: String
const PANEL := Color("#101823e8")
const MUTED := Color("#c2ccd5")
const ACCENT := Color("#ffca3e")
var origin: Vector2
var scale_factor: float

@onready var restart: Button = $Restart

const Race = preload("res://race.gd")
var race: Race
var elapsed := 0.0
var best := 0.0
var lap := 0
var last_lap := 0.0
var _previous := 0.0
var _checkpoint := 0
var route: Route
var _map := PackedVector2Array()
var _background := _panel(PANEL)


func setup(path: Route, event: Race) -> void:
	race = event
	route = path
	save_path = "user://" + route.key_name + ".cfg"
	var bounds := Rect2()
	for p in route.center:
		bounds = bounds.expand(p)
	scale_factor = minf(70 / bounds.size.x, 91 / bounds.size.y)
	origin = Vector2(71, 84) - bounds.get_center() * scale_factor
	for i in range(0, route.count, 5):
		_map.append(origin + route.center[i] * scale_factor)
	_map.append(_map[0])
	var save := ConfigFile.new()
	if save.load(save_path) == OK:
		best = save.get_value(route.key_name, "best_ms", 0) / 1000.0
	restart.configure("Restart", Rect2(1048, 24, 134, 58), restart_requested.emit)
	pause_button = UI.new()
	add_child(pause_button)
	pause_button.configure("II", Rect2(1196, 24, 60, 58), toggle_requested.emit, 24)
	overlay = ColorRect.new()
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color("#080f19bb")
	resume = UI.new()
	overlay.add_child(resume)
	resume.configure("Resume", Rect2(462, 295, 356, 66), toggle_requested.emit, 22)
	resume.highlight(true)
	aids_button = UI.new()
	overlay.add_child(aids_button)
	aids_button.configure("Driving aids & tilt", Rect2(462, 538, 356, 66), aids_requested.emit, 21)
	var retry := UI.new()
	overlay.add_child(retry)
	retry.configure("Restart race", Rect2(462, 376, 356, 66), restart_requested.emit, 21)
	var back := UI.new()
	overlay.add_child(back)
	back.configure("Race setup", Rect2(462, 457, 356, 66), menu_requested.emit, 21)
	overlay.hide()
	reset(route.length - 24.0)


func show_overlay(paused: bool) -> void:
	overlay.visible = paused
	resume.visible = not race.finished
	aids_button.visible = not race.finished and not aids_requested.get_connections().is_empty()
	overlay.color = Color("#080f1944" if race.finished else "#080f19bb")
	queue_redraw()


func reset(distance: float) -> void:
	last_lap = 0.0
	lap = 0
	elapsed = 0.0
	_previous = distance
	_checkpoint = 0
	queue_redraw()


func advance(distance: float, delta: float) -> void:
	if lap > 0:
		elapsed += delta
	# The longest possible step is well below the gap between successive gates.
	if _checkpoint < route.gates.size() and lap > 0:
		var gate: float = route.gates[_checkpoint]
		if _previous < gate and distance >= gate and distance - _previous < 20.0:
			_checkpoint += 1
	if _previous > route.length - 20.0 and distance < 20.0:
		# Split the tick at the line so time isn't rounded to a whole frame.
		var remainder := delta * distance / (route.length - _previous + distance)
		if lap == 0 or _checkpoint == route.gates.size():
			var finished := roundi((elapsed - remainder) * 1000.0) / 1000.0
			if lap > 0:
				last_lap = finished
			if lap > 0 and (best == 0.0 or finished < best):
				best = finished
				var save := ConfigFile.new()
				save.set_value(route.key_name, "best_ms", roundi(best * 1000.0))
				if save.save(save_path) != OK:
					push_warning("Could not save circuit best lap.")
			lap += 1
			elapsed = remainder
			_checkpoint = 0
	if lap > 0 or distance != _previous or race.seconds < 1.0:
		queue_redraw()
	_previous = distance


func _panel(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(9)
	return box


func _time(seconds: float) -> String:
	var ms := roundi(seconds * 1000.0)
	return "%d:%02d.%03d" % [ms / 60000, (ms / 1000) % 60, ms % 1000]


func _text(pos: Vector2, value: String, font_size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw() -> void:
	if not route:
		return
	var mid := size.x * 0.5
	if race.countdown > 0:
		draw_style_box(_background, Rect2(mid - 145, 32, 290, 62))
		for i in 5:
			var on := Race.START_TIME - race.countdown > 0.4 + i * 0.68
			draw_circle(Vector2(mid + (i - 2) * 53, 63), 18, Color("#ff303c") if on else Color("#49505d"))
	elif race.seconds < 0.9:
		_text(Vector2(mid - 34, 79), "GO", 42, ACCENT)
	elif race.guide and not overlay.visible and race.guide.current != Race.RacingGuide.CLEAR:
		var braking := race.guide.current == Race.RacingGuide.BRAKE
		draw_style_box(_background, Rect2(mid - 85, 32, 170, 52))
		draw_rect(Rect2(mid - 73, 43, 6, 30), race.guide.current)
		_text(Vector2(mid - 48, 67), "BRAKE" if braking else "LIFT OFF", 24, Color.WHITE)
	if race.finished:
		draw_style_box(_background, Rect2(mid - 190, 170, 380, 112))
		_text(Vector2(mid - 150, 218), "FINISH    P%d / %d" % [race.rank, Race.GRID_SIZE], 32, Color.WHITE)
		_text(Vector2(mid - 150, 255), "TIME    " + _time(race.seconds), 21, ACCENT)
	draw_style_box(_background, Rect2(24, 24, 270, 120))
	if last_lap > 0.0 and elapsed < 5.0:
		draw_style_box(_background, Rect2(24, 151, 270, 38))
		_text(Vector2(42, 176), "LAST LAP     " + _time(last_lap), 17, ACCENT if last_lap == best else Color.WHITE)
	draw_polyline(_map, MUTED, 2.2, true)
	var sample := roundi(_previous / route.step) % route.count
	var marker := origin + route.center[sample] * scale_factor
	for ai in race.rivals:
		if not ai.finished:
			var p := route.point(ai.progress)
			draw_circle(origin + Vector2(p.x, p.z) * scale_factor, 2.7, Color("#ff7048"))
	draw_circle(marker, 6, Color("#101823"))
	draw_circle(marker, 4.5, ACCENT)
	draw_line(Vector2(118, 40), Vector2(118, 128), Color("#ffffff36"))
	for i in 3:
		var stripe := Rect2(135, 42 + i*4, 21, 4) if route.id == Route.SPIELBERG else Rect2(135 + i * 7, 42, 7, 13)
		draw_rect(stripe, Color(Route.Data.FLAGS[route.id][i]))
	_text(Vector2(164, 55), route.title.to_upper(), 14, Color.WHITE)
	_text(Vector2(135, 79), "LAP %d/%d     P%d/%d" % [clampi(lap, 1, race.laps), race.laps, race.rank, Race.GRID_SIZE], 13, ACCENT)
	_text(Vector2(134, 104), _time(elapsed), 25, Color.WHITE)
	_text(Vector2(135, 128), "BEST   " + (_time(best) if best > 0 else "—"), 15, MUTED)

	var car := race.player
	draw_style_box(_background, Rect2(969, 570, 285, 116))
	_text(Vector2(989, 655), "%03d" % roundi(car.velocity.length() * 3.6), 50, Color.WHITE)
	_text(Vector2(1093, 651), "km/h", 16, MUTED)
	draw_style_box(_background, Rect2(1168, 607, 68, 64))
	_text(Vector2(1190, 654), str(car.gear), 40, ACCENT)
	for i in 16:
		var lit := car.rpm / RaceCar.REDLINE > (i + 1) / 17.0
		var color := Color("#ff462f") if i >= 13 else ACCENT
		draw_rect(Rect2(990 + i * 15.4, 588, 12, 8), color if lit else Color("#435065"))
	if race.assisted_brake > 0.05:
		_text(Vector2(993, 676), "BRAKE ASSIST", 13, Color("#ff7171"))
	elif race.speed_assist == 2 and race.countdown <= 0.0:
		_text(Vector2(993, 676), "AUTO GAS" if race.auto_armed else "TAP GAS", 13, ACCENT)
	elif car.draft > 0.2:
		_text(Vector2(993, 676), "SLIPSTREAM", 13, ACCENT)
