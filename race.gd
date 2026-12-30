extends Node3D

const Goal = preload("res://challenge.gd")
var goal := Goal.new()
const Route = preload("res://monza_route.gd")
const Formula = preload("res://formula.gd")
const RacingLine = preload("res://racing_line.gd")
const RacingGuide = preload("res://racing_guide.gd")
const GRID_SIZE := 6
const START_TIME := 4.2
const LAUNCH_PENALTY := 1.6 # Seconds for full throttle to return after a jump start.
const GAP := 5.65
const WIDTH := 2.35
const LANE_LIMIT := 4.65
const Rules = preload("res://race_control.gd")
const REACTION := [0.245, 0.280, 0.265, 0.305, 0.290] # Seconds after lights out.

class Rival:
	var visual: Formula
	var paint := 0
	var finish_order := 0
	var out := false
	var speed := 0.0
	var pace := 1.0
	var progress := 0.0
	var lane := 0.0
	var target := 0.0
	var reaction := 0.0
	var passing := false
	var cruise_lane := 0.0
	var pass_lane := 0.0
	var pass_car := -1
	var avoiding := false
	var lateral_speed := 0.0
	var wheel_angle := 0.0
	var previous_angle := 0.0
	var steer := 0.0
	var previous_steer := 0.0
	var load_forces := Vector2.ZERO
	var previous_load := Vector2.ZERO
	var previous := Transform3D.IDENTITY
	var current := Transform3D.IDENTITY
	var finished := false
	var braking := false


var control := Rules.new()
var retired := false
var classifying := false
var adjustment_left := 0.0
var _along := 0.0
var _across := 0.0
var route: Route
var player: RaceCar
var rivals: Array[Rival] = []
var laps := 3
var difficulty := 1
var countdown := START_TIME
var jumped := false
var lights := 0
var rank := 3
var finished := false
var seconds := 0.0
var progress := -24.0
var _lane := 0.0
var _last_distance := 0.0
var rival_grip := 1.0
var player_paint := 0
var _finish_count := 0
var rival_tyre := 1
var rival_speed: PackedFloat32Array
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


var gates: Array[MeshInstance3D] = []
var centres: Array[float] = []
var tow_hold := 0.0


func _gate_distance(i: int) -> float:
	return (i+0.5)*route.length/Goal.GATES


func _build_gates() -> void:
	var shape := preload("res://geometry.gd").new()
	var half := goal.width()*0.5
	for side in [-1,1]:
		shape.box(Vector3(side*half,1.25,0),Vector3(0.24,2.5,0.24),Color("#39ffda"))
		shape.box(Vector3(side*half,2.55,0),Vector3(0.58,0.25,0.26),Color.WHITE)
		for stripe in 3:
			shape.box(Vector3(side*half,0.4+stripe*0.72,0),Vector3(0.26,0.18,0.26),Color("#0b2343"))
	shape.box(Vector3(0,2.55,0),Vector3(goal.width(),0.16,0.18),Color("#39ffda"))
	shape.box(Vector3(0,0.06,0),Vector3(goal.width(),0.05,0.28),Color("#39ffda"))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh := shape.mesh(mat)
	for i in Goal.GATES:
		var d := _gate_distance(i)
		var offset := clampf(line.lane_at(d)*0.45 + (3.1 if i%2 else -3.1),-4.25,4.25)
		centres.append(offset)
		var gate := MeshInstance3D.new()
		gate.mesh = mesh
		gate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gate.transform = Transform3D(Basis.looking_at(route.direction(d)),route.point(d,offset))
		add_child(gate)
		gates.append(gate)


func setup(path: Route, car: RaceCar, plan: RacingLine) -> void:
	route = path
	player = car
	line = plan
	# The player's tyre choice must not change the rivals' grip.
	rival_speed = line.speed if is_equal_approx(rival_grip, line.traction) else line._speeds(line.offset, PackedFloat32Array(), rival_grip)
	set_guide(show_line)
	if goal.mode == Goal.APEX:
		_build_gates()
		reset()
		return
	for i in GRID_SIZE - 1:
		var ai := Rival.new()
		ai.visual = Formula.new()
		add_child(ai.visual)
		ai.paint = 0 if i + 1 == player_paint else i + 1
		ai.visual.build(RaceCar.FRONT_ARM, RaceCar.REAR_ARM, RaceCar.WHEEL_RADIUS, ai.paint)
		ai.visual.set_compound(rival_tyre)
		rivals.append(ai)
	reset()


func set_guide(enabled: bool) -> void:
	enabled = enabled and goal.mode != Goal.RUSH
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
	var strength: float = RaceCar.ASSIST_STRENGTH[assist]
	if assist == 1:
		# Help a late turn-in on tight corners. The boost fades as soon
		# as the driver steers and targets their own lane during a pass.
		var road := route.direction(_last_distance)
		var angle := road.angle_to(route.direction(ahead))
		var sideways := player.velocity.dot(Vector2(-road.z, road.x))
		var departure := smoothstep(4.0, 5.6, absf(_lane + 0.42 * sideways))
		var need := maxf(departure, smoothstep(0.025, 0.14, angle))
		need *= 1.0 - smoothstep(0.025, 0.18, absf(input))
		strength = lerpf(strength, RaceCar.CORNER_HELP, need)
	return player.assisted_steering(input, route.point(ahead, lane), strength)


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


func request_launch() -> void:
	if countdown > 0:
		jumped = true


# Return true once per change so the light sounds and HUD share a clock.
func tick_grid(dt: float, throttle: bool) -> bool:
	if throttle:
		request_launch()
	var previous := lights
	countdown = maxf(0, countdown - dt)
	lights = clampi(1 + floori((START_TIME - countdown - 0.4) / 0.68), 0, 5) if countdown > 0 else 0
	return previous != lights


func launch_power() -> float:
	if not jumped:
		return 1.0
	return lerpf(0.20, 1.0, smoothstep(0.65, LAUNCH_PENALTY, seconds))


func reset() -> void:
	goal.reset()
	tow_hold = 0
	for gate in gates:
		gate.show()
	control = Rules.new()
	_finish_count = 0
	retired = false
	classifying = false
	adjustment_left = 0
	_along = 0
	_across = 0
	auto_armed = false
	assisted_brake = 0.0
	_pass_time = 0.0
	_lane_hold = 0.0
	countdown = START_TIME
	jumped = false
	lights = 0
	seconds = 0.0
	finished = false
	progress = -24.0
	_lane = -2.65
	_last_distance = route.length + progress
	rank = 3
	if goal.mode == Goal.COMEBACK:
		progress = -48.0
		_last_distance = route.length + progress
		rank = 6
		_lane = 2.65
	if goal.mode in [Goal.DEFENCE,Goal.APEX]:
		progress = -8.0
		_last_distance = route.length + progress
		rank = 1
	player.reset_to(route.point(progress, _lane))
	for i in rivals.size():
		var ai := rivals[i]
		var slot := i if i < 2 else i + 1
		if goal.mode == Goal.COMEBACK:
			slot = i
		elif goal.mode == Goal.DEFENCE:
			slot = i+1
		ai.progress = -8.0 * (slot + 1)
		ai.lane = -2.65 if slot % 2 == 0 else 2.65
		ai.speed = 0.0
		ai.pace = [0.76, 0.88, 0.99][difficulty] * [0.965, 0.91, 1.02, 0.95, 1.05][i]
		if goal.mode == Goal.COMEBACK:
			ai.pace = [0.94,0.918,0.90,0.88,0.85][i]
		elif goal.mode == Goal.KNOCKOUT:
			ai.pace = [0.96,0.945,0.927,0.90,0.875][i]
		elif goal.mode == Goal.RUSH:
			ai.pace = [0.996,0.951,0.971,0.941,0.962][i]
			ai.cruise_lane = [-3.8,3.8,0.0,-3.8,3.8][i]
		elif goal.mode == Goal.DEFENCE:
			ai.pace = [0.898,0.887,0.871,0.862,0.853][i]
		if goal.mission():
			ai.pace += (goal.level-1)*(0.017 if goal.mode == Goal.DEFENCE else 0.006)
		ai.out = false
		ai.passing = false
		ai.avoiding = false
		ai.reaction = REACTION[i] + [0.07, 0.0, -0.04][difficulty]
		ai.finished = false
		ai.finish_order = 0
		ai.braking = false
		ai.lateral_speed = 0.0
		ai.steer = 0.0
		ai.load_forces = Vector2.ZERO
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
	if absf(lane) > LANE_LIMIT:
		return false
	for i in rivals.size() + 1:
		var human := i == rivals.size()
		var other: Rival = null if human else rivals[i]
		if (human and classifying) or (not human and (other == driver or other.finished)):
			continue
		var ahead := gap(driver.progress, progress if human else other.progress)
		var relative := (_along if human else other.speed) - driver.speed
		var future := ahead + relative * 0.65
		if minf(ahead, future) > 11 or maxf(ahead, future) < -11:
			continue
		var x := _lane if human else other.lane
		var dx := _across if human else other.lateral_speed
		# Reserve the entire path of a merge, including a faster car behind.
		if maxf(x, x + dx * 0.35) >= minf(lane, driver.lane) - WIDTH and minf(x, x + dx * 0.35) <= maxf(lane, driver.lane) + WIDTH:
			return false
	return true


func _decide(ai: Rival, delta: float) -> void:
	var index := roundi(wrapf(ai.progress + 3, 0, route.length) / route.step) % route.count
	var caution := control.caution_at(ai.progress, route.length)
	ai.target = rival_speed[index] * ai.pace
	if goal.mode == Goal.RUSH:
		# Wide banked arcs let the field carry speed, even on the outside.
		ai.target = (93.0 - 6.5*absf(route.bank(ai.progress+35))) * ai.pace
	var nearest := 130.0
	var lead_lane := 0.0
	var leader := -1
	var lead_speed := 0.0
	var draft := 0.0
	var alongside := false
	var low := -LANE_LIMIT
	var high := LANE_LIMIT
	var yield_lap := false
	var launch := seconds < 2.0
	for i in rivals.size() + 1:
		var human := i == rivals.size()
		var other: Rival = null if human else rivals[i]
		if (human and classifying) or (not human and (other == ai or other.finished)):
			continue
		var s := progress if human else other.progress
		var ahead := gap(ai.progress, s)
		if ahead < -70 or ahead > 130:
			continue
		var x := _lane if human else other.lane
		var dx := _across if human else other.lateral_speed
		var speed := _along if human else other.speed
		var separation := x - ai.lane
		var closing := ai.speed - speed
		var predicted := ahead - closing * 0.42
		draft = maxf(draft, _tow(ahead, separation))
		if ahead < 0 and s > ai.progress and ahead > -55 and closing < -0.5:
			yield_lap = true
		# Brake or stay in our corridor before a car reaches our rear axle.
		if minf(ahead, predicted) < GAP + 2 and maxf(ahead, predicted) > -GAP - 2:
			alongside = true
			var margin := WIDTH + 0.20
			if separation > 1.7:
				high = minf(high, x - margin + clampf(dx * 0.24, -0.8, 0.0))
			elif separation < -1.7:
				low = maxf(low, x + margin + clampf(dx * 0.24, 0.0, 0.8))
		var same_path := absf(separation) < WIDTH + 0.25 or absf(separation + (dx - ai.lateral_speed) * 0.28) < WIDTH
		var obstruction := speed < 3.0 and seconds > 5.0
		if ahead > 0 and ahead < nearest and (same_path or (caution and not obstruction)):
			leader = i
			nearest = ahead
			lead_lane = x
			lead_speed = maxf(0, speed)
	if caution:
		ai.target *= 0.70
	elif yield_lap:
		ai.target *= 0.82
	elif not launch:
		ai.target *= 1.0 + draft * 0.045
	# Hang back far enough to steer around a stalled car. Leave the
	# centre of a crowded grid free until there is a clear path through.
	var stalled := seconds > 1.05 and leader != -1 and lead_speed < 1.0
	var wanted := line.lane_at(ai.progress + 0.22 * ai.speed)
	if goal.mode == Goal.RUSH:
		# Use the width of the speedway and leave passing lanes open.
		wanted = ai.cruise_lane + 0.16*wanted
	if nearest < 130:
		var room := maxf(0, nearest - GAP - 1.5)
		if stalled and not ai.passing:
			room = maxf(0, nearest - 19.0)
		# Leave a braking buffer when approaching a much slower car.
		var safe := sqrt(lead_speed * lead_speed + 2.0 * 33.0 * room)
		ai.target = minf(ai.target, minf(safe, lead_speed + room * 1.3))
	var hold_lane := launch or yield_lap or caution
	if hold_lane:
		wanted = ai.lane
		if not ai.avoiding:
			ai.passing = false
	var can_pass := stalled or (not hold_lane and not ai.braking)
	if can_pass and not ai.passing and not alongside and nearest < 42 and lead_speed < ai.speed + 1.0:
		var direction := -1 if lead_lane > 0 else 1
		for sign_side in [direction, -direction]:
			var candidate: float = lead_lane + sign_side * (2.7 if stalled else 3.35)
			if _clear(ai, candidate):
				ai.pass_car = leader
				ai.avoiding = stalled
				ai.pass_lane = candidate
				ai.passing = true
				break
	if ai.passing:
		wanted = ai.pass_lane
		var against_player := ai.pass_car == rivals.size()
		var target_s := progress if against_player else rivals[ai.pass_car].progress
		var separation := gap(ai.progress, target_s)
		if not alongside and (separation < -10 or separation > 50 or (against_player and classifying)):
			ai.passing = false
			ai.avoiding = false
	if alongside and not ai.passing:
		wanted = ai.lane
	if low > high:
		ai.target = minf(ai.target, maxf(0, ai.speed - 4))
		low = ai.lane
		high = ai.lane
	wanted = clampf(wanted, low, high)
	var limit := minf(5.6, ai.speed * (0.54 if ai.avoiding else 0.20))
	var desired := clampf((wanted - ai.lane) * 4.6, -limit, limit)
	var rate := minf(14.0, ai.speed * (1.8 if ai.avoiding else 0.58))
	ai.lateral_speed = clampf(move_toward(ai.lateral_speed, desired, rate * delta), -limit, limit)
	# Cancel inward momentum at the safety margin without snapping sideways.
	var next := ai.lane + ai.lateral_speed * delta
	next = clampf(next, minf(low, ai.lane), maxf(high, ai.lane))
	ai.lateral_speed = (next - ai.lane) / delta
	ai.lane = next


func _drive(ai: Rival, delta: float) -> void:
	if ai.finished:
		return
	if seconds <= ai.reaction:
		_contacts(ai)
		return
	_decide(ai, delta)
	var previous_speed := ai.speed
	var accel := minf(11.8 + ai.speed * 0.12, 800 / maxf(1, ai.speed)) * ai.pace
	# Cold tyres and a clutch take-up ramp constrain the opening run.
	var launch: float = ([9.45, 10.0, 10.45][difficulty] + 0.00145 * ai.speed * ai.speed) * smoothstep(0, 0.16, seconds - ai.reaction)
	accel = lerpf(minf(accel, launch), accel, smoothstep(4, 7, seconds))
	accel = maxf(0, accel * rival_grip + ai.current.basis.z.y * 9.81)
	ai.braking = ai.target < ai.speed - 0.25
	ai.speed = move_toward(ai.speed, ai.target, delta * (accel if ai.target > ai.speed else 45.0 * rival_grip))
	var index := roundi(wrapf(ai.progress, 0, route.length) / route.step) % route.count
	var arc := clampf(1.0 - ai.lane * route.curvature(index), 0.65, 1.35)
	var along := sqrt(maxf(0, ai.speed * ai.speed - ai.lateral_speed * ai.lateral_speed))
	var start := ai.progress
	ai.progress += along * delta / arc
	_contacts(ai)
	ai.progress = clampf(ai.progress, start, start + along * delta / arc)
	if ai.progress >= route.length * laps:
		ai.finished = true
		_finish_count += 1
		ai.finish_order = _finish_count
		ai.visual.hide()
		return
	_pose(ai, delta, previous_speed)


func _contacts(ai: Rival) -> void:
	# Only actual overlap can register a hit. The larger planning margin
	# above must never shove the player sideways.
	var ds := gap(progress, ai.progress)
	var dx := ai.lane - _lane
	var under_yellow := control.caution_at(ai.progress, route.length)
	if under_yellow and not classifying and _along > 3 and ds < 0 and ds > -GAP:
		ai.speed = minf(ai.speed, _along)
		ai.progress -= GAP + ds
		ds = -GAP
	if not classifying and absf(ds) < GAP and absf(dx) < 1.98:
		if ds > 3.5:
			player.impact = maxf(player.impact, _along - ai.speed)
			player.velocity = player.velocity.limit_length(ai.speed)
		elif ds < -3.5:
			ai.speed = minf(ai.speed, maxf(0, _along))
			ai.progress -= GAP + ds
		else:
			var away := 1.0 if dx >= 0 else -1.0
			player.impact = maxf(player.impact, (_across - ai.lateral_speed) * away)
			ai.lane = clampf(_lane + away * 2.02, -LANE_LIMIT, LANE_LIMIT)
			ai.lateral_speed = 0
	for other in rivals:
		if ai == other or other.finished:
			continue
		var ahead := gap(ai.progress, other.progress)
		if ahead > 0 and ahead < GAP and (absf(ai.lane - other.lane) < WIDTH or (under_yellow and other.speed > 3)):
			ai.progress -= GAP - ahead
			ai.speed = minf(ai.speed, other.speed)


func update(distance: float, delta: float, complete: bool) -> void:
	if finished:
		return
	if classifying:
		_classify(delta)
		return
	seconds += delta
	progress += gap(_last_distance, distance)
	_last_distance = distance
	var tangent := route.direction(distance)
	var forward := Vector2(tangent.x, tangent.z).normalized()
	var side := Vector2(-forward.y, forward.x)
	_lane = (player.position - route.point(distance)).dot(Vector3(side.x, 0, side.y))
	_along = player.velocity.dot(forward)
	_across = player.velocity.dot(side)
	player.draft = 0.0
	control.incident = maxf(0, control.incident - delta)
	if seconds > 5:
		if _along < 3.0 and absf(_lane) < Route.HALF_WIDTH:
			control.hazard(progress)
		for ai in rivals:
			if not ai.finished and ai.speed < 3.0:
				control.hazard(ai.progress)
	var ahead_mask := 0
	var behind_mask := 0
	control.blue = false
	control.white = false
	rank = 1
	for i in rivals.size():
		var ai := rivals[i]
		_drive(ai, delta)
		if not ai.out and (ai.finished or ai.progress > progress):
			rank += 1
		if ai.finished:
			continue
		var ahead := gap(progress, ai.progress)
		if _along > 22:
			player.draft = maxf(player.draft, _tow(ahead, _lane - ai.lane))
		if ai.progress > progress and ahead < 0 and ahead > -55 and ai.speed > _along:
			control.blue = true
		if seconds > 5 and ahead > 0 and ahead < 100 and ai.speed < 12 and _along > ai.speed + 10:
			control.white = true
		if ai.progress > progress and ai.speed > 3:
			ahead_mask |= 1 << i
		elif ai.progress < progress:
			behind_mask |= 1 << i
	if player.impact >= Rules.MAJOR_IMPACT:
		retired = true
		if goal.mode == Goal.KNOCKOUT:
			goal.award(rank,false,seconds)
		finished = true
		player.velocity = Vector2.ZERO
		player.set_controls(0, 0, 0)
		auto_armed = false
		return
	if goal.mode == Goal.RUSH:
		# Carry a short burst of momentum out of the tow when pulling alongside.
		tow_hold = maxf(player.draft,tow_hold-delta*0.65)
		player.draft = tow_hold*1.65
		if complete:
			finish()
		return
	if player.impact > 4:
		control.hazard(progress)
	control.observe(delta, control.beyond_line(_lane, player.heading, tangent),
			control.caution_at(progress, route.length), ahead_mask, behind_mask)
	if goal.mode == Goal.DEFENCE and progress > goal.furthest:
		var reached := minf(progress,route.length)
		if rank == 1 and not control.beyond_line(_lane, player.heading, tangent) and not control.give_back:
			goal.led += (reached-goal.furthest)*100.0/route.length
		goal.furthest = reached
	if goal.mode == Goal.APEX:
		var i := goal.passed
		if i < Goal.GATES and progress >= _gate_distance(i):
			if absf(_lane-centres[i]) <= goal.width()*0.5:
				goal.hits += 1
			gates[i].hide()
			goal.passed += 1
		if seconds > goal.deadline():
			finished = true
			return
	if goal.mode == Goal.KNOCKOUT:
		_knockout()
	elif complete:
		finish()


func _knockout() -> void:
	if seconds + 0.00001 < (goal.survived + 1) * goal.cut():
		return
	var last: Rival
	for ai in rivals:
		if not ai.out and (not last or ai.progress < last.progress):
			last = ai
	if not last or progress <= last.progress or control.give_back != 0:
		finished = true
	else:
		last.out = true
		last.finished = true
		last.visual.hide()
		goal.survived += 1
		finished = goal.survived == GRID_SIZE-1
	if finished:
		goal.award(rank,control.strikes == 0 and not jumped and control.penalty == 0,seconds)


func finish() -> void:
	control.apply_pending()
	adjustment_left = control.penalty
	classifying = adjustment_left > 0 and rank <= rivals.size()
	finished = not classifying
	_award_finish()


# Rivals have the actual penalty interval to finish ahead of the player.
# Keep the clock frozen at the line and remove the player from traffic.
func _classify(delta: float) -> void:
	var dt := minf(delta, adjustment_left)
	adjustment_left -= dt
	control.incident = maxf(0, control.incident - dt)
	rank = 1
	for ai in rivals:
		_drive(ai, dt)
		if ai.finished:
			rank += 1
	if adjustment_left <= 0 or rank == GRID_SIZE:
		classifying = false
		finished = true
		_award_finish()


func _award_finish() -> void:
	if finished and goal.mission():
		goal.award(rank,control.strikes == 0 and not jumped and control.penalty == 0,seconds+control.penalty)


func _pose(ai: Rival, dt: float, previous_speed := 0.0) -> void:
	ai.previous = ai.current
	ai.previous_angle = ai.wheel_angle
	ai.previous_load = ai.load_forces
	ai.previous_steer = ai.steer
	var tangent := (route.point(ai.progress + 2.5) - route.point(ai.progress - 2.5)).normalized()
	var side := tangent.cross(Vector3.UP).normalized()
	var slip := clampf(ai.lateral_speed / maxf(ai.speed, 0.5), -0.20, 0.20)
	var forward := tangent * sqrt(1.0 - slip * slip) + side * slip
	ai.current = Transform3D(Basis.looking_at(forward), route.point(ai.progress, ai.lane))
	if goal.mode == Goal.RUSH:
		ai.current.basis = ai.current.basis.rotated(tangent,route.bank(ai.progress))
	if dt <= 0:
		return
	var distance := ai.current.origin.distance_to(ai.previous.origin)
	ai.wheel_angle -= minf(distance, ai.speed * dt + 0.02) / RaceCar.WHEEL_RADIUS
	var turn := -(-ai.previous.basis.z).signed_angle_to(forward, Vector3.UP)
	var steer := atan((RaceCar.FRONT_ARM + RaceCar.REAR_ARM) * turn / maxf(distance, 0.02))
	var blend := 1.0 - exp(-RaceCar.LOAD_RESPONSE * dt)
	ai.steer = lerpf(ai.steer, clampf(steer, -0.35, 0.35), blend)
	var forces := Vector2(ai.speed - previous_speed, turn * ai.speed) / dt
	ai.load_forces = ai.load_forces.lerp(forces.limit_length(60.0), blend)


func present(alpha: float) -> void:
	if guide:
		guide.refresh(_last_distance, player.velocity.length())
	for ai in rivals:
		var visible_now := not ai.finished and absf(gap(progress, ai.progress)) < 185
		ai.visual.visible = visible_now
		if visible_now:
			ai.visual.transform = ai.previous.interpolate_with(ai.current, alpha)
			if absf(gap(progress, ai.progress)) < 85:
				ai.visual.animate(lerpf(ai.previous_steer, ai.steer, alpha),
					lerpf(ai.previous_angle, ai.wheel_angle, alpha), ai.braking,
					ai.previous_load.lerp(ai.load_forces, alpha), ai.speed)
