extends Node2D

const RaceCar = preload("res://car.gd")
const RaceControls = preload("res://controls.gd")

@onready var car: RaceCar = $Car

var controls: RaceControls
var camera := Camera2D.new()


func _ready() -> void:
	var viewport_size := get_viewport_rect().size
	car.position = viewport_size * Vector2(0.5, 0.795)
	car.reset_physics_interpolation()
	camera.position = car.position
	camera.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	add_child(camera)
	camera.reset_physics_interpolation()

	var hud_layer := CanvasLayer.new()
	add_child(hud_layer)
	controls = RaceControls.new()
	hud_layer.add_child(controls)


func _physics_process(delta: float) -> void:
	var steering := controls.get_steering_input(delta)
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		steering -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		steering += 1.0

	car.set_controls(
		clampf(steering, -1.0, 1.0),
		maxf(controls.get_throttle_input(), float(Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W))),
		maxf(controls.get_brake_input(), float(Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)))
	)
	# Move both on the same tick so Godot interpolates them together.
	var lead := camera.position - car.position
	car.advance(delta)
	var blend := 1.0 - exp(-RaceCar.CAMERA_RESPONSE * delta)
	camera.position = car.position + lead.lerp(car.velocity * RaceCar.CAMERA_LEAD, blend)


func _draw() -> void:
	var viewport_size := get_viewport_rect().size
	var center := viewport_size * 0.5
	var outer_radii := Vector2(viewport_size.x * 0.46, viewport_size.y * 0.38)
	var inner_radii := Vector2(viewport_size.x * 0.31, viewport_size.y * 0.21)
	var center_radii := (outer_radii + inner_radii) * 0.5

	# The viewport clear colour supplies the grass beyond the oval.
	draw_colored_polygon(_ellipse_points(center, outer_radii), Color("#45484b"))
	draw_colored_polygon(_ellipse_points(center, inner_radii), Color("#34743d"))

	_draw_ellipse_outline(center, outer_radii, Color("#c8c8c3"), 3.0)
	_draw_ellipse_outline(center, inner_radii, Color("#c8c8c3"), 3.0)
	_draw_centerline(center, center_radii)


func _ellipse_points(center: Vector2, radii: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(96):
		var angle := TAU * float(index) / 96.0
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	return points


func _draw_ellipse_outline(center: Vector2, radii: Vector2, color: Color, width: float) -> void:
	var points := _ellipse_points(center, radii)
	points.append(points[0])
	draw_polyline(points, color, width, true)


func _draw_centerline(center: Vector2, radii: Vector2) -> void:
	for index in range(56):
		var start_angle := TAU * float(index) / 56.0
		var end_angle := start_angle + TAU / 56.0 * 0.5
		var start := center + Vector2(cos(start_angle) * radii.x, sin(start_angle) * radii.y)
		var finish := center + Vector2(cos(end_angle) * radii.x, sin(end_angle) * radii.y)
		draw_line(start, finish, Color("#d8d8d3"), 3.0, true)
