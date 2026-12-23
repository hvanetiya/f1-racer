extends Node3D

const Route = preload("res://monza_route.gd")
const Formula = preload("res://formula.gd")
const RacingLine = preload("res://racing_line.gd")
const RacingGuide = preload("res://racing_guide.gd")
const GRID_SIZE := 6
const START_TIME := 4.2
const GAP := 5.65
const WIDTH := 2.58

class Rival:
	var visual: Node3D
	var speed := 0.0
	var pace := 1.0
	var progress := 0.0
	var lane := 0.0
	var target := 0.0
	var passing := 0.0
	var wheel_angle := 0.0
	var previous := Transform3D.IDENTITY
	var current := Transform3D.IDENTITY
	var finished := false
	var braking := false


var route: Route
var player: RaceCar
var rivals: Array[Rival] = []
var laps := 3
var difficulty := 1
var countdown := START_TIME
var rank := 3
var finished := false
var seconds := 0.0
var progress := -24.0
var _lane := 0.0
var _last_distance := 0.0
var line: RacingLine
var assist := 1
var brake_assist := 2
var speed_assist := 1 # Off, limit held throttle, or automatic throttle.
var auto_armed := false
var assisted_brake := 0.0
var _pass_time := 0.0
var _lane_hold := 0.0
var show_line := true
var guide: RacingGuide


func setup(path: Route, car: RaceCar, plan: RacingLine) -> void:
	route = path
	player = car
	line = plan
	set_guide(show_line)
	for i in GRID_SIZE - 1:
		var ai := Rival.new()
		ai.visual = Formula.new()
		add_child(ai.visual)
		ai.visual.build(RaceCar.FRONT_ARM, RaceCar.REAR_ARM, RaceCar.WHEEL_RADIUS, i + 1)
		rivals.append(ai)
	reset()


func set_guide(enabled: bool) -> void:
	show_line = enabled
	if enabled and line and not guide:
		guide = RacingGuide.new(line)
		add_child(guide)
	elif not enabled and guide:
		guide.queue_free()
		guide = null


func steering(input: float, delta: float) -> float:
	if assist == 0:
		return input
	_pass_time = maxf(0.0, _pass_time - delta)
	if absf(input) > 0.06:
		_pass_time = RaceCar.PASS_HOLD
	var preview := RaceCar.ASSIST_LOOKAHEAD + player.velocity.length() * RaceCar.ASSIST_TIME
	var ahead := _last_distance + preview
	# Follow the bend but allow parallel lines. Preserve the chosen lane after
	# a steering input, and while overtaking, even after the phone is level.
	var freedom := smoothstep(0.0, RaceCar.PASS_HOLD * 0.55, _pass_time)
	for ai in rivals:
		if not ai.finished:
			var separation := absf(gap(progress, ai.progress))
			freedom = maxf(freedom, 1.0 - smoothstep(GAP * 1.6, 23.0, separation))
	_lane_hold = move_toward(_lane_hold, freedom, 6.0 * delta)
	var lane := lerpf(line.lane_at(ahead), clampf(_lane, -line.LIMIT, line.LIMIT), _lane_hold)
	return player.assisted_steering(input, route.point(ahead, lane), RaceCar.ASSIST_STRENGTH[assist])


# Both aids act through the existing pedals. The braking envelope is independent
# of the AI's acceleration profile, so a faster car can still pass on a straight.
func pedals(gas: float, brake: float) -> Vector2:
	assisted_brake = 0.0
	if brake > 0.0:
		return Vector2(0, brake)
	if speed_assist == 0 and brake_assist == 0:
		return Vector2(gas, 0)
	var speed := player.velocity.length()
	var preview := speed * RaceCar.PEDAL_LOOKAHEAD
	var limit := line.brake_speed_at(_last_distance + preview)
	var target: float = limit * lerpf(RaceCar.BRAKE_MARGIN[brake_assist], 1.0, smoothstep(75, 98, limit))
	if speed_assist == 2:
		if gas > 0.0:
			auto_armed = true
		var facing := Vector3(sin(player.heading), 0, -cos(player.heading))
		if player.surface_grip < 0.8 or facing.dot(route.direction(_last_distance)) < 0.5:
			auto_armed = false
		if auto_armed:
			gas = 1.0
	if speed_assist != 0:
		gas *= smoothstep(0, RaceCar.PEDAL_BAND, target - speed)
	if brake_assist != 0:
		assisted_brake = clampf((speed - target) * 0.85, 0.0, RaceCar.BRAKE_AUTHORITY[brake_assist])
	return Vector2(gas if assisted_brake == 0.0 else 0.0, assisted_brake)


func reset() -> void:
	auto_armed = false
	assisted_brake = 0.0
	_pass_time = 0.0
	_lane_hold = 0.0
	countdown = START_TIME
	seconds = 0.0
	finished = false
	progress = -24.0
	_lane = -2.65
	_last_distance = route.length + progress
	rank = 3
	player.reset_to(route.point(progress, _lane))
	for i in rivals.size():
		var ai := rivals[i]
		var slot := i if i < 2 else i + 1
		ai.progress = -8.0 * (slot + 1)
		ai.lane = -2.65 if slot % 2 == 0 else 2.65
		ai.speed = 0.0
		ai.pace = [0.76, 0.88, 0.99][difficulty] * [0.965, 0.91, 1.02, 0.95, 1.05][i]
		ai.passing = 0.0
		ai.finished = false
		ai.braking = false
		ai.wheel_angle = 0.0
		_pose(ai, 0.0)
		ai.previous = ai.current
	present(1.0)


func gap(a: float, b: float) -> float:
	return wrapf(b - a, -route.length * 0.5, route.length * 0.5)


func _tow(ahead: float, lateral: float) -> float:
	if ahead <= 0 or ahead > 48:
		return 0
	return (1.0 - smoothstep(6.0, 48.0, ahead)) * (1.0 - smoothstep(0.7, 3.2, absf(lateral)))


func _clear(driver: Rival, lane: float) -> bool:
	if absf(lane) > 4.45:
		return false
	if absf(gap(driver.progress, progress)) < 12 and absf(_lane - lane) < WIDTH:
		return false
	for other in rivals:
		if other != driver and not other.finished and absf(gap(driver.progress, other.progress)) < 12 and absf(other.lane - lane) < WIDTH:
			return false
	return true


func _decide(ai: Rival, delta: float) -> void:
	var index := roundi(wrapf(ai.progress + 3, 0, route.length) / route.step) % route.count
	ai.target = line.speed[index] * ai.pace
	var nearest := 46.0
	var lead_lane := 0.0
	var lead_speed := 0.0
	var draft := 0.0
	var alongside := false
	for other in rivals.size() + 1:
		var is_player := other == rivals.size()
		if not is_player and rivals[other] == ai:
			continue
		if not is_player and rivals[other].finished:
			continue
		var delta_s := gap(ai.progress, progress if is_player else rivals[other].progress)
		var lane := _lane if is_player else rivals[other].lane
		draft = maxf(draft, _tow(delta_s, ai.lane - lane))
		if absf(delta_s) < GAP + 2.0:
			alongside = true
		if delta_s > 0 and delta_s < nearest and absf(lane - ai.lane) < WIDTH + 0.35:
			nearest = delta_s
			lead_lane = lane
			lead_speed = player.velocity.length() if is_player else rivals[other].speed
	ai.target *= 1.0 + draft * 0.055
	if nearest < 40 and lead_speed < ai.target + 1.0:
		var direction := -1 if lead_lane > 0 else 1
		for side in [direction, -direction]:
			var candidate: float = lead_lane + side * 3.4
			if _clear(ai, candidate):
				ai.passing = candidate
				break
		var closing := maxf(0, nearest - GAP - 1)
		ai.target = minf(ai.target, lead_speed + closing * 1.55)
	elif not alongside and absf(ai.lane - ai.passing) < 0.3:
		ai.passing = 0.0
	var wanted := ai.passing if ai.passing != 0.0 else line.offset[index]
	if alongside and ai.passing == 0.0:
		wanted = ai.lane
	# Keep moving sideways at walking pace when boxed in behind a stopped car.
	var rate := clampf(ai.speed * 0.24, 1.35, 4.8) if ai.passing != 0 else minf(4.8, ai.speed * 0.18)
	ai.lane = move_toward(ai.lane, wanted, rate * delta)


func update(distance: float, delta: float, complete: bool) -> void:
	seconds += delta
	progress += gap(_last_distance, distance)
	_last_distance = distance
	var tangent := route.direction(distance)
	var side := Vector3(-tangent.z, 0, tangent.x)
	_lane = (player.position - route.point(distance)).dot(side)
	player.draft = 0.0
	for ai in rivals:
		if ai.finished:
			continue
		_decide(ai, delta)
		var accel := minf(11.8 + ai.speed * 0.12, 800 / maxf(1, ai.speed)) * ai.pace
		ai.braking = ai.target < ai.speed - 0.25
		ai.speed = move_toward(ai.speed, ai.target, delta * (accel if ai.target > ai.speed else 45.0))
		ai.progress += ai.speed * delta
		if ai.progress >= route.length * laps:
			ai.finished = true
			ai.visual.hide()
			continue
		_contacts(ai, side)
		var ahead := gap(progress, ai.progress)
		if player.velocity.dot(Vector2(tangent.x, tangent.z)) > 22:
			player.draft = maxf(player.draft, _tow(ahead, _lane - ai.lane))
		_pose(ai, delta)
	rank = 1
	for ai in rivals:
		if ai.finished or ai.progress > progress:
			rank += 1
	finished = complete


func _contacts(ai: Rival, side: Vector3) -> void:
	var ds := gap(progress, ai.progress)
	var dx := ai.lane - _lane
	if absf(ds) < GAP and absf(dx) < WIDTH:
		if absf(ds) > 3.5:
			if ds > 0:
				player.impact = maxf(player.impact, player.velocity.length() - ai.speed)
				player.velocity = player.velocity.limit_length(ai.speed * 0.95)
				ai.progress += GAP - ds
			else:
				ai.speed = minf(ai.speed, player.velocity.length())
				ai.progress -= GAP + ds
		else:
			var push := (WIDTH - absf(dx)) * (1 if dx >= 0 else -1)
			ai.lane = clampf(ai.lane + push * 0.7, -5.0, 5.0)
			player.position -= side * push * 0.3
			player.impact = maxf(player.impact, absf(push) * 7.0)
	for other in rivals:
		if ai == other or other.finished:
			continue
		var ahead := gap(ai.progress, other.progress)
		if ahead > 0 and ahead < GAP and absf(ai.lane - other.lane) < WIDTH:
			ai.progress -= GAP - ahead
			ai.speed = minf(ai.speed, other.speed)


func _pose(ai: Rival, dt: float) -> void:
	ai.previous = ai.current
	var front := route.direction(ai.progress + 3)
	var back := route.direction(ai.progress - 3)
	var forward := (front + back).normalized()
	ai.current = Transform3D(Basis.looking_at(forward), route.point(ai.progress, ai.lane))
	ai.wheel_angle = fmod(ai.wheel_angle - ai.speed * dt / RaceCar.WHEEL_RADIUS, TAU)
	if absf(gap(progress, ai.progress)) < 65:
		ai.visual.animate(-back.signed_angle_to(front, Vector3.UP) * 0.6, ai.wheel_angle, ai.braking)


func present(alpha: float) -> void:
	if guide:
		guide.refresh(_last_distance, player.velocity.length())
	for ai in rivals:
		var visible_now := not ai.finished and absf(gap(progress, ai.progress)) < 185
		ai.visual.visible = visible_now
		if visible_now:
			ai.visual.transform = ai.previous.interpolate_with(ai.current, alpha)
