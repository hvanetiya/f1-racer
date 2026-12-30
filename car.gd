extends Node3D
class_name RaceCar

# Track units are metres and seconds. Forces are per unit of car mass.
const GEARS := [31.0, 41.0, 51.0, 61.0, 70.0, 79.0, 88.0, 99.0] # m/s at redline.
const REDLINE := 12000.0
const IDLE := 3400.0
const SHIFT_TIME := 0.055         # Brief torque cut on each shift.
const POWER := 845.0              # Peak power per kg at the wheels.
const DRIVE := 22.0               # Low-speed torque limit per kg.
const BRAKING := 58.0             # Peak brake pressure as deceleration.
const BRAKE_BIAS := 0.595         # Front fraction.
const ROLLING_DRAG := 0.46
const AIR_DRAG := 0.00103         # Quadratic drag against wheel power.
const GRIP := 18.5                # Mechanical grip in m/s2.
const DOWNFORCE := 0.0052         # Aerodynamic tyre load per squared speed.
const LOAD_SHIFT := 0.15          # Maximum longitudinal load transfer.
const LOAD_RESPONSE := 14.0       # Suspension settling rate.
const FRONT_ARM := 1.9
const REAR_ARM := 1.7
const YAW_INERTIA := 4.4
const CORNER_STIFFNESS := 130.0   # Per axle, at zero aero load.
const SLIP_SPEED_FLOOR := 7.5     # Stabilise tyres at walking speed.
const SUBSTEPS := 3
const PEDAL_RESPONSE := 16.0      # Smooth pedal edges for touch input.

const MAX_STEER := 0.56           # Wheel angle in radians at low speed.
const HALF_STEER_SPEED := 22.0   # Halve steering lock at this speed.
const STEER_RESPONSE := 12.0      # Steering response per second.
const CENTER_RESPONSE := 17.0     # Faster release and direction changes.
const TOUCH_MARGIN := 8.0         # Pedal centre-line tolerance in pixels.
const TILT_DEAD_ZONE := 1.5      # Degrees either side of level to ignore.
const TILT_FULL_LOCK := 35.0     # Degrees of phone rotation for full steering.
const TILT_MIN_LOCK := 15.0      # Highest sensitivity, in degrees.
const TILT_MAX_LOCK := 60.0      # Lowest sensitivity, in degrees.
const TILT_CURVE := 0.34         # Blend linear travel with a finer centre.
const TILT_CORRECTION := 4.0     # Gravity correction per second to prevent gyro drift.
const TILT_FALLBACK := 10.0      # Response per second without gyro movement.
const TILT_MIN_GRAVITY := 2.0    # Ignore unreliable tilt near flat, in m/s2.
const ASSIST_LOOKAHEAD := 5.0    # Minimum metres to preview along the line.
const ASSIST_TIME := 0.43        # Add this many seconds of travel at speed.
const ASSIST_STRENGTH := [0.0, 0.32, 0.78] # Off, light, strong.
const CORNER_HELP := 0.74        # Maximum Light help with low input on sharp bends.
const ASSIST_OVERRIDE := 0.15    # Release help quickly on opposite steering.
const PASS_HOLD := 1.35          # Seconds to hold the chosen lane after a pass.
const BRAKE_MARGIN := [1.0, 0.99, 0.90] # Corner speed factors, off/light/strong.
const BRAKE_AUTHORITY := [0.0, 0.60, 1.0] # Maximum automatic brake pressure.
const PEDAL_LOOKAHEAD := 0.13    # Seconds ahead to allow for pedal response.
const PEDAL_BAND := 3.0          # m/s over which to ease out of the throttle.
const WHEEL_RADIUS := 0.36        # Rolling radius in metres.
const RAIL_CLEARANCE := 3.0      # Leave space for both wings at the barrier.
const RAIL_RESPONSE := 6.0       # Align with the rail after an impact.
const CAMERA_DISTANCE := 6.18      # Distance behind the chassis.
const CAMERA_HEIGHT := 2.66       # Camera height above the road.
const CAMERA_FRAMING := 0.88   # Lowest part of car as a fraction of screen height.
const CAMERA_RESPONSE := 10.0     # Heading follow rate per second.
const CAMERA_FOV := 51.0          # Vertical field of view in degrees.

const FAST_HEIGHT := 1.56         # Lower the view towards the rear wing at speed.
const FAST_FOV := 63.0            # Wider view down the straights, in degrees.

const Formula = preload("res://formula.gd")
var model := Formula.new()
var heading := 0.0
var _angle := 0.0
var _spin := 0.0

var acceleration := Vector2.ZERO # Filtered forward and lateral load, m/s².
var road_angle := 0.0
var _previous_road_angle := 0.0
var _previous_load := Vector2.ZERO
var velocity := Vector2.ZERO
var draft := 0.0
var impact := 0.0
var road_bank := 0.0
var _previous_bank := 0.0
var surface_grip := 1.0
var tyre_grip := 1.0 # Compound and weather, independent of off-track detection.
var gear := 1
var rpm := IDLE
var tyre_slip := 0.0
var _shift_left := 0.0
var _power_pedal := 0.0
var _brake_pedal := 0.0
var steering_input := 0.0
var throttle_input := 0.0
var brake_input := 0.0

var _previous_position: Vector3
var _previous_heading := 0.0
var _previous_angle := 0.0
var _previous_spin := 0.0

var _steer := 0.0
var _yaw_rate := 0.0
var _load_shift := 0.0


func _ready() -> void:
	_previous_position = position
	add_child(model)
	model.build(FRONT_ARM, REAR_ARM, WHEEL_RADIUS)


func reset_to(start: Vector3) -> void:
	position = start
	_previous_position = start
	acceleration = Vector2.ZERO
	_previous_load = Vector2.ZERO
	road_angle = 0
	road_bank = 0
	_previous_bank = 0
	_previous_road_angle = 0
	velocity = Vector2.ZERO
	heading = 0.0
	_previous_heading = 0.0
	_yaw_rate = 0.0
	_load_shift = 0.0
	_steer = 0.0
	_angle = 0.0
	_previous_angle = 0.0
	_spin = 0.0
	_previous_spin = 0.0
	draft = 0.0
	impact = 0.0
	surface_grip = 1.0
	gear = 1
	rpm = IDLE
	tyre_slip = 0.0
	_shift_left = 0.0
	_power_pedal = 0.0
	_brake_pedal = 0.0
	set_controls(0, 0, 0)
	present(1.0)


func set_controls(steering: float, throttle: float, brake: float) -> void:
	steering_input = clampf(steering, -1.0, 1.0)
	throttle_input = clampf(throttle, 0.0, 1.0)
	brake_input = clampf(brake, 0.0, 1.0)


static func steering_lock(speed_sq: float) -> float:
	return MAX_STEER / (1.0 + speed_sq / (HALF_STEER_SPEED * HALF_STEER_SPEED))


# Pure pursuit. Aim along the car's travel as well as its nose during a slide.
# Blend the requested wheel angle before the usual steering filter and tyres.
func assisted_steering(input: float, target: Vector3, strength: float) -> float:
	var speed := velocity.length()
	var forward := Vector2(sin(heading), -cos(heading))
	var aim := Vector2(target.x - position.x, target.z - position.z)
	if speed < 1.0 or forward.dot(aim) <= 0.0 or velocity.dot(forward) <= 0.0:
		return input
	var travel := forward.lerp(velocity / speed, 0.35).normalized()
	var curvature := 2.0 * travel.cross(aim) / maxf(aim.length_squared(), 1.0)
	var wheel := atan((FRONT_ARM + REAR_ARM) * curvature)
	var request := clampf(wheel / steering_lock(speed * speed), -1.0, 1.0)
	var weight := strength * smoothstep(1.0, 9.0, speed)
	# Fill in only the missing angle. More tilt in the same direction
	# must never reduce the turn, even while the assist is working.
	if request * input >= 0.0:
		var missing := maxf(absf(request) - absf(input), 0.0)
		return input + signf(request) * weight * missing
	return input + request * weight * (1.0 - smoothstep(0.0, ASSIST_OVERRIDE, absf(input)))


func advance(delta: float) -> void:
	_previous_position = position
	_previous_heading = heading
	_previous_angle = _angle
	_previous_spin = _spin
	impact = 0.0
	_previous_load = acceleration
	_previous_bank = road_bank
	_previous_road_angle = road_angle
	var before := velocity
	for step in SUBSTEPS:
		_integrate(delta / SUBSTEPS)
	var force := (velocity - before) / maxf(delta, 0.0001)
	var nose := Vector2(sin(heading), -cos(heading))
	acceleration = acceleration.lerp(Vector2(force.dot(nose), nose.cross(force)), 1.0 - exp(-LOAD_RESPONSE * delta))


# Interpolate the visual pose and wheel travel together, including fast spins.
func present(alpha: float) -> void:
	model.position = _previous_position.lerp(position, alpha) - position
	model.rotation.y = -lerpf(_previous_heading, heading, alpha)
	model.rotation.z = -lerpf(_previous_bank,road_bank,alpha)
	model.rotation.x = lerpf(_previous_road_angle, road_angle, alpha)
	model.animate(lerpf(_previous_angle, _angle, alpha), lerpf(_previous_spin, _spin, alpha),
		_brake_pedal > 0.08, _previous_load.lerp(acceleration, alpha), velocity.length())


func slide_along_rail(center: Vector2, normal: Vector2, offset: float, delta: float) -> void:
	var limit := center + normal * (offset - RAIL_CLEARANCE)
	position = Vector3(limit.x, 0, limit.y)
	impact = maxf(impact, velocity.dot(normal))
	velocity -= normal * maxf(0.0, velocity.dot(normal))
	var forward := Vector2(sin(heading), -cos(heading))
	if forward.dot(normal) > 0.0:
		var tangent := Vector2(normal.y, -normal.x)
		if tangent.dot(forward) < 0.0:
			tangent = -tangent
		heading = lerp_angle(heading, atan2(tangent.x, -tangent.y), 1.0 - exp(-RAIL_RESPONSE * delta))


# Shift thresholds overlap so a change in ratio cannot immediately undo a shift.
func _engine(speed: float, dt: float) -> float:
	_shift_left = maxf(0.0, _shift_left - dt)
	if _shift_left == 0.0:
		if gear < GEARS.size() and speed > GEARS[gear - 1] * 0.975:
			gear += 1
			_shift_left = SHIFT_TIME
		elif gear > 1 and speed < GEARS[gear - 2] * 0.88:
			gear -= 1
			_shift_left = SHIFT_TIME
	var shaft_rpm: float = REDLINE * speed / GEARS[gear - 1]
	var clutch := IDLE + 3400.0 * _power_pedal if gear == 1 else IDLE
	rpm = lerpf(rpm, clampf(shaft_rpm, clutch, REDLINE), 1.0 - exp(-32.0 * dt))
	if shaft_rpm >= REDLINE or _shift_left > 0.0:
		return 0.0
	var torque := 1.0 - 0.95 * pow(rpm / REDLINE - 0.88, 2)
	return minf(DRIVE, POWER / maxf(speed, 1.0)) * torque * _power_pedal


func _integrate(dt: float) -> void:
	var forward := Vector2(sin(heading), -cos(heading))
	var side := Vector2(-forward.y, forward.x)
	var speed := velocity.dot(forward)
	var drift := velocity.dot(side)
	var speed_sq := velocity.length_squared()

	var response := CENTER_RESPONSE if _steer * steering_input <= 0.0 else STEER_RESPONSE
	_steer = lerpf(_steer, steering_input, 1.0 - exp(-response * dt))
	_angle = _steer * steering_lock(speed_sq)
	var wheel := Vector2.from_angle(_angle)
	var wheel_side := Vector2(-wheel.y, wheel.x)

	# Each axle sees a different sideways speed as the body rotates.
	var front_velocity := Vector2(speed, drift + FRONT_ARM * _yaw_rate)
	var rear_slip := drift - REAR_ARM * _yaw_rate
	var grip := (GRIP + DOWNFORCE * speed_sq) * surface_grip * tyre_grip
	# A banked turn loads the tyres and tilts the road force inward.
	if road_bank != 0:
		grip *= 1.0 + 0.8*absf(sin(road_bank))
	var front_limit := grip * (REAR_ARM / (FRONT_ARM + REAR_ARM) + _load_shift)
	var rear_limit := grip - front_limit
	var pedal := 1.0 - exp(-PEDAL_RESPONSE * dt)
	_power_pedal = lerpf(_power_pedal, throttle_input if brake_input == 0.0 else 0.0, pedal)
	_brake_pedal = lerpf(_brake_pedal, brake_input, pedal)
	# Pressure modulation prevents a locked axle from taking away all steering.
	var pressure := minf(BRAKING, grip * (0.96 - 0.18 * absf(_steer)))
	var braking := minf(pressure * _brake_pedal, absf(speed) / dt) * signf(speed)
	var drive := _engine(maxf(speed, 0), dt)
	# Limit wheelspin on launch while retaining power oversteer near the limit.
	drive = minf(drive, rear_limit * 0.98) if brake_input == 0.0 else 0.0

	# Limit the combined demand so heavy braking still leaves steering authority.
	var stiffness := CORNER_STIFFNESS * grip / GRIP / maxf(absf(speed), SLIP_SPEED_FLOOR)
	var front_x := -braking * BRAKE_BIAS
	var front_y := -front_velocity.dot(wheel_side) * stiffness
	var front := (wheel * front_x + wheel_side * front_y).limit_length(front_limit)
	var rear_x := drive - braking * (1.0 - BRAKE_BIAS)
	# Ease off rear torque as rear slip builds, retaining lateral authority.
	rear_x *= 1.0 / (1.0 + absf(rear_slip) * 2.0 / maxf(absf(speed), SLIP_SPEED_FLOOR))
	var rear_y := -rear_slip * stiffness * 1.09
	tyre_slip = maxf(absf(front_y) / front_limit, absf(rear_y) / rear_limit)
	var rear := Vector2(rear_x, rear_y).limit_length(rear_limit)
	var drive_accel := front.x + rear.x

	var shift := clampf(-drive_accel / grip, -1.0, 1.0) * LOAD_SHIFT
	_load_shift = lerpf(_load_shift, shift, 1.0 - exp(-LOAD_RESPONSE * dt))
	_yaw_rate += (FRONT_ARM * front.y - REAR_ARM * rear.y) / YAW_INERTIA * dt
	# A small stabilising yaw moment grows when the unloaded rear slides.
	var rear_ratio := absf(rear_slip) / maxf(absf(speed), SLIP_SPEED_FLOOR)
	_yaw_rate *= exp(-dt * smoothstep(0.055, 0.21, rear_ratio) * (2.0 + 5.0 * _brake_pedal))
	heading += _yaw_rate * dt
	# Keep momentum in world space, even when the nose changes direction.
	# Resolve gravity along the incline, with a brake hold at walking speed.
	var hill := 9.81 * sin(road_angle) * smoothstep(0.0, 3.0, absf(speed))
	velocity += (forward * (drive_accel - hill) + side * (front.y + rear.y + 9.81*sin(road_bank)*smoothstep(2,12,absf(speed)))) * dt
	var rolling := ROLLING_DRAG + 7.0 * (1.0 - surface_grip)
	velocity = velocity.move_toward(Vector2.ZERO, (rolling + AIR_DRAG * speed_sq * (1.0 - 0.24 * draft)) * dt)
	position += Vector3(velocity.x, 0, velocity.y) * dt
	_spin -= speed * dt / WHEEL_RADIUS
