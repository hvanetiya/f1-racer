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
const ACCENT := UI.ACCENT

@onready var restart: Button = $Restart

const Goal = preload("res://challenge.gd")
const Race = preload("res://race.gd")
var race: Race
var elapsed := 0.0
var best := 0.0
var lap := 0
var last_lap := 0.0
var last_invalid := false
var _previous := 0.0
var _checkpoint := 0
var route: Route
const Graphics = preload("res://graphics.gd")
var graphics: Graphics
const Weekend = preload("res://weekend.gd")
var weekend: Weekend
const DRIVERS := ["SEN", "ITO", "REY", "KIM", "DAS"]
var _order := [0,1,2,3,4]
var _map := preload("res://approach_map.gd").new()
var _background := _panel(PANEL)


func setup(path: Route, event: Race) -> void:
	race = event
	route = path
	save_path = "user://" + route.key_name + ".cfg"
	var save := ConfigFile.new()
	if save.load(save_path) == OK:
		best = save.get_value(route.key_name, "best_ms", 0) / 1000.0
	restart.configure("Restart", Rect2(1048, 24, 134, 58), restart_requested.emit)
	pause_button = UI.new()
	add_child(pause_button)
	pause_button.configure("II", Rect2(1196, 24, 60, 58), toggle_requested.emit, 24)
	for button in [restart, pause_button]:
		button.add_theme_stylebox_override("normal", UI.panel(Color("#0b172690"), 14, Color("#ffffff55")))
		button.add_theme_stylebox_override("hover", UI.panel(Color("#0b1726aa"), 14))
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
	last_invalid = false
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
				last_invalid = race.control.invalid
			if lap > 0 and not last_invalid and (best == 0.0 or finished < best):
				best = finished
				var save := ConfigFile.new()
				save.set_value(route.key_name, "best_ms", roundi(best * 1000.0))
				if save.save(save_path) != OK:
					push_warning("Could not save circuit best lap.")
			race.control.new_lap()
			lap += 1
			elapsed = remainder
			_checkpoint = 0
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
	var font := UI.DISPLAY if font_size >= 26 else UI.BODY
	draw_string_outline(font, pos + Vector2.DOWN, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color("#08101baf"))
	draw_string(font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw() -> void:
	if not route:
		return
	if graphics and graphics.choices[4]:
		var reading := "%d FPS" % graphics.measured if graphics.measured else "%d FPS target" % graphics.target
		_text(Vector2(987, 107), "%s   /   %s   /   %d%%" % [reading, graphics.QUALITY[graphics.detail], roundi(100 * graphics.scale)], 16, Color.WHITE)
	if weekend and not race.finished and race.goal.mode != Goal.RUSH:
		var label := "%s    /    %s" % [Weekend.WEATHER[weekend.forecast].to_upper(), Weekend.TYRES[weekend.tyre].to_upper()]
		var width := UI.BODY.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var x := roundi(size.x - 40 - width)
		_text(Vector2(x, 674), label, 17, Color.WHITE)
		draw_circle(Vector2(x - 20, 668), 10, Weekend.RINGS[weekend.tyre])
		draw_circle(Vector2(x - 20, 668), 6, Color("#141c29"))
	var mid := size.x * 0.5
	if race.finished or race.classifying:
		_result(mid)
	elif race.countdown > 0:
		if race.jumped:
			_text(Vector2(mid - 84, 133), "EARLY THROTTLE", 20, ACCENT)
	elif race.jumped and race.seconds < Race.LAUNCH_PENALTY:
		_text(Vector2(mid - 112, 133), "JUMP START    −    %.1f s" % (Race.LAUNCH_PENALTY - race.seconds), 23, ACCENT)
	elif race.seconds < 0.9:
		_text(Vector2(mid - 21, 140), "GO", 42, ACCENT)
	elif race.guide and not overlay.visible and race.guide.current != Race.RacingGuide.CLEAR:
		var braking := race.guide.current == Race.RacingGuide.BRAKE
		draw_style_box(_background, Rect2(mid - 85, 32, 170, 52))
		draw_rect(Rect2(mid - 73, 43, 6, 30), race.guide.current)
		_text(Vector2(mid - 48, 67), "BRAKE" if braking else "LIFT OFF", 24, Color.WHITE)
	if not race.finished and not race.classifying and race.seconds >= Race.LAUNCH_PENALTY and not overlay.visible:
		_flags(mid)
	# Keep the racing surface clear. A thin outline protects the type on sky.
	_standings()
	if race.goal.mission():
		_objective()
	_map.render(self, race, race.progress)

	var car := race.player
	_text(Vector2(38, 659), "%03d" % roundi(car.velocity.length() * 3.6), 60, Color.WHITE)
	_text(Vector2(129, 657), "km/h", 16, Color.WHITE)
	_text(Vector2(216, 657), str(car.gear), 42, ACCENT)
	for i in 16:
		var lit := car.rpm / RaceCar.REDLINE > (i + 1) / 17.0
		var color := Color("#ff543d") if i >= 13 else ACCENT
		var start := Vector2(42 + i * 13.6, 599)
		draw_line(start, start + Vector2(2, -6), Color("#0c1624aa"), 12)
		draw_line(start, start + Vector2(2, -6), color if lit else Color("#ffffff68"), 9)
	if race.assisted_brake > 0.05:
		_text(Vector2(42, 686), "BRAKE ASSIST", 15, Color("#ff9172"))
	elif race.goal.mode == Goal.RUSH:
		_text(Vector2(42,686),"SLIPSTREAM" if car.draft>0.25 else "MANUAL GAS",15,Color("#4deaff"))
	elif race.speed_assist == 2 and race.countdown <= 0.0:
		_text(Vector2(42, 686), "AUTO GAS" if race.auto_armed else "TAP GAS", 15, ACCENT)
	elif car.draft > 0.2:
		_text(Vector2(42, 686), "SLIPSTREAM", 15, ACCENT)


func _result(mid: float) -> void:
	draw_style_box(_background, Rect2(mid - 236, 168, 472, 148))
	if race.retired:
		draw_rect(Rect2(mid - 235, 185, 6, 110), Color("#ff493c"))
		_text(Vector2(mid - 195, 222), "DNF    /    CRASH", 34, Color.WHITE)
		_text(Vector2(mid - 195, 270), "Race ended after a heavy impact" if not race.goal.medal else "Medal kept    /    "+Goal.MEDALS[race.goal.medal], 21, MUTED)
		return
	var g := race.goal
	if g.mission() and not race.classifying:
		_text(Vector2(mid-200,215),Goal.MEDALS[g.medal],35,ACCENT)
		var result := "P%d    /    %s" % [race.rank,_time(race.seconds+race.control.penalty)]
		if g.mode == Goal.APEX:
			result = "%d / 12 GATES    /    " % g.hits + ("TIME OUT" if race.seconds+race.control.penalty > g.deadline() else _time(race.seconds+race.control.penalty))
		if g.mode == Goal.DEFENCE:
			result = "P%d    /    LED %.1f%% OF LAP" % [race.rank,g.led]
		if g.mode == Goal.KNOCKOUT:
			result = "%d OF 5 CUTS SURVIVED" % g.survived
		_text(Vector2(mid-200,251),result,22,UI.WHITE)
		_text(Vector2(mid-200,289),"LEVEL %d UNLOCKED" % (g.level+1) if g.unlocked else "LV %d    /    BEST    " % g.level+Goal.MEDALS[g.best],18,MUTED)
		return
	var heading := "PROVISIONAL" if race.classifying else "FINISH"
	for row in 4:
		for col in 6:
			draw_rect(Rect2(mid - 202 + col*9, 192 + row*9, 9, 9), Color.WHITE if (row+col)%2 else Color.BLACK)
	_text(Vector2(mid - 127, 220), "%s    P%d / %d" % [heading, race.rank, Race.GRID_SIZE], 26, Color.WHITE)
	_text(Vector2(mid - 198, 263), "TIME    " + _time(race.seconds + race.control.penalty), 22, ACCENT)
	if race.control.penalty:
		var summary := "+%d s penalty included" % race.control.penalty
		if race.classifying:
			summary += "    /    %.1f s left" % race.adjustment_left
		_text(Vector2(mid - 198, 294), summary, 18, MUTED)


func _flags(mid: float) -> void:
	var rules := race.control
	var flag := Color.TRANSPARENT
	var text := ""
	var warning := false
	if rules.yellow:
		flag = ACCENT
		text = "SLOW DOWN    /    NO PASSING"
	elif rules.blue:
		flag = Color("#338fff")
		text = "BEING LAPPED    /    LET CAR BY"
	elif rules.white:
		flag = Color.WHITE
		text = "SLOW CAR AHEAD"
	elif rules.green > 0:
		flag = Color("#2ce19b")
		text = "TRACK CLEAR"
	if rules.give_back:
		text = "GIVE POSITION BACK    %.1f s" % rules.remaining
		if flag == Color.TRANSPARENT:
			flag = ACCENT
	elif rules.notice > 0 and not rules.yellow:
		text = rules.message
		flag = Color.WHITE
		warning = true
	if text.is_empty():
		return
	draw_style_box(_background, Rect2(mid - 210, 105, 420, 53))
	var p := Vector2(mid - 191, 119)
	draw_rect(Rect2(p, Vector2(39, 25)), flag)
	if warning:
		draw_colored_polygon(PackedVector2Array([p, p + Vector2(39, 0), p + Vector2(0, 25)]), Color.BLACK)
	_text(Vector2(mid - 133, 139), text, 19, Color.WHITE)

func _ahead(a: int,b: int) -> bool:
	var first := race.rivals[a]
	var second := race.rivals[b]
	if first.out != second.out:
		return second.out
	if first.finished != second.finished:
		return first.finished
	return first.finish_order < second.finish_order if first.finished else first.progress > second.progress


func _tower() -> void:
	_order.sort_custom(_ahead)
	draw_rect(Rect2(24,23,106,38),UI.INK)
	draw_texture_rect(UI.LOGO,Rect2(46,26,62,31),false)
	var next := 0
	for row in Race.GRID_SIZE - race.goal.survived:
		var y := 62 + row*33
		var human := row+1 == race.rank
		var id: int = -1 if human else _order[next]
		var paint := race.player_paint if human else race.rivals[id].paint
		var ink := UI.INK if human else UI.WHITE
		draw_rect(Rect2(24,y,106,32),UI.WHITE if human else PANEL)
		draw_rect(Rect2(55,y+4,5,24),Race.Formula.PAINT[paint])
		draw_string(UI.DISPLAY,Vector2(33,y+24),str(row+1),HORIZONTAL_ALIGNMENT_LEFT,-1,23,ink)
		draw_string(UI.BODY,Vector2(68,y+23),"YOU" if human else DRIVERS[id],HORIZONTAL_ALIGNMENT_LEFT,-1,19,ink)
		if not human:
			next += 1


func _standings() -> void:
	if race.goal.mode != Goal.APEX:
		_tower()
	if race.goal.mode == Goal.KNOCKOUT:
		return
	_text(Vector2(144, 40), "LAP", 14, Color.WHITE)
	_text(Vector2(144, 81), "%d / %d" % [clampi(lap, 1, race.laps), race.laps], 29, Color.WHITE)
	_text(Vector2(246, 44), _time(elapsed), 24, Color.WHITE)
	_text(Vector2(246, 75), "BEST   " + (_time(best) if best > 0 else "—"), 16, Color.WHITE)
	if race.control.invalid and not race.finished:
		_text(Vector2(150, 110), "LAP INVALID", 17, Color("#ff9572"))
	elif last_invalid and elapsed < 5:
		_text(Vector2(150, 110), "LAST LAP INVALID", 17, Color("#ff9572"))
	elif last_lap > 0 and elapsed < 5.0:
		_text(Vector2(150, 110), "LAST LAP   " + _time(last_lap), 17, ACCENT if last_lap == best else Color.WHITE)
	if race.control.penalty and not race.finished:
		_text(Vector2(150, 135), "PENALTY    +%d s" % race.control.penalty, 17, ACCENT)


func _objective() -> void:
	var g := race.goal
	var y := 26 if g.mode == Goal.KNOCKOUT else 151
	var clean := not race.jumped and not race.control.strikes and not race.control.penalty
	var info := "P4 BRONZE    /    P2 SILVER"
	var headline := "CLEAN WIN  /  78 s" if clean else "GOLD LOST"
	if g.mode == Goal.APEX:
		headline = "%d / 12    •    %.1f s" % [g.hits,maxf(0,g.deadline()-race.seconds)]
		info = "FINISH THE LAP"
		if g.passed < Goal.GATES:
			var side := "LEFT" if race.centres[g.passed]<0 else "RIGHT"
			info = "%s    /    %d m    /    %d MISSED" % [side,race._gate_distance(g.passed)-race.progress,g.passed-g.hits]
	if g.mode == Goal.DEFENCE:
		headline = "LED   %.1f%%" % g.led
		info = "%d%% + WIN FOR GOLD" % (70+g.level*5) if clean else "GOLD LOST"
	if g.mode == Goal.COMEBACK and clean:
		headline = "GOLD   /   %.1f s LEFT" % (g.deadline()-race.seconds) if race.seconds<g.deadline() else "GOLD LOST"
	if g.mode == Goal.KNOCKOUT:
		var left := maxf(0,(g.survived+1)*g.cut()-race.seconds)
		headline = "NEXT CUT    %.1f s" % left if not race.finished else "KNOCKOUT"
		info = "%d / 5 SAFE    •    %s" % [g.survived,Goal.MEDALS[g.grade(race.rank,clean,race.seconds)]]
	if race.finished or race.classifying:
		return
	draw_style_box(_background,Rect2(145,y,268,90))
	_text(Vector2(158,y+36),headline,28,UI.ACCENT)
	_text(Vector2(158,y+69),info,17,UI.WHITE)
