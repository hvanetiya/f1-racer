extends SubViewport

# Static showroom. Render only after a livery change and reuse the frame.
const Formula = preload("res://formula.gd")
const Geometry = preload("res://geometry.gd")
var config := preload("res://weekend.gd").new()
var _car: Formula
var _paint := -1


func _ready() -> void:
	size = Vector2i(1183, 672)
	own_world_3d = true
	render_target_update_mode = UPDATE_DISABLED
	if DisplayServer.get_name() == "headless":
		return
	msaa_3d = Viewport.MSAA_2X
	_car = Formula.new()
	add_child(_car)
	_car.build(RaceCar.FRONT_ARM, RaceCar.REAR_ARM, RaceCar.WHEEL_RADIUS)
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(-6.0, 2.55, -6.3)
	camera.look_at(Vector3(0, 0.58, -0.24))
	camera.fov = 27
	var env := Environment.new()
	camera.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#101723")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#cfddff")
	env.ambient_light_energy = 0.52
	# Reflect the bright overhead panels without a real-time reflection probe.
	var studio := PanoramaSkyMaterial.new()
	var panorama := Image.create(256,128,false,Image.FORMAT_RGB8)
	panorama.fill(Color("#283348"))
	for y in [18,36,51]:
		for x in range(0,256,64):
			panorama.fill_rect(Rect2i(x+6,y,52,6),Color("#eaf4ff"))
	panorama.generate_mipmaps()
	studio.panorama = ImageTexture.create_from_image(panorama)
	env.sky = Sky.new()
	env.sky.sky_material = studio
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	for angle in [-43, 132]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = Vector3(-52, angle, 0)
		lamp.light_energy = 1.65
		lamp.shadow_enabled = angle == 132
		lamp.directional_shadow_max_distance = 20
		add_child(lamp)
	_bay()
	refresh()


func refresh() -> void:
	if _paint == config.paint or not _car:
		return
	_paint = config.paint
	_car.set_paint(_paint)
	render_target_update_mode = UPDATE_ONCE


func _bay() -> void:
	var bay := Node3D.new()
	add_child(bay)
	var room := Geometry.new()
	var strips := Geometry.new()
	var dark := Color("#151e2c")
	var metal := Color("#344051")
	var orange := Color("#ff6337")
	room.box(Vector3(0,-0.06,0), Vector3(26,0.1,26), metal)
	for i in range(-6,7):
		room.box(Vector3(i*1.5,0,0),Vector3(0.012,0.005,16),dark)
		room.box(Vector3(0,0,i*1.5),Vector3(16,0.005,0.012),dark)
		room.box(Vector3(i*1.5,2.8,5),Vector3(1.48,5.6,0.2),dark)
		room.box(Vector3(5,2.8,i*1.5),Vector3(0.2,5.6,1.48),dark)
		room.box(Vector3(4.62,0.8,i*1.5),Vector3(0.7,1.6,1.46),metal)
		for j in 6:
			room.box(Vector3(4.26,j*0.21+0.26,i*1.5),Vector3(0.02,0.035,1.35),dark)
		strips.box(Vector3(4.2,1.62,i*1.5),Vector3(0.03,0.048,1.48),orange)
		strips.box(Vector3(4.86,2.8,i*1.5),Vector3(0.04,0.09,1.38),Color.WHITE)
	for side in [-1,1]:
		room.box(Vector3(side*1.62,0,0),Vector3(0.055,0.009,7.1),orange)
		room.box(Vector3(0,0,side*3.55),Vector3(3.29,0.009,0.055),orange)
		for i in 6:
			room.box(Vector3(side*1.87,0,i*1.2-3),Vector3(0.18,0.008,0.03),Color.WHITE)
	for i in range(-3,4):
		strips.box(Vector3(i*1.5,1.65,4.86),Vector3(0.046,3.3,0.05),Color("#ccdfff"))
	room.bake(bay,"ServiceBay")
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	strips.bake(bay,"StripLights",light)
