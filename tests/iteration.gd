extends SceneTree

# After importing, run godot --headless --path . --script tests/iteration.gd
const Launcher = preload("res://launcher.tscn")
const Car = preload("res://car.gd")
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
		app._start()
		var game = app.game
		game.set_physics_process(false)
		var circuit = game.circuit
		var route = circuit.route
		var car: Car = game.car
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
