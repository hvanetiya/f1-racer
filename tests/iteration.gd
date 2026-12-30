extends SceneTree

# After importing, run godot --headless --path . --script tests/iteration.gd
const Launcher = preload("res://launcher.tscn")
const Car = preload("res://car.gd")
const Race = preload("res://race.gd")
const DT := 1.0 / 60.0
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	if not condition and not failed:
		failed = true
		push_error(description)


func _tap(point: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.pressed = down
		root.push_input(event, true)


func _run() -> void:
	_test_weekend()
	_test_tilt()
	_test_graphics()
	var previous_cap := Engine.max_fps
	var app := Launcher.instantiate()
	app.aids.save_path = ""
	app.get_node("Menu/Setup").graphics.save_path = ""
	var weekend = app.get_node("Menu/Setup").garage.config
	weekend.save_path = ""
	weekend._roll = 0.02
	weekend.tyre = 2
	root.add_child(app)
	await process_frame
	_check(weekend.paint==8 and weekend.COLOURS[8]=="Midnight navy","Navy default")
	_tap(Vector2(258,390))
	_tap(Vector2(1090,643))
	_check(app.setup.page == app.setup.MODES, "Mode picker")
	_tap(Vector2(1100,175))
	_check(app.setup.page == app.setup.EVENT, "Grand Prix to circuit")
	_tap(Vector2(1090,643))
	_check(app.setup.page == app.setup.GRID, "Pre-race strategy")
	_tap(Vector2(651,514))
	_check(weekend.paint == 4 and weekend.forecast == 3 and weekend.tyre == 3, "Garage touch choices")
	_tap(Vector2(1090,643))
	_check(app.setup.loading, "Branded loading screen")
	for frame in 3:
		await process_frame
	var wet = app.game
	wet.set_physics_process(false)
	_check(wet.rain != null and wet.car.tyre_grip == 0.94 and wet.race.line.traction == 0.94, "Rain reaches physics and planner")
	_check(wet.car.model._paint_finish.albedo_color == wet.car.model.PAINT[4], "Selected paint")
	for ai in wet.race.rivals:
		_check(ai.visual._paint_finish.albedo_color != wet.car.model._paint_finish.albedo_color, "Distinct player colour")
		_check(ai.visual.wheels[0].mesh == wet.car.model.wheels[0].mesh, "Wet tyres for rivals")
	for use in 3:
		wet._restart()
		var now := int(Time.get_unix_time_from_system())
		_check(weekend.available(3, now) == 3 - use, "No use on grid")
		for tick in 260:
			wet._physics_process(DT)
		_check(weekend.available(3, now) == 2 - use, "One use at lights out")
	wet._restart()
	_check(app.game == null and app.setup.page == app.setup.GRID, "Empty tyre sends restart to garage")
	await process_frame # Let the previous race HUD leave the input tree.
	_tap(Vector2(650,418))
	_tap(Vector2(140,643))
	_tap(Vector2(140,643))
	_tap(Vector2(140,643))
	_check(weekend.tyre == 2 and app.setup.page == app.setup.PADDOCK, "Switch to available compound")
	_check(app.setup.graphics.recommend("Adreno (TM) 750") == 3, "Adreno 750 defaults to High")
	_check(app.setup.graphics.recommend("Adreno 610") == 1, "Keep low default on older GPUs")
	_tap(app.setup.graphics_button.get_global_rect().get_center())
	var panel = app.setup.panel
	_check(panel.visible, "Graphics menu")
	for row in 5:
		_tap(panel.buttons[row][1].get_global_rect().get_center())
	_tap(Vector2(1140, 62))
	_check(not panel.visible and panel.settings.choices == [1, 1, 1, 1, 1], "Graphics touch controls")
	panel._select(1, 0)
	app.setup.laps = 1
	for selection in app.setup.Data.NAMES.size():
		app.setup._page(app.setup.PADDOCK)
		weekend._roll = 0.70
		app.setup._select(selection)
		app.setup.panel._select(0, [1, 2, 3, 4, 1, 3, 4][selection])
		var assist: int = [2, 0, 1, 0, 2, 2, 2][selection]
		var visible: bool = selection in [0, 1, 4, 5, 6]
		_tap(app.setup.aids_button.get_global_rect().get_center())
		_check(app.aids.visible, "Driving aids screen")
		_tap(app.aids.buttons[0][assist].get_global_rect().get_center())
		_tap(app.aids.buttons[3][int(visible)].get_global_rect().get_center())
		_tap(Vector2(1140, 62))
		_check(not app.aids.visible, "Close driving aids")
		app.setup.panel._select(2, selection % 2)
		app._start()
		var game = app.game
		game.set_physics_process(false)
		_check(Engine.max_fps == game.graphics.limit(), "Frame cap")
		_check(Engine.physics_ticks_per_second == 60, "Frame cap affected physics")
		_check(game.chase.allow_blur == (game.graphics.detail >= 3), "Edge blur preset")
		_check(game.circuit.high_quality == (game.graphics.detail >= 2), "Track quality")
		var circuit = game.circuit
		var route = circuit.route
		var car: Car = game.car
		_check(game.race.assist == assist and is_instance_valid(game.race.guide) == visible, "Aid settings")
		_check(circuit.start_lights.size() == 5, "Gantry present on every track")
		var length := 0.0
		for i in route.count:
			length += route.center[i].distance_to(route.center[i - 1])
			_check(absf(route.locate(route.center[i], i * route.step) - i) < 0.01, "Wrong circuit branch")
		_check(absf(length - route.length) < 0.01, "Length mismatch")
		_check(game.race.rank == 3 and game.race.rivals.size() == 5, "Grid")
		if selection == 0:
			_test_grid(game)
			_test_traffic(game)
			_test_stewards(game)
		if selection == Race.Route.SPA:
			_check(length > 7003.99 and length < 7004.01, "Spa distance")
			_check(absf(route.height(901) + 41) < 0.05, "Eau Rouge compression")
			_check(route.height(1175) - route.height(901) > 38, "Raidillon climb")
			_check(absf(route.height(2230) - 61.2) < 0.05, "Kemmel summit")
			_check(absf(route.height(-1) - route.height(1)) < 0.05, "Spa seam")
		_tap(game.timing.pause_button.get_global_rect().get_center())
		_check(game.paused, "Pause")
		_tap(game.timing.aids_button.get_global_rect().get_center())
		_check(app.aids.visible and game.paused, "Paused settings")
		_tap(app.aids.buttons[1][1].get_global_rect().get_center())
		_tap(app.aids.buttons[2][2].get_global_rect().get_center())
		_tap(Vector2(1140, 62))
		_check(game.paused and game.race.brake_assist == 1 and game.race.speed_assist == 2, "Pedal settings")
		_tap(game.timing.resume.get_global_rect().get_center())
		_check(not game.paused, "Resume")
		# Follow every timing gate without replacing the user's best time.
		game.timing.best = 0.001
		for metre in range(-24, ceili(length) + 5, 3):
			var dist := wrapf(metre, 0, length)
			car.position = route.point(dist)
			circuit.check_rail(car, DT)
			_check(absf(game.race.gap(circuit.distance, dist)) < 0.1, "Circuit distance")
			game.timing.advance(circuit.distance, 0.05)
			game.race.update(circuit.distance, 0.05, game.timing.lap > 1)
		_check(game.race.finished and game.timing.last_lap > 60, "Finish")
		game._restart()
		_check(game.timing.lap == 0 and car.velocity == Vector2.ZERO, "Restart")
		_check(game.race.assist == assist and game.race.show_line == visible, "Restart aid settings")
		_test_map(game.race)
		_test_line(game.race)
		if selection == 0:
			_test_pedals(game.race)
			_test_pass(game.race)
			game._restart()
		if selection == Race.Route.SPIELBERG:
			_test_spielberg(game)
		_drive_lap(game, false)
		game._restart()
		_drive_lap(game, true)
		game._restart()
		if selection == 0:
			car.set_controls(0, 1, 0)
			for i in 1600:
				car.advance(DT)
			_check(car.gear == 8 and car.velocity.length() > 85, "Automatic shifts")
			car.set_controls(0, 1, 1)
			for i in 360:
				car.advance(DT)
			_check(car.velocity == Vector2.ZERO and car.gear == 1, "Brake priority")
			for sample in [[60, 0, 1.0], [60, 8, 0.52], [307, 6.6, 0.9], [307, -8, 0.32]]:
				car.position = route.at(sample[0], sample[1])
				circuit.check_rail(car, DT)
				_check(is_equal_approx(car.surface_grip, sample[2]), "Surface grip")
		print(route.title, "  ", snapped(length, 0.01), " m")
		app._return_to_menu()
		_check(Engine.max_fps == previous_cap, "Frame cap restored")
		await process_frame
	await _test_modes(app)
	for i in 25:
		await process_frame
	print("Iteration smoke test ", "FAILED" if failed else "passed")
	quit(1 if failed else 0)


func _test_weekend() -> void:
	var cfg := preload("res://weekend.gd").new()
	cfg.save_path = "user://test_garage.cfg"
	cfg.paint = 6
	cfg.tyre = 0
	var now := int(Time.get_unix_time_from_system())
	for track in cfg.RAIN_CHANCE.size():
		cfg._roll = (cfg.RAIN_CHANCE[track] - 0.5) / 100.0
		cfg.predict(track)
		_check(cfg.forecast == cfg.RAIN, "Auto rain below track threshold")
		cfg._roll += 0.01
		cfg.predict(track)
		_check(cfg.forecast != cfg.RAIN, "Dry above track threshold")
	for i in 4:
		cfg._roll = [0.70, 0.50, 0.92, 0.01][i]
		cfg.predict(0)
		_check(cfg.forecast == i and cfg.recommended() == [0, 0, 2, 3][i], "Weather grip order")
	_check(cfg.traction() < cfg.GRIP[cfg.RAIN][3] and cfg.GRIP[0][0] > 1.0, "Soft grip in rain and dry")
	for i in 3:
		_check(cfg.consume(now), "Three soft starts")
	_check(not cfg.consume(now) and cfg.available(1, now) == 3, "Independent reserves")
	var restored := preload("res://weekend.gd").new()
	restored.save_path = cfg.save_path
	restored.load_settings()
	_check(restored.paint == 6 and restored.tyre == 0, "Saved garage")
	_check(restored.available(0, now + 599) == 0 and restored.next_use(0, now + 599) == 1, "Cooldown persists")
	_check(restored.available(0, now + 600) == 1 and restored.available(0, now + 1800) == 3, "Offline refills")
	_check(restored.consume(now + 650) and restored.next_use(0, now + 650) == 550, "Refill progress retained")


func _test_graphics() -> void:
	var prefs := preload("res://graphics.gd").new()
	_check(prefs.recommend("Unknown") == 1, "Unrecognized device default")
	_check(prefs.recommend("Immortalis-G720") == 3, "Immortalis profile")
	prefs.refresh = 60
	prefs.choices.assign([4, 3, 3, 1, 1])
	var screen := Vector2(2560, 1440)
	prefs.begin(screen)
	_check(prefs.target == 60 and prefs.scale == 1 and prefs.detail == 4, "Refresh limit")
	# One bad second must not trigger scaling. Long pauses reset sampling.
	prefs.reset_sample(0)
	for frame in 30:
		prefs.sample(0.04)
	prefs.sample(3.0)
	_check(prefs.scale == 1, "Transient drop")
	for frame in 110:
		prefs.sample(0.04)
	_check(prefs.scale < 1 and prefs.detail == 4, "Lower clarity first")
	for frame in 1100:
		prefs.sample(DT)
	_check(prefs.scale == 1 and prefs.detail == 4, "Stable recovery")
	for frame in 900:
		prefs.sample(0.04)
	_check(prefs.detail == 1 and prefs.scale == 0.5, "Adaptive floor")
	_check(prefs.choices == [4, 3, 3, 1, 1], "Adaptive scaling changed preferences")
	prefs.refresh = 120
	prefs.choices.assign([3, 2, 2, 0, 1])
	prefs.begin(screen)
	for frame in 580:
		prefs.sample(0.05)
	_check(prefs.target == 90 and prefs.detail == 3 and prefs.scale == 0.8, "Manual graphics lock")
	prefs.choices.assign([1, 0, 0, 1, 0])
	prefs.begin(screen)
	_check(prefs.target == 30 and prefs.scale < 0.6, "Low pixel budget")
	print("Graphics adaptation passed" if not failed else "Graphics adaptation failed")


func _test_grid(game) -> void:
	var race: Race = game.race
	var timing = game.timing
	_check(timing._ahead(0,1) and not timing._ahead(1,0), "Timing strip grid order")
	race.rivals[1].progress = 1
	_check(timing._ahead(1,0), "Timing strip overtake")
	race.rivals[0].finished = true
	race.rivals[0].finish_order = 1
	race.rivals[1].finished = true
	race.rivals[1].finish_order = 2
	_check(timing._ahead(0,1), "Timing strip preserves finish order")
	game._restart()
	for wheel in race.player.model.wheels:
		var outer: float = absf(wheel.position.x) + wheel.get_aabb().end.x
		_check(outer <= 1.001 and outer >= 0.98, "Wheel width")
	var gas := Vector2(960, 500)
	_tap(Vector2(300, 500))
	_check(not race.jumped, "Brake on grid")
	game._set_paused(true)
	game._physics_process(DT)
	_check(race.countdown == Race.START_TIME, "Pause on grid")
	game._set_paused(false)
	var transitions := 0
	for i in 270:
		var previous := race.lights
		game._physics_process(DT)
		if race.lights != previous:
			transitions += 1
			_check(game.circuit.start_lights.size()==5,"Five mounted clusters")
			for j in 5:
				_check((game.circuit.start_lights[j].albedo_color.r > 1.0) == (j < race.lights),"Gantry sync")
			_check(game.sound.light.playing if race.lights else game.sound.go.playing, "Start cue")
		if race.countdown == 0:
			break
	_check(transitions == 6 and race.lights == 0 and not race.jumped, "Five lights and lights out")
	game.controls._update_touch(1, gas, true)
	for i in 30:
		game._physics_process(DT)
	var clean := race.player.velocity.length()
	_check(clean > 1.0 and not race.jumped, "Clean start")
	game._restart()
	_tap(gas)
	_check(race.jumped, "Early throttle tap")
	game.controls._update_touch(1, gas, true)
	for i in 270:
		game._physics_process(DT)
		if race.countdown == 0:
			break
	_check(race.player.velocity == Vector2.ZERO, "Grid lock")
	for i in 30:
		game._physics_process(DT)
	_check(race.player.velocity.length() < clean * 0.6, "Launch penalty")
	for i in 70:
		game._physics_process(DT)
	_check(race.launch_power() == 1, "Penalty expires")
	game._restart()
	_check(not race.jumped and race.lights == 0 and not game.sound.go.playing, "Reset start")


func _test_traffic(game) -> void:
	var race: Race = game.race
	var car := race.player
	var route := race.route
	var runs := []
	for delay in [12, 12, 70]:
		game._restart()
		race.countdown = 0
		for tick in 300:
			if tick == delay:
				game.controls._update_touch(1, Vector2(960, 500), true)
			game._physics_process(DT)
			if tick == 10:
				for ai in race.rivals:
					_check(ai.speed == 0, "Rival jumped the lights")
		runs.append([race.rank, race.rivals[2].progress])
	_check(runs[0] == runs[1], "Launch changed on restart")
	_check(runs[0][0] <= 3 and runs[0][0] < runs[2][0], "Good reaction should beat a late start")
	game._restart()
	race.countdown = 0
	for tick in 480:
		game._physics_process(DT)
		_check(car.impact == 0 and not race.retired, "Rivals must avoid the stopped player")
	_check(race.rank == Race.GRID_SIZE and race.control.yellow, "Stalled car bypass and caution")
	game._restart()
	var ai := race.rivals[0]
	for other in race.rivals:
		other.finished = ai != other
	race.seconds = 6
	race.progress = 200
	race._lane = 0
	race._along = 42
	ai.lane = 2.58
	ai.speed = 45
	ai.progress = 199
	ai.lateral_speed = -4
	ai.passing = true
	ai.pass_car = race.rivals.size()
	ai.pass_lane = -3
	for tick in 40:
		race._decide(ai, DT)
		_check(ai.lane >= Race.WIDTH, "Rival squeezed player while passing")
	_check(not race._clear(ai, -3), "Rival merged across player")
	ai.progress = 175
	ai.lane = 0
	ai.speed = 78
	ai.passing = false
	race._decide(ai, DT)
	_check(ai.target < ai.speed, "Rival must brake for a slower car")
	ai.lane = 3
	race.control.hazard(245)
	race._decide(ai, DT)
	_check(ai.target < 65 and not ai.passing, "Caution speed and passing")
	game._restart()
	race.countdown = 0
	car.position = route.point(100, 9.99)
	car.velocity = Vector2(28, -35)
	game._physics_process(DT)
	_check(game.paused and race.retired and race.finished and not game.timing.resume.visible, "Wall crash must retire")
	_check(car.velocity == Vector2.ZERO, "Crash stopped car")
	game._pause()
	_check(game.paused, "Cannot resume a retirement")
	game._restart()
	_check(not game.paused and not race.retired and not race.finished, "Recovery after retirement")
	race.countdown = 0
	car.position = route.point(100, 9.99)
	car.velocity = Vector2(3, -35)
	game._physics_process(DT)
	_check(not race.retired, "Minor scrape should be survivable")
	game._restart()
	race.countdown = 0
	ai.progress = 105
	car.position = route.point(100, ai.lane)
	car.velocity = Vector2(0, -28)
	game._physics_process(DT)
	_check(race.retired, "Heavy rear-end collision")
	game._restart()


func _test_stewards(game) -> void:
	var race: Race = game.race
	var rules := race.control
	_check(not rules.beyond_line(6.8, 0, Vector3.FORWARD), "Legal kerb use")
	_check(rules.beyond_line(-7.15, 0, Vector3.FORWARD), "Four wheels over line")
	_check(not rules.beyond_line(7.15, 0.4, Vector3.FORWARD), "One tyre still on circuit")
	for n in 4:
		for tick in 60:
			rules.observe(DT, true, false, 1, 0)
		_check(rules.strikes == n + 1 and rules.invalid, "One strike per excursion")
		for tick in 30:
			rules.observe(DT, false, false, 1, 0)
		if n == 2:
			_check(rules.penalty == 0 and "FINAL" in rules.message, "Last warning")
	_check(rules.penalty == 5, "Fourth track limits violation")
	var timing = game.timing
	var saved_path: String = timing.save_path
	timing.save_path = "user://test_invalid_lap.cfg"
	timing.lap = 1
	timing.best = 0
	timing.elapsed = 82.0
	timing._checkpoint = race.route.gates.size()
	timing._previous = race.route.length - 1
	timing.advance(1, DT)
	timing.save_path = saved_path
	_check(timing.last_invalid and timing.best == 0 and not rules.invalid, "Invalid best lap excluded")
	game._restart()
	rules = race.control
	rules.observe(DT, true, false, 1, 0)
	rules.observe(DT, true, false, 0, 1)
	_check(rules.give_back == 1, "Off-track pass detected")
	rules.observe(DT, false, false, 2, 1)
	_check(rules.give_back == 1, "Must let the right car past")
	rules.observe(DT, false, false, 3, 0)
	_check(rules.give_back == 0 and rules.penalty == 0, "Returned place")
	game._restart()
	rules = race.control
	rules.observe(DT, false, true, 1, 0)
	rules.observe(DT, false, true, 0, 1)
	_check(rules.give_back == 1 and rules.yellow, "Passing under yellow")
	rules.observe(DT, false, false, 0, 1)
	_check(rules.green > 0 and not rules.yellow, "All clear after caution")
	for tick in 310:
		rules.observe(DT, false, false, 0, 1)
	_check(rules.penalty == 10 and rules.give_back == 0, "Kept advantage")
	race.rivals[0].progress = race.route.length - 4
	race.rivals[0].speed = 45
	race.rank = 1
	race.seconds = 95
	race.finish()
	_check(race.classifying, "Provisional result while penalty runs")
	for tick in 610:
		race.update(0, DT, false)
	_check(race.finished and race.rank == 2 and race.seconds + rules.penalty == 105, "Penalty changes result")
	game._restart()
	_check(race.control.strikes == 0 and race.control.penalty == 0, "Clear stewards on restart")


func _test_map(race: Race) -> void:
	var map := preload("res://approach_map.gd").new()
	var route := race.route
	var start := route.point(0)
	map._camera(race, 0)
	var at_rest := map._project(route.point(0, 6), 0)
	race.player.velocity = Vector2(0, -86)
	map._camera(race, route.length)
	_check(map._project(start, 0).distance_to(map.CENTER) < 0.1, "Map lap wrap")
	var near := map._project(route.point(0, 6), 0)
	var far := map._project(route.point(90, 6), 90)
	var far_left := map._project(route.point(90, -6), 90)
	_check(near.x > at_rest.x and far.y < near.y, "Map speed perspective")
	_check(far.distance_to(far_left) < 1.5 * near.distance_to(map.CENTER), "Map depth")
	for station in range(0, int(route.length), 15):
		map._camera(race, station)
		var p := map._project(route.point(station + 36), 36)
		_check(p.is_finite() and p.distance_to(map.CENTER) < 320, "Map turn projection")
	race.player.velocity = Vector2.ZERO


func _test_line(race: Race) -> void:
	var plan := race.line
	var n := race.route.count
	var center := PackedFloat32Array()
	center.resize(n)
	var baseline := plan._lap_time(center, plan._speeds(center, PackedFloat32Array()))
	_check(plan.seconds < baseline, race.route.title + " line slower than centre")
	for i in n:
		_check(absf(plan.offset[i]) <= plan.LIMIT, "Line outside margins")
		_check(absf(plan.offset[i] - plan.offset[i - 1]) < 1.5, "Abrupt lane change")
		_check(plan.speed[i] > 0 and plan.speed[i] <= plan.brake_limit[i], "Infeasible speed")
	if race.route.id == 0:
		# Monza's first chicane needs an outside entry and two opposite apexes.
		_check(plan.lane_at(870) < -2 and plan.lane_at(924) > 3 and plan.lane_at(960) < -3, "Chicane")
		_check(race.guide.cue(300, 10) == race.guide.CLEAR, "Slow approach")
		_check(race.guide.cue(300, 27) == race.guide.LIFT, "Lift warning")
		_check(race.guide.cue(300, 40) == race.guide.BRAKE, "Braking warning")
	print("Predicted lap %.2fs (centre %.2fs)" % [plan.seconds, baseline])


func _test_tilt() -> void:
	var tilt := preload("res://tilt.gd").new()
	tilt.sample(DT, 0, Vector3(1, -9, 0))
	tilt.centre()
	_check(is_zero_approx(tilt.sample(DT, 0, Vector3(1, -9, 0))), "Tilt neutral")
	_check(tilt.sample(DT, -2, Vector3(1.5, -9, 0)) > 0, "Gyro clockwise")
	_check(tilt.sample(DT, 0, Vector3.ZERO) == 0 and not tilt.valid, "Flat phone")
	var prev := 0.0
	for angle in range(2, 36):
		var amount := tilt.steering(angle)
		_check(amount > prev and amount == -tilt.steering(-angle), "Proportional tilt")
		prev = amount
	tilt.full_lock = 15
	_check(tilt.steering(15) == 1, "High sensitivity")
	tilt.full_lock = 60
	_check(tilt.steering(15) < 0.25, "Low sensitivity")


func _test_pedals(race: Race) -> void:
	race._last_distance = 900
	race.player.velocity = Vector2(0, -48)
	race.speed_assist = 0
	race.brake_assist = 0
	_check(race.pedals(1, 0) == Vector2.RIGHT, "Both pedal aids off")
	race.speed_assist = 1
	_check(race.pedals(1, 0) == Vector2.ZERO, "Limit cuts throttle without braking")
	race.brake_assist = 1
	var light := race.pedals(1, 0)
	race.brake_assist = 2
	var strong := race.pedals(1, 0)
	_check(strong.x == 0 and strong.y > light.y and light.y > 0, "Brake strength")
	race.speed_assist = 2
	race.player.velocity = Vector2.ZERO
	_check(race.pedals(0, 0) == Vector2.ZERO, "Auto requires initial gas")
	race.pedals(1, 0)
	_check(race.pedals(0, 0) == Vector2.RIGHT, "Auto throttle")
	_check(race.pedals(1, 1) == Vector2.DOWN, "Brake overrides auto")
	race.player.surface_grip = 0.52
	_check(race.pedals(0, 0).x == 0 and not race.auto_armed, "Auto cancels off track")


# A slower rival holds the middle of the straight. Use the default tilt curve,
# steer out, unwind, then hold the phone level while the cars overlap.
func _test_pass(race: Race) -> void:
	var tilt := preload("res://tilt.gd").new()
	var car := race.player
	var saved := race.assist
	for level in [1, 2]:
		race.reset()
		race.assist = level
		car.position = race.route.point(250)
		car.velocity = Vector2(0, -52)
		var ai := race.rivals[0]
		for other in race.rivals:
			other.finished = other != ai
		ai.lane = 0
		ai.progress = 275
		for tick in 136:
			race._last_distance = -car.position.z
			race.progress = race._last_distance
			race._lane = car.position.x
			var angle := 9.0 if tick < 34 else (-7.38 if tick < 62 else 0.0)
			car.set_controls(race.steering(tilt.steering(angle), DT), 1, 0)
			car.advance(DT)
			ai.progress += 39 * DT
			_check(absf(car.position.x) < 4.8, "Pass outside track")
			if absf(ai.progress + car.position.z) < Race.GAP:
				_check(car.position.x > Race.WIDTH, "Assist pulled into rival")
		_check(-car.position.z > ai.progress + Race.GAP, "Pass incomplete")
	race.assist = saved


# Run the original reference lap and another with the actual pedal controller.
func _drive_lap(game, automatic: bool) -> void:
	var race: Race = game.race
	var car := race.player
	var route := race.route
	var saved := race.assist
	if automatic:
		race.brake_assist = 2
		race.speed_assist = 2
	for ai in race.rivals:
		ai.finished = true
	car.velocity = Vector2(0, -15)
	race.assist = 0
	_check(race.steering(-0.2, DT) == -0.2, "Manual steering")
	race.assist = 1
	var light := race.steering(0.0, DT)
	race.assist = 2
	_check(light > 0 and race.steering(0.0, DT) > light, "Assist strength")
	_check(race.steering(-0.8, DT) == -0.8, "Driver override")
	car.velocity = Vector2.ZERO
	_check(race.steering(0, DT) == 0, "Stationary steering")
	var previous := 0.0
	for tick in 12000:
		var speed := car.velocity.length()
		var sample := wrapf(game.circuit.distance + speed * 0.09, 0, route.length) / route.step
		var i := floori(sample)
		var target := lerpf(race.line.speed[i], race.line.speed[(i + 1) % route.count], sample - i)
		var steer := race.steering(0.0, DT)
		_check(absf(previous - steer) < 0.12, "Steering jump")
		previous = steer
		if automatic:
			var pedals := race.pedals(float(tick == 0), 0)
			car.set_controls(steer, pedals.x, pedals.y)
		else:
			car.set_controls(steer, (target - speed) * 1.6, (speed - target) * 1.2)
		car.advance(DT)
		game.circuit.check_rail(car, DT)
		race.update(game.circuit.distance, DT, false)
		_check(car.surface_grip == 1.0, route.title + " ran wide at " + str(game.circuit.distance))
		if race.progress >= route.length:
			break
	_check(race.progress >= route.length, route.title + " lap incomplete")
	race.assist = saved


# Run a full field on the hills with the default aids, only holding gas.
func _test_spielberg(game) -> void:
	var race: Race = game.race
	var route := race.route
	var car := race.player
	_check(route.length == 4318 and absf(route.height(1310) - 65.0) < 0.01, "Austrian summit")
	_check(route.height(-1) == route.height(1), "Seam at start line")
	for i in route.count:
		var grade := (route.altitude[i] - route.altitude[i-1]) / route.step
		_check(grade >= -0.094 and grade <= 0.121, "Grade outside circuit bounds")
	var saved := Vector3i(race.assist, race.brake_assist, race.speed_assist)
	race.assist = 1
	race.brake_assist = 2
	race.speed_assist = 1
	race.countdown = 0
	var seen_speed := false
	var seen_dive := false
	var seen_pass := false
	var last_yaw: float = game.camera.rotation.y
	for tick in 7600:
		var steer := race.steering(0, DT)
		var pedals := race.pedals(1, 0)
		car.set_controls(steer, pedals.x, pedals.y)
		car.advance(DT)
		game.circuit.check_rail(car, DT)
		race.update(game.circuit.distance, DT, false)
		car.present(1.0)
		game.chase.follow(game.camera, car, route, game.circuit.distance, DT)
		var yaw: float = game.camera.rotation.y
		_check(absf(angle_difference(last_yaw, yaw)) < 0.09, "Camera yaw jump")
		last_yaw = yaw
		_check(game.camera.position.y - car.position.y > 0.75, "Camera below hillside")
		_check(car.surface_grip == 1.0, "Austria default assist ran wide at " + str(race.progress))
		seen_speed = seen_speed or (game.camera.fov > 61 and game.chase._edges[0].visible)
		seen_dive = seen_dive or car.model.chassis.rotation.x < -0.012
		for ai in race.rivals:
			var travel := ai.current.origin - ai.previous.origin
			if travel.length() > 0.2:
				_check(travel.dot(-ai.current.basis.z) > 0, "Rival slid backwards")
			if absf(ai.lateral_speed) > 2.0 and ai.speed > 25 and travel.length() > 0.2:
				seen_pass = true
				_check(travel.angle_to(-ai.current.basis.z) < 0.15, "Rival heading during pass")
		if race.progress >= route.length:
			break
	_check(race.progress >= route.length and seen_pass and seen_speed and seen_dive, "Traffic lap")
	race.assist = saved.x
	race.brake_assist = saved.y
	race.speed_assist = saved.z
	game._restart()
	_check(is_equal_approx(game.camera.fov, Car.CAMERA_FOV) and not game.chase._edges[0].visible, "Reset chase")

func _test_modes(app) -> void:
	var cfg = app.setup.garage.config
	var saved = cfg._full_at.duplicate()
	var goal := preload("res://challenge.gd").new()
	goal.mode = goal.COMEBACK
	_check(goal.grade(1,true,74)==3 and goal.grade(1,false,74)==2 and goal.grade(4,true,80)==1 and goal.grade(5,true,77)==0,"Comeback medals")
	goal.mode = goal.KNOCKOUT
	for i in 6:
		goal.survived = i
		_check(goal.grade(1,true,85)==[0,0,1,1,2,3][i],"Knockout medals")
	app.setup.panel._select(0,1)
	var records := ConfigFile.new()
	goal.mode = goal.APEX
	for stage in range(1,6):
		goal.level = stage
		_check(goal.available(records)==stage,"Sequential unlock")
		records.set_value("medals",goal.key(stage),1)
		goal.hits = 12
		_check(goal.grade(1,true,goal.deadline())==3 and goal.grade(1,true,goal.deadline()+1)==0,"Gate timer")
	goal.mode = goal.DEFENCE
	_check(goal.available(records)==1,"Separate careers")
	goal.led = 94
	_check(goal.grade(1,true,90)==2,"Level five lead target")
	app.setup._records = records
	app.setup._page(app.setup.MODES)
	_check(app.setup.stages[goal.APEX]==5,"Open highest unlocked level")
	_tap(Vector2(828,558))
	_check(app.setup.stages[goal.APEX]==4,"Select earlier level")
	app.setup._records = ConfigFile.new()
	for mode in [3,1,2,4,5]:
		app.setup._page(app.setup.MODES)
		_tap(Vector2(1100,163+79*mode))
		for i in 3:
			await process_frame
		var game = app.game
		game.set_physics_process(false)
		game._restart()
		var race: Race = game.race
		goal = race.goal
		_check(race.rivals.size()==(0 if mode==goal.APEX else 5) and goal.mode==mode,"Race grid")
		race.assist = 1
		race.brake_assist = 2
		race.speed_assist = 1
		game.timing.best = 0.001
		if mode in [goal.DEFENCE,goal.APEX]:
			_check(race.rank==1 and goal.level==1,"New mission start")
			_drive_mission(game)
			print("Led ",goal.led," gates ",goal.hits," rank ",race.rank," strikes ",race.control.strikes)
			_check(race.finished and goal.medal>0 and not race.retired,"Playable "+goal.TITLES[mode])
			game._restart()
			_check(goal.hits==0 and goal.led==0 and goal.passed==0,"New mission retry")
			app._return_to_menu()
			await process_frame
			continue
		if goal.mission():
			_check(race.rank == (6 if mode==goal.COMEBACK else 3),"Mission grid")
			_drive_mission(game)
			_check(goal.medal==3 and race.finished and not race.retired, "Gold attainable in "+goal.TITLES[mode])
			game._restart()
		var max_lane := 0.0
		var peak_bank := 0.0
		for tick in 7600:
			if tick==266:
				game.controls.active_touches[0]="throttle"
			if mode==goal.RUSH and tick in [1050,2300]:
				game.controls.active_touches.clear()
			if mode==goal.RUSH and tick in [1080,2330]:
				game.controls.active_touches[0]="throttle"
			game._physics_process(DT)
			max_lane = maxf(max_lane,absf(race._lane))
			peak_bank = maxf(peak_bank,absf(game.car.road_bank))
			if mode==goal.RUSH and race.seconds>0:
				_check(game.car.brake_input==0 and game.car.throttle_input==game.controls.get_throttle_input(),"Rush manual pedals")
			if race.finished:
				break
		print(goal.TITLES[mode]," time ",race.seconds," rank ",race.rank," medal ",goal.medal," peak lane ",max_lane," metres ",race.progress," retired ",race.retired," cuts ",race.control.strikes," survived ",goal.survived)
		if mode==goal.RUSH:
			_check(peak_bank>0.25 and race.finished and not race.retired and race.progress>=5459,"Banked race")
		else:
			_check(goal.medal<3,"Holding throttle should not guarantee gold")
		game._restart()
		_check(goal.medal==0 and goal.survived==0 and not race.finished,"Challenge retry")
		app._return_to_menu()
		await process_frame
	_check(cfg._full_at==saved,"Challenge attempts leave tyres untouched")

# Drive a repeatable passing line with the real tyre model and five opponents.
func _drive_mission(game) -> void:
	var race: Race = game.race
	var car := race.player
	var comeback := race.goal.mode == race.goal.COMEBACK
	race.countdown = 0
	for tick in 7600:
		var d: float = game.circuit.distance
		var speed := car.velocity.length()
		var preview := 5 + speed*0.41
		var offset := race.line.lane_at(d+preview)
		if race.progress <= (130 if comeback else 140):
			offset = 4.95 if comeback else 0.0
		if race.goal.mode == race.goal.APEX:
			for i in race.centres.size():
				var dist := absf(race.progress+preview-race._gate_distance(i))
				offset = lerpf(offset,race.centres[i],1.0-smoothstep(10,105,dist))
		var steer := car.assisted_steering(0,race.route.point(d+preview,offset),0.89)
		var target := race.line.brake_speed_at(d+speed*0.12)*(0.964 if comeback else 0.983)
		if race.goal.mode == race.goal.APEX:
			target *= 0.89
		car.set_controls(steer,(target-speed)*1.5,(speed-target)*1.15)
		car.advance(DT)
		game.circuit.check_rail(car,DT)
		race.update(game.circuit.distance,DT,false)
		if race.goal.mode != race.goal.KNOCKOUT and not race.finished and not race.classifying:
			game.timing.advance(game.circuit.distance,DT)
			if game.timing.lap>1:
				race.finish()
		if race.finished:
			break
	print(race.goal.TITLES[race.goal.mode]," reference run ",race.seconds," medal ",race.goal.medal)
