extends Node2D
class_name RaceCar

# Track units are pixels and seconds. Forces are per unit of car mass.
const DRIVE := 320.0              # Rear-wheel acceleration.
const BRAKING := 680.0            # Total requested deceleration.
const BRAKE_BIAS := 0.62          # Fraction sent to the front.
const ROLLING_DRAG := 18.0        # Coasting resistance.
const AIR_DRAG := 0.001           # Quadratic drag sets top speed near 550.
const GRIP := 720.0               # Combined tyre acceleration at low speed.
const DOWNFORCE := 0.0012         # Extra grip per squared speed.
const LOAD_SHIFT := 0.14          # Front load change at one grip limit.
const LOAD_RESPONSE := 12.0       # How quickly weight shifts, per second.
const FRONT_ARM := 19.0           # Centre of mass to front axle.
const REAR_ARM := 17.0            # Centre of mass to rear axle.
const YAW_INERTIA := 510.0        # Squared radius of gyration.
const CORNER_STIFFNESS := 1950.0  # Side force per unit of slip.
const SLIP_SPEED_FLOOR := 90.0    # Softens tyre response near standstill.
const SUBSTEPS := 2               # Resolve fast tyre changes within each tick.

const MAX_STEER := 0.56           # Wheel angle in radians at low speed.
const HALF_STEER_SPEED := 360.0   # Halve steering lock at this speed.
const STEER_RESPONSE := 12.0      # Steering response per second.
const CENTER_RESPONSE := 17.0     # Faster release and direction changes.
const TOUCH_MARGIN := 8.0         # Keep a button held across small finger slips.
const TILT_DEAD_ZONE := 2.0      # Degrees either side of level to ignore.
const TILT_FULL_LOCK := 32.0     # Degrees of phone rotation for full steering.
const TILT_CORRECTION := 4.0     # Gravity correction per second to prevent gyro drift.
const TILT_FALLBACK := 10.0      # Response per second without gyro movement.
const TILT_MIN_GRAVITY := 2.0    # Ignore unreliable tilt near flat, in m/s².
const CAMERA_LEAD := 0.23         # Seconds of road visible ahead of centre.
const CAMERA_RESPONSE := 5.5      # Look-ahead smoothing per second.

var velocity := Vector2.ZERO
var steering_input := 0.0
var throttle_input := 0.0
var brake_input := 0.0

var _steer := 0.0
var _yaw_rate := 0.0
var _load_shift := 0.0


func set_controls(steering: float, throttle: float, brake: float) -> void:
	steering_input = clampf(steering, -1.0, 1.0)
	throttle_input = clampf(throttle, 0.0, 1.0)
	brake_input = clampf(brake, 0.0, 1.0)


func advance(delta: float) -> void:
	for step in SUBSTEPS:
		_integrate(delta / SUBSTEPS)


func _integrate(dt: float) -> void:
	var forward := Vector2.from_angle(rotation)
	var side := Vector2(-forward.y, forward.x)
	var speed := velocity.dot(forward)
	var drift := velocity.dot(side)
	var speed_sq := velocity.length_squared()

	var response := CENTER_RESPONSE if _steer * steering_input <= 0.0 else STEER_RESPONSE
	_steer = lerpf(_steer, steering_input, 1.0 - exp(-response * dt))
	var angle := _steer * MAX_STEER / (1.0 + speed_sq / (HALF_STEER_SPEED * HALF_STEER_SPEED))
	var wheel := Vector2.from_angle(angle)
	var wheel_side := Vector2(-wheel.y, wheel.x)

	# Each axle sees a different sideways speed as the body rotates.
	var front_velocity := Vector2(speed, drift + FRONT_ARM * _yaw_rate)
	var rear_slip := drift - REAR_ARM * _yaw_rate
	var grip := GRIP + DOWNFORCE * speed_sq
	var front_limit := grip * (REAR_ARM / (FRONT_ARM + REAR_ARM) + _load_shift)
	var rear_limit := grip - front_limit
	var braking := minf(BRAKING * brake_input, absf(speed) / dt) * signf(speed)
	var drive := DRIVE * throttle_input if brake_input == 0.0 else 0.0

	# Limit the combined demand so heavy braking still leaves steering authority.
	var stiffness := CORNER_STIFFNESS / maxf(absf(speed), SLIP_SPEED_FLOOR)
	var front_x := -braking * BRAKE_BIAS
	var front_y := -front_velocity.dot(wheel_side) * stiffness
	var front := (wheel * front_x + wheel_side * front_y).limit_length(front_limit)
	var rear_x := drive - braking * (1.0 - BRAKE_BIAS)
	var rear := Vector2(rear_x, -rear_slip * stiffness).limit_length(rear_limit)
	var acceleration := front.x + rear.x

	var shift := clampf(-acceleration / GRIP, -1.0, 1.0) * LOAD_SHIFT
	_load_shift = lerpf(_load_shift, shift, 1.0 - exp(-LOAD_RESPONSE * dt))
	_yaw_rate += (FRONT_ARM * front.y - REAR_ARM * rear.y) / YAW_INERTIA * dt
	rotation += _yaw_rate * dt
	# Keep momentum in world space, even when the nose changes direction.
	velocity += (forward * acceleration + side * (front.y + rear.y)) * dt
	velocity = velocity.move_toward(Vector2.ZERO, (ROLLING_DRAG + AIR_DRAG * speed_sq) * dt)
	position += velocity * dt


func _draw() -> void:
	var wheel_color := Color("#090909")
	var body_color := Color("#111214")
	var detail_color := Color("#292b2e")

	for wheel_position in [
		Vector2(-16.0, -17.0),
		Vector2(13.0, -17.0),
		Vector2(-16.0, 9.0),
		Vector2(13.0, 9.0)
	]:
		draw_rect(Rect2(wheel_position, Vector2(14.0, 8.0)), wheel_color)

	draw_rect(Rect2(Vector2(-31.0, -17.0), Vector2(8.0, 34.0)), body_color)
	draw_rect(Rect2(Vector2(24.0, -19.0), Vector2(8.0, 38.0)), body_color)
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(31.0, -7.0),
			Vector2(25.0, -12.0),
			Vector2(8.0, -11.0),
			Vector2(-18.0, -8.0),
			Vector2(-25.0, -4.0),
			Vector2(-27.0, 0.0),
			Vector2(-25.0, 4.0),
			Vector2(-18.0, 8.0),
			Vector2(8.0, 11.0),
			Vector2(25.0, 12.0),
			Vector2(31.0, 7.0)
		]),
		body_color
	)
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(10.0, -5.0),
			Vector2(5.0, -7.0),
			Vector2(-3.0, -6.0),
			Vector2(-7.0, -3.0),
			Vector2(-7.0, 3.0),
			Vector2(-3.0, 6.0),
			Vector2(5.0, 7.0),
			Vector2(10.0, 5.0)
		]),
		detail_color
	)
