extends Node3D

const Route = preload("res://monza_route.gd")
const Formula = preload("res://formula.gd")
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
var _target_speed := PackedFloat32Array()
var _line := PackedFloat32Array()


func setup(path: Route, car: RaceCar) -> void:
	route = path
	player = car
	_plan()
	for i in GRID_SIZE - 1:
		var ai := Rival.new()
		ai.visual = Formula.new()
		add_child(ai.visual)
		ai.visual.build(RaceCar.FRONT_ARM, RaceCar.REAR_ARM, RaceCar.WHEEL_RADIUS)
		rivals.append(ai)
	reset()


# Compute a line through each apex and an entry speed constrained by the
# braking distance to every subsequent corner, including across the seam.
func _plan() -> void:
	for i in route.count:
		var incoming := route.center[i] - route.center[(i - 4) % route.count]
		var outgoing := route.center[(i + 4) % route.count] - route.center[i]
		var curvature := incoming.angle_to(outgoing) / (4.0 * route.step)
		var speed := sqrt(15.0 / maxf(0.0019, absf(curvature) - 0.0036))
		_target_speed.append(clampf(speed, 14.0, 91.0))
		_line.append(clampf(curvature * 155, -2.7, 2.7))
	for i in range(route.count * 2 - 1, -1, -1):
		var j := i % route.count
		var next := _target_speed[(j + 1) % route.count]
		var braking := 14.5 + next * next * 0.004
		_target_speed[j] = minf(_target_speed[j], sqrt(next * next + 2 * braking * route.step))
	# Move outside on entry and exit, smoothing successive changes of direction.
	var apex := _line.duplicate()
	for i in route.count:
		var spread := roundi(36.0 / route.step)
		_line[i] = clampf(apex[i] - 0.55 * (apex[i - spread] + apex[(i + spread) % route.count]), -3.1, 3.1)


func reset() -> void:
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
	ai.target = _target_speed[index] * ai.pace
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
	var wanted := ai.passing if ai.passing != 0.0 else _line[index]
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
		ai.visual.animate(-back.signed_angle_to(front, Vector3.UP) * 0.6, ai.wheel_angle)


func present(alpha: float) -> void:
	for ai in rivals:
		var visible_now := not ai.finished and absf(gap(progress, ai.progress)) < 185
		ai.visual.visible = visible_now
		if visible_now:
			ai.visual.transform = ai.previous.interpolate_with(ai.current, alpha)
