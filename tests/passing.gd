extends SceneTree

# Counterfactual on the Monza straight. Compare a fixed line target with
# the live controller under the same tilt sequence and traffic geometry.
const Race = preload("res://race.gd")
const Tilt = preload("res://tilt.gd")
const DT := 1.0 / 60.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var car := RaceCar.new()
	root.add_child(car)
	var route := Race.Route.new()
	var race := Race.new()
	root.add_child(race)
	race.setup(route,car,Race.RacingLine.new(route))
	var failed := false
	print("assist,tilt_deg,target,min_separation_m,peak_offset_m,final_lead_m,clear")
	for level in [1,2]:
		for angle in [5,7,9,11]:
			for fixed in [true,false]:
				var clear := _pass(race,level,angle,fixed)
				if not fixed and angle == 9 and not clear:
					failed = true
	quit(int(failed))


func _pass(race: Race,level: int,angle: int,fixed: bool) -> bool:
	race.reset()
	race.assist = level
	var car := race.player
	var tilt := Tilt.new()
	car.position = race.route.point(250)
	car.velocity = Vector2(0,-52)
	var ai := race.rivals[0]
	for other in race.rivals:
		other.finished = other != ai
	ai.lane = 0
	ai.progress = 275
	var nearest := INF
	var peak := 0.0
	for tick in 136:
		race._last_distance = -car.position.z
		race.progress = race._last_distance
		race._lane = car.position.x
		var degrees := float(angle) if tick < 34 else (-0.82*angle if tick < 62 else 0.0)
		var input := tilt.steering(degrees)
		var steer: float
		if fixed:
			# Baseline holds the planned target throughout the pass.
			var d := race.progress + RaceCar.ASSIST_LOOKAHEAD + car.velocity.length()*RaceCar.ASSIST_TIME
			steer = car.assisted_steering(input,race.route.point(d,race.line.lane_at(d)),RaceCar.ASSIST_STRENGTH[level])
		else:
			steer = race.steering(input,DT)
		car.set_controls(steer,1,0)
		car.advance(DT)
		ai.progress += 39*DT
		peak = maxf(peak,absf(car.position.x))
		if absf(ai.progress + car.position.z) < Race.GAP:
			nearest = minf(nearest,absf(car.position.x))
	var lead := -car.position.z-ai.progress
	var clear := is_finite(nearest) and nearest > Race.WIDTH and peak < 4.8 and lead > Race.GAP
	print("%s,%d,%s,%.3f,%.3f,%.3f,%s" % ["light" if level==1 else "strong",angle,
			"fixed" if fixed else "live",nearest,peak,lead,clear])
	return clear
