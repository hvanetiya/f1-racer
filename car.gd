extends Node3D
class_name RaceCar

# Track units are metres and seconds. Forces are per unit of car mass.
const DRIVE := 32.0              # Rear-wheel acceleration.
const BRAKING := 68.0            # Total requested deceleration.
const BRAKE_BIAS := 0.62          # Fraction sent to the front.
const ROLLING_DRAG := 1.8        # Coasting resistance.
const AIR_DRAG := 0.01            # Quadratic drag sets top speed near 55 m/s.
const GRIP := 72.0               # Combined tyre acceleration at low speed.
const DOWNFORCE := 0.012         # Extra grip per squared speed.
const LOAD_SHIFT := 0.14          # Front load change at one grip limit.
const LOAD_RESPONSE := 12.0       # How quickly weight shifts, per second.
const FRONT_ARM := 1.9           # Centre of mass to front axle.
const REAR_ARM := 1.7             # Centre of mass to rear axle.
const YAW_INERTIA := 5.1        # Squared radius of gyration.
const CORNER_STIFFNESS := 195.0  # Side force per unit of slip.
const SLIP_SPEED_FLOOR := 9.0    # Softens tyre response near standstill.
const SUBSTEPS := 2               # Resolve fast tyre changes within each tick.

const MAX_STEER := 0.56           # Wheel angle in radians at low speed.
const HALF_STEER_SPEED := 36.0   # Halve steering lock at this speed.
const STEER_RESPONSE := 12.0      # Steering response per second.
const CENTER_RESPONSE := 17.0     # Faster release and direction changes.
const TOUCH_MARGIN := 8.0         # Pedal centre-line tolerance in pixels.
const TILT_DEAD_ZONE := 2.0      # Degrees either side of level to ignore.
const TILT_FULL_LOCK := 32.0     # Degrees of phone rotation for full steering.
const TILT_CORRECTION := 4.0     # Gravity correction per second to prevent gyro drift.
const TILT_FALLBACK := 10.0      # Response per second without gyro movement.
const TILT_MIN_GRAVITY := 2.0    # Ignore unreliable tilt near flat, in m/s².
const WHEEL_RADIUS := 0.36        # Rolling radius in metres.
const RAIL_CLEARANCE := 3.0      # Leave space for both wings at the barrier.
const RAIL_RESPONSE := 6.0       # Align with the rail after an impact.
const CAMERA_DISTANCE := 6.4      # Distance behind the chassis.
const CAMERA_HEIGHT := 2.75       # Camera height above the road.
const CAMERA_PITCH := -0.235      # Downward pitch in radians.
const CAMERA_RESPONSE := 10.0     # Heading follow rate per second.
const CAMERA_FOV := 60.0          # Vertical field of view in degrees.

const Formula = preload("res://formula.gd")
var model := Formula.new()
var heading := 0.0
var _angle := 0.0
var _spin := 0.0

var velocity := Vector2.ZERO
var surface_grip := 1.0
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
	surface_grip = 1.0
	set_controls(0, 0, 0)
	present(1.0)


func set_controls(steering: float, throttle: float, brake: float) -> void:
	steering_input = clampf(steering, -1.0, 1.0)
	throttle_input = clampf(throttle, 0.0, 1.0)
	brake_input = clampf(brake, 0.0, 1.0)


func advance(delta: float) -> void:
	_previous_position = position
	_previous_heading = heading
	_previous_angle = _angle
	_previous_spin = _spin
	for step in SUBSTEPS:
		_integrate(delta / SUBSTEPS)


# Interpolate the visual pose and wheel travel together, including fast spins.
func present(alpha: float) -> void:
	model.position = _previous_position.lerp(position, alpha) - position
	model.rotation.y = -lerpf(_previous_heading, heading, alpha)
	model.animate(lerpf(_previous_angle, _angle, alpha), lerpf(_previous_spin, _spin, alpha))


func slide_along_rail(center: Vector2, normal: Vector2, offset: float, delta: float) -> void:
	var limit := center + normal * (offset - RAIL_CLEARANCE)
	position = Vector3(limit.x, 0, limit.y)
	velocity -= normal * maxf(0.0, velocity.dot(normal))
	var forward := Vector2(sin(heading), -cos(heading))
	if forward.dot(normal) > 0.0:
		var tangent := Vector2(normal.y, -normal.x)
		if tangent.dot(forward) < 0.0:
			tangent = -tangent
		heading = lerp_angle(heading, atan2(tangent.x, -tangent.y), 1.0 - exp(-RAIL_RESPONSE * delta))


func _integrate(dt: float) -> void:
	var forward := Vector2(sin(heading), -cos(heading))
	var side := Vector2(-forward.y, forward.x)
	var speed := velocity.dot(forward)
	var drift := velocity.dot(side)
	var speed_sq := velocity.length_squared()

	var response := CENTER_RESPONSE if _steer * steering_input <= 0.0 else STEER_RESPONSE
	_steer = lerpf(_steer, steering_input, 1.0 - exp(-response * dt))
	_angle = _steer * MAX_STEER / (1.0 + speed_sq / (HALF_STEER_SPEED * HALF_STEER_SPEED))
	var wheel := Vector2.from_angle(_angle)
	var wheel_side := Vector2(-wheel.y, wheel.x)

	# Each axle sees a different sideways speed as the body rotates.
	var front_velocity := Vector2(speed, drift + FRONT_ARM * _yaw_rate)
	var rear_slip := drift - REAR_ARM * _yaw_rate
	var grip := (GRIP + DOWNFORCE * speed_sq) * surface_grip
	var front_limit := grip * (REAR_ARM / (FRONT_ARM + REAR_ARM) + _load_shift)
	var rear_limit := grip - front_limit
	var braking := minf(BRAKING * brake_input, absf(speed) / dt) * signf(speed)
	var drive := DRIVE * throttle_input if brake_input == 0.0 else 0.0

	# Limit the combined demand so heavy braking still leaves steering authority.
	var stiffness := CORNER_STIFFNESS * surface_grip / maxf(absf(speed), SLIP_SPEED_FLOOR)
	var front_x := -braking * BRAKE_BIAS
	var front_y := -front_velocity.dot(wheel_side) * stiffness
	var front := (wheel * front_x + wheel_side * front_y).limit_length(front_limit)
	var rear_x := drive - braking * (1.0 - BRAKE_BIAS)
	var rear := Vector2(rear_x, -rear_slip * stiffness).limit_length(rear_limit)
	var acceleration := front.x + rear.x

	var shift := clampf(-acceleration / GRIP, -1.0, 1.0) * LOAD_SHIFT
	_load_shift = lerpf(_load_shift, shift, 1.0 - exp(-LOAD_RESPONSE * dt))
	_yaw_rate += (FRONT_ARM * front.y - REAR_ARM * rear.y) / YAW_INERTIA * dt
	heading += _yaw_rate * dt
	# Keep momentum in world space, even when the nose changes direction.
	velocity += (forward * acceleration + side * (front.y + rear.y)) * dt
	velocity = velocity.move_toward(Vector2.ZERO, (ROLLING_DRAG + AIR_DRAG * speed_sq) * dt)
	position += Vector3(velocity.x, 0, velocity.y) * dt
	_spin -= speed * dt / WHEEL_RADIUS
