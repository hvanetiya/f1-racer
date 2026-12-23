extends RefCounted

var full_lock := RaceCar.TILT_FULL_LOCK
var neutral := 0.0
var roll := 0.0
var valid := false


func read(delta: float) -> float:
	if not OS.has_feature("android"):
		return 0.0
	var gravity := Input.get_gravity()
	if gravity.is_zero_approx():
		gravity = Input.get_accelerometer()
	return sample(delta, Input.get_gyroscope().z, gravity)


func sample(delta: float, gyro_z: float, gravity: Vector3) -> float:
	# Clockwise is right. Gravity anchors the angle when the phone stops moving.
	var down := Vector2(gravity.x, -gravity.y)
	if down.length() < RaceCar.TILT_MIN_GRAVITY:
		valid = false
		return 0.0
	var measured := atan2(down.x, down.y)
	if not valid:
		roll = measured
		valid = true
	else:
		var rate := RaceCar.TILT_FALLBACK if is_zero_approx(gyro_z) else RaceCar.TILT_CORRECTION
		roll = lerp_angle(roll - gyro_z * delta, measured, 1.0 - exp(-rate * delta))
	return steering(degrees())


func degrees() -> float:
	return rad_to_deg(angle_difference(neutral, roll)) if valid else 0.0


func centre() -> void:
	if valid:
		neutral = wrapf(roll, -PI, PI)


func steering(angle: float) -> float:
	var t := clampf(inverse_lerp(RaceCar.TILT_DEAD_ZONE, full_lock, absf(angle)), 0, 1)
	return signf(angle) * lerpf(t, t * t, RaceCar.TILT_CURVE)
