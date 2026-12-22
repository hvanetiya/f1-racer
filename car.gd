extends Node2D
class_name RaceCar

const MAX_SPEED := 560.0
const ACCELERATION := 300.0
const BRAKING := 760.0
const ROLLING_DRAG := 68.0
const TURN_RATE := 2.15
const LATERAL_GRIP := 7.5

var velocity := Vector2.ZERO
var steering_input := 0.0
var throttle_input := 0.0
var brake_input := 0.0


func set_controls(steering: float, throttle: float, brake: float) -> void:
	steering_input = steering
	throttle_input = throttle
	brake_input = brake


func _physics_process(delta: float) -> void:
	var forward := Vector2.RIGHT.rotated(rotation)
	var lateral := forward.rotated(PI * 0.5)
	var forward_speed := velocity.dot(forward)
	var lateral_speed := velocity.dot(lateral)

	if brake_input > 0.0:
		forward_speed = move_toward(forward_speed, 0.0, BRAKING * brake_input * delta)
	else:
		forward_speed = move_toward(forward_speed, MAX_SPEED * throttle_input, ACCELERATION * throttle_input * delta)
		if throttle_input == 0.0:
			forward_speed = move_toward(forward_speed, 0.0, ROLLING_DRAG * delta)

	lateral_speed = move_toward(lateral_speed, 0.0, LATERAL_GRIP * delta)

	if absf(forward_speed) > 8.0:
		var speed_factor := clampf(absf(forward_speed) / 180.0, 0.0, 1.25)
		rotation += steering_input * TURN_RATE * speed_factor * signf(forward_speed) * delta

	forward = Vector2.RIGHT.rotated(rotation)
	lateral = forward.rotated(PI * 0.5)
	velocity = forward * forward_speed + lateral * lateral_speed
	position += velocity * delta
	queue_redraw()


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
