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
	var app := Launcher.instantiate()
	root.add_child(app)
	await process_frame
	app.setup.laps = 1
	for selection in 5:
		app.setup._select(selection)
		app.setup._preset(selection % 2)
		var assist: int = [2, 0, 1, 0, 2][selection]
		var visible := selection in [0, 1, 4]
		_tap(app.setup._assists[assist].get_global_rect().get_center())
		_tap(app.setup._guides[int(visible)].get_global_rect().get_center())
		app._start()
		var game = app.game
		game.set_physics_process(false)
		var circuit = game.circuit
		var route = circuit.route
		var car: Car = game.car
		_check(game.race.assist == assist and is_instance_valid(game.race.guide) == visible, "Aid settings")
		var length := 0.0
		for i in route.count:
			length += route.center[i].distance_to(route.center[i - 1])
			_check(absf(route.locate(route.center[i], i * route.step) - i) < 0.01, "Wrong circuit branch")
		_check(absf(length - route.length) < 0.01, "Length mismatch")
		_check(game.race.rank == 3 and game.race.rivals.size() == 5, "Grid")
		_tap(game.timing.pause_button.get_global_rect().get_center())
		_check(game.paused, "Pause")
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
		_test_line(game.race)
		_drive_lap(game)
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
		await process_frame
	for i in 25:
		await process_frame
	print("Iteration smoke test ", "FAILED" if failed else "passed")
	quit(1 if failed else 0)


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


# Only the test operates the pedals. Use the real steering filter, tyres and
# surface checks, starting from the grid without traffic or position resets.
func _drive_lap(game) -> void:
	var race: Race = game.race
	var car := race.player
	var route := race.route
	var saved := race.assist
	for ai in race.rivals:
		ai.finished = true
	car.velocity = Vector2(0, -15)
	race.assist = 0
	_check(race.steering(-0.2) == -0.2, "Manual steering")
	race.assist = 1
	var light := race.steering(0.0)
	race.assist = 2
	_check(light > 0 and race.steering(0.0) > light, "Assist strength")
	_check(race.steering(-0.8) == -0.8, "Driver override")
	car.velocity = Vector2.ZERO
	_check(race.steering(0) == 0, "Stationary steering")
	var previous := 0.0
	for tick in 12000:
		var speed := car.velocity.length()
		var sample := wrapf(game.circuit.distance + speed * 0.09, 0, route.length) / route.step
		var i := floori(sample)
		var target := lerpf(race.line.speed[i], race.line.speed[(i + 1) % route.count], sample - i)
		var steer := race.steering(0.0)
		_check(absf(previous - steer) < 0.12, "Steering jump")
		previous = steer
		car.set_controls(steer, (target - speed) * 1.6, (speed - target) * 1.2)
		car.advance(DT)
		game.circuit.check_rail(car, DT)
		race.update(game.circuit.distance, DT, false)
		_check(car.surface_grip == 1.0, route.title + " ran wide at " + str(game.circuit.distance))
		if race.progress >= route.length:
			break
	_check(race.progress >= route.length, route.title + " lap incomplete")
	race.assist = saved
