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
const Goal = preload("res://challenge.gd")
var mode := Goal.GP
var _records := ConfigFile.new()
enum { PADDOCK, MODES, EVENT, GRID, LOADING }
var page := PADDOCK
var _groups := [[], [], [], []]
var _paints: Array[Button] = []
var _tyres: Array[Button] = []
var _fade := GradientTexture1D.new()
var selected := 0
var laps := 3
var difficulty := 1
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
			outline.append(Vector2(369, 412) + Vector2(-p.y, p.x) * factor)
		outline.append(outline[0])
		_maps.append(outline)
		_tracks.append(_button(EVENT, Data.NAMES[i], Rect2(48+pitch*i,121,pitch-12,58), _select.bind(i)))
	garage.config.load_settings()
	add_child(garage)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([UI.INK, Color(UI.INK,0)])
	_fade.gradient = gradient
	for i in garage.Formula.PAINT.size():
		var b := _button(PADDOCK,"",Rect2(51+i*48,368,43,51),_paint.bind(i))
		_paints.append(b)
	aids_button = _button(PADDOCK,"Driving aids & tilt    ›",Rect2(50,465,405,55),aids_requested.emit)
	graphics.load_settings()
	graphics_button = _button(PADDOCK,"",Rect2(50,532,405,55),panel.show)
	panel.settings = graphics
	panel.applied.connect(_summary)
	add_child(panel)
	_summary()
	_button(PADDOCK,"CHOOSE MODE     ›",Rect2(870,614,360,68),_page.bind(MODES),21).highlight(true)
	for i in 4:
		_button(MODES,"SET UP    ›" if i==0 else "PLAY    ›",Rect2(1020,147+i*111,193,64),_choose.bind(i),20).highlight(i==Goal.RUSH)
	_button(MODES,"‹    PADDOCK",Rect2(50,614,220,68),back)
	_button(EVENT,"−",Rect2(780,290,72,57),_adjust.bind(-1),28)
	_button(EVENT,"+",Rect2(1136,290,72,57),_adjust.bind(1),26)
	for i in 3:
		_levels.append(_button(EVENT,["Easy","Normal","Hard"][i],Rect2(780+i*146,428,136,56),_level.bind(i)))
	_button(EVENT,"‹    MODES",Rect2(50,614,220,68),back)
	_button(EVENT,"TYRE STRATEGY     ›",Rect2(870,614,360,68),_page.bind(GRID),21).highlight(true)
	for i in 4:
		_tyres.append(_button(GRID,garage.config.TYRES[i],Rect2(590,202+93*i,150,66),_tyre.bind(i),22))
	_button(GRID,"‹    CIRCUIT",Rect2(50,614,220,68),back)
	_launch = _button(GRID,"START RACE    ›",Rect2(870,614,360,68),_start,21)
	_launch.highlight(true)
	move_child(panel,-1)
	_select(selected)
	_level(difficulty)
	_paint(garage.config.paint)
	_page(PADDOCK)


func _button(screen: int, title: String, rect: Rect2, action: Callable, font_size := 18) -> Button:
	var b := UI.new()
	add_child(b)
	b.configure(title,rect,action,font_size)
	_groups[screen].append(b)
	return b


func _page(index: int) -> void:
	page = index
	for i in _groups.size():
		for b in _groups[i]:
			b.visible = i == page
	set_process(page == GRID)
	if page == MODES and not garage.config.save_path.is_empty():
		_records.load("user://challenges.cfg")
	if page == GRID:
		_refresh_tyres()
	queue_redraw()


func back() -> void:
	if not loading and page > PADDOCK:
		_page(page-1)


func _paint(index: int) -> void:
	garage.config.paint = index
	garage.refresh()
	for i in _paints.size():
		var style := UI.panel(garage.Formula.PAINT[i],5,UI.WHITE if i==index else UI.INK)
		style.set_border_width_all(4 if i==index else 1)
		for state in ["normal","hover","pressed"]:
			_paints[i].add_theme_stylebox_override(state,style)
	queue_redraw()


func _select(index: int) -> void:
	selected = index
	garage.config.predict(index)
	for i in _tracks.size():
		_tracks[i].highlight(i==index)
	queue_redraw()


func _level(index: int) -> void:
	difficulty = index
	for i in 3:
		_levels[i].highlight(i==index)
	queue_redraw()


func _adjust(step: int) -> void:
	laps = wrapi(laps+step,1,11)
	queue_redraw()


func _summary() -> void:
	var c := graphics.choices
	graphics_button.text = "Graphics    /    %s    /    %d FPS    ›" % [graphics.QUALITY[c[0]],graphics.limit()]


func _tyre(index: int) -> void:
	garage.config.tyre = index
	_refresh_tyres()


func _process(dt: float) -> void:
	_refresh_in -= dt
	if _refresh_in <= 0:
		_refresh_tyres()


func _refresh_tyres() -> void:
	_refresh_in = 1.0
	var cfg := garage.config
	var now := int(Time.get_unix_time_from_system())
	for i in 4:
		_tyres[i].disabled = cfg.available(i,now)==0
		_tyres[i].highlight(i==cfg.tyre)
	_launch.disabled = not cfg.ready()
	_launch.text = "SELECT TYRES" if _launch.disabled else "START RACE    ›"
	queue_redraw()


func _choose(index: int) -> void:
	mode = index
	if mode == Goal.GP:
		_page(EVENT)
	else:
		_start()


func _start() -> void:
	if loading or (mode == Goal.GP and not garage.config.ready()):
		return
	loading = true
	garage.config.save()
	_page(LOADING)
	await get_tree().process_frame
	await get_tree().process_frame
	start.emit()


func reset_loading() -> void:
	loading = false
	if mode != Goal.GP:
		_page(MODES)
		return
	garage.config.predict(selected,true)
	_page(EVENT if garage.config.ready() else GRID)


func _text(x: int,y: int,value: String,px := 18,color := UI.WHITE) -> void:
	draw_string(UI.DISPLAY if px>=27 else UI.BODY,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)


func _draw() -> void:
	var cfg := garage.config
	draw_rect(Rect2(Vector2.ZERO,size),UI.INK)
	if page == LOADING:
		draw_texture_rect(UI.LOGO,Rect2(532,196,216,108),false)
		_text(462,378,"FORMULA SPRINT",54)
		draw_rect(Rect2(415,420,450,4),UI.ACCENT)
		draw_string(UI.BODY,Vector2(290,475),("PREPARING GRID     /     "+COUNTRIES[selected]+"     /     "+cfg.WEATHER[cfg.forecast].to_upper()) if mode == Goal.GP else Goal.TITLES[mode].to_upper()+"    /    "+Goal.VENUES[mode],HORIZONTAL_ALIGNMENT_CENTER,700,19,UI.WHITE)
		return
	draw_texture_rect(UI.LOGO,Rect2(48,30,92,46),false)
	_text(157,67,"FORMULA SPRINT",34)
	for i in 4:
		var x := 495 + 188*i
		_text(x,62,["01    PADDOCK","02    MODES","03    CIRCUIT","04    STRATEGY"][i],18,UI.WHITE if page==i else MUTED)
		draw_rect(Rect2(x,94,166,3),UI.ACCENT if page==i else BORDER)
	draw_line(Vector2(50,96),Vector2(462,96),BORDER,2)
	if page == PADDOCK:
		if DisplayServer.get_name() != "headless":
			draw_texture_rect(garage.get_texture(),Rect2(435,112,845,480),false)
			draw_texture_rect(_fade,Rect2(435,112,144,480),false)
		_text(50,175,"GARAGE   /   01",19,UI.ACCENT)
		_text(46,265,"RACE DAY",88)
		_text(51,340,"LIVERY     /     "+cfg.COLOURS[cfg.paint].to_upper(),19)
		_text(50,655,"Tilt to steer     /     Right for gas     /     Left to brake",18,MUTED)
	elif page == MODES:
		for i in 4:
			var y := 128+i*111
			var tint: Color = [UI.ACCENT,Color("#ffd450"),Color("#53e5af"),Color("#50e6ff")][i]
			draw_rect(Rect2(50,y,1180,101),Color("#192132") if i!=3 else Color("#221936"))
			draw_rect(Rect2(50,y,6,101),tint)
			_text(78,y+46,Goal.TITLES[i].to_upper(),35)
			_text(80,y+78,Goal.VENUES[i],16,tint)
			if i in [1,2]:
				var earned := clampi(_records.get_value("medals",Goal.TITLES[i],0),0,3)
				for j in 3:
					draw_circle(Vector2(241+22*j,y+31),8,[Color("#cc8d63"),Color("#d1dded"),Color("#ffd653")][j] if j<earned else BORDER)
			_text(340,y+45 if i in [1,2] else y+57,Goal.TASKS[i],19)
			if i in [1,2]:
				var criteria := "Top 4   /   Top 2   /   Clean win in 78 s" if i==1 else "Survive 2   /   Survive 4   /   Clean win"
				_text(340,y+77,"Bronze   /   Silver   /   Gold      •      "+criteria,16,tint)
		_text(323,655,"Missions and Rush have unlimited retries. Clean means no cuts or early start.",18,MUTED)
	elif page == EVENT:
		var country: String = COUNTRIES[selected]
		for i in 3:
			var flag := Rect2(52+i*13,224,13,26) if selected!=Route.SPIELBERG else Rect2(52,224+i*9,39,9)
			draw_rect(flag,Color(Data.FLAGS[selected][i]))
		_text(109,246,country,20)
		_text(50,300,"Spa-Francorchamps" if selected==Route.SPA else Data.NAMES[selected],46)
		for i in 18:
			draw_line(Vector2(54+i*36,319),Vector2(54+i*36,509),Color("#17202f"))
		draw_polyline(_maps[selected],UI.WHITE,6,true)
		draw_circle(_maps[selected][0],9,UI.ACCENT)
		_text(50,560,"%.3f km    /    LAP DISTANCE" % (Data.LENGTHS[selected]/1000),18,MUTED)
		_text(780,260,"RACE LAPS",19,UI.ACCENT)
		_text(971,337,"%02d" % laps,48)
		_text(780,401,"RIVAL DIFFICULTY",19,UI.ACCENT)
		_text(780,560,"%.2f km    /    RACE DISTANCE" % (Data.LENGTHS[selected]*laps/1000),18,MUTED)
	else:
		_text(50,173,COUNTRIES[selected]+"    /    "+("1 LAP" if laps==1 else "%d LAPS" % laps),19,UI.ACCENT)
		_weather_icon(cfg.forecast)
		_text(46,270,cfg.WEATHER[cfg.forecast].to_upper(),86)
		_text(50,316,"Race forecast    /    "+Data.NAMES[selected],21,MUTED)
		_text(50,419,"BEST GRIP",18,MUTED)
		var best := cfg.recommended()
		_text(48,480,cfg.TYRES[best].to_upper(),54,cfg.RINGS[best])
		if not cfg.available(best,int(Time.get_unix_time_from_system())):
			_text(50,509,"Refilling. Choose another set or wait.",17,MUTED)
		_text(50,545,["Cool asphalt. Soft tyres grip best.","Cloud cover favours soft tyres.","Hot asphalt favours hard tyres.","Wet track. Slicks lose grip."][cfg.forecast],18)
		_text(306,655,"One use at lights out. Refill every 10 min.",17,MUTED)
		for col in [[542,"COMPOUND"],[792,"GRIP"],[925,"USES"],[1080,"REFILL"]]:
			_text(col[0],167,col[1],16,MUTED)
		var now := int(Time.get_unix_time_from_system())
		for i in 4:
			var y := 235+i*93
			draw_line(Vector2(536,y-46),Vector2(1228,y-46),BORDER)
			draw_arc(Vector2(555,y),13,0,TAU,32,cfg.RINGS[i],5,true)
			_text(792,y+10,"%d%%" % roundi(100*cfg.GRIP[cfg.forecast][i]),30,UI.WHITE if i!=best else UI.ACCENT)
			for j in 3:
				draw_rect(Rect2(925+j*26,y-6,21,12),cfg.RINGS[i] if j<cfg.available(i,now) else BORDER)
			var wait := cfg.next_use(i,now)
			_text(1080,y+7,"%02d:%02d" % [wait/60,wait%60] if wait else "Full",19,MUTED)

func _weather_icon(forecast: int) -> void:
	var centre := Vector2(432,242)
	if forecast in [0,2]:
		var shade := UI.ACCENT if forecast == 2 else Color("#ffce62")
		draw_circle(centre,23,shade,true,-1,true)
		for i in 12:
			var ray := Vector2.RIGHT.rotated(i*TAU/12)
			draw_line(centre+ray*31,centre+ray*43,shade,4,true)
	else:
		var shade := Color("#8faacf") if forecast == 3 else UI.WHITE
		draw_circle(centre + Vector2(-24,1),17,shade,true,-1,true)
		draw_circle(centre + Vector2(-2,-9),25,shade,true,-1,true)
		draw_circle(centre + Vector2(23,0),18,shade,true,-1,true)
		draw_rect(Rect2(centre + Vector2(-24,0),Vector2(47,18)),shade)
		if forecast == 3:
			for i in [-1,0,1]:
				var drop := centre + Vector2(i*19,25)
				draw_line(drop,drop+Vector2(-7,15),Color("#65b7ff"),4,true)
