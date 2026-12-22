extends Node3D

const Geometry = preload("res://geometry.gd")
const SEGMENTS := 192
const WIDTH := 6.1
const SHORT := 21.24
const LONG := 49.28
const RAIL_OFFSET := 11.5
const WHITE := Color("#f5f4e9")
const RED := Color("#e52f31")
const DARK := Color("#202938")
const GOLD := Color("#ffbd21")


func _ready() -> void:
	var ground := Geometry.new()
	var details := Geometry.new()
	var horizon := Geometry.new()
	var random := RandomNumberGenerator.new()
	random.seed = 716
	ground.box(Vector3(0, -0.12, 0), Vector3(460, 0.18, 460), Color("#6bab42"))
	for i in SEGMENTS:
		var a := TAU*i/SEGMENTS
		var b := TAU*(i+1)/SEGMENTS
		_strip(ground, a, b, -WIDTH, WIDTH, Color("#50545d"))
		for side in range(-1, 2, 2):
			var edge := WIDTH*side
			var paint := RED if i%4 < 2 else WHITE
			_strip(details, a, b, edge, edge+0.19*side, WHITE)
			_strip(details, a, b, edge+0.19*side, edge+0.98*side, paint)
			_strip(ground, a, b, edge+0.98*side, edge+2.2*side, Color("#409780"))
			if i%6 == 0:
				var post := _point(a, edge+2.65*side)
				details.box(post+Vector3.UP*0.31, Vector3(0.13, 0.62, 0.13), WHITE)
				details.box(post+Vector3.UP*0.49, Vector3(0.14, 0.13, 0.14), RED)
		if i%4 < 2 and i != 0:
			_strip(details, a, b, -0.055, 0.055, Color("#b6bcc0"), 0.012)
		# Alternating barrier blocks and continuous rails outside the run-off.
		var p := _point(a, RAIL_OFFSET)
		var q := _point(b, RAIL_OFFSET)
		var axes := Basis.looking_at(q-p)
		var mid := (p+q)*0.5
		details.box(mid+Vector3.UP*0.38, Vector3(0.36, 0.76, p.distance_to(q)+0.03), WHITE if i%8<4 else RED, axes)
		details.box(mid+Vector3.UP*0.81, Vector3(0.39, 0.09, p.distance_to(q)+0.03), DARK, axes)
		if i%3 == 0:
			_pine(details, _point(a, random.randf_range(20, 32)), random.randf_range(4, 10))
		if i%8 == 0:
			var peak := Vector3(cos(a), 0, sin(a))*149
			var height := random.randf_range(17, 46)
			horizon.tube(peak-Vector3.UP*4, peak+Vector3.UP*height, 44, 0, Color("#56778a"), 7)
			if height > 33:
				var cap := peak+Vector3.UP*height
				horizon.tube(cap-Vector3.UP*(height+4)*0.24, cap+Vector3.UP*0.3, 10.7, 0, WHITE, 7)
	_start_line(details)
	_grandstand(details)
	ground.bake(self, "GrassAndAsphalt", _grain(random))
	details.bake(self, "CircuitFurniture")
	horizon.bake(self, "Horizon")


func _point(angle: float, offset: float) -> Vector3:
	var normal := Vector3(cos(angle)/SHORT, 0, -sin(angle)/LONG).normalized()
	return Vector3(SHORT*cos(angle), 0, -LONG*sin(angle)) + normal*offset


# Outside the oval, project onto the closest point of the centre ellipse.
func check_rail(car: RaceCar, delta: float) -> void:
	var pos := Vector2(car.position.x, car.position.z)
	var scaled := pos / Vector2(SHORT, LONG)
	if scaled.length_squared() <= 1.0:
		return
	var angle := scaled.angle()
	for i in 4:
		var point := Vector2(SHORT*cos(angle), LONG*sin(angle))
		var tangent := Vector2(-SHORT*sin(angle), LONG*cos(angle))
		var diff := point - pos
		angle -= diff.dot(tangent) / (tangent.length_squared() - diff.dot(point))
	var center := Vector2(SHORT*cos(angle), LONG*sin(angle))
	var outward := pos - center
	if outward.length() > RAIL_OFFSET - RaceCar.RAIL_CLEARANCE:
		car.slide_along_rail(center, outward.normalized(), RAIL_OFFSET, delta)


func _strip(g, a: float, b: float, x: float, y: float, color: Color, height := 0.0) -> void:
	var low := minf(x, y)
	var high := maxf(x, y)
	var up := Vector3.UP*height
	g.quad(_point(a, low)+up, _point(a, high)+up, _point(b, high)+up, _point(b, low)+up, color)


func _grain(random: RandomNumberGenerator) -> StandardMaterial3D:
	var image := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var shade := random.randf_range(0.78, 1.0)
			image.set_pixel(x, y, Color(shade, shade, shade))
	image.generate_mipmaps()
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	return material


func _pine(g, p: Vector3, height: float) -> void:
	g.tube(p, p+Vector3.UP*height*0.45, 0.22, 0.16, Color("#6b4936"), 5)
	g.tube(p+Vector3.UP*height*0.18, p+Vector3.UP*height*0.84, height*0.27, 0, Color("#236249"), 7)
	g.tube(p+Vector3.UP*height*0.48, p+Vector3.UP*height, height*0.21, 0, Color("#368354"), 7)


func _start_line(g) -> void:
	var base := _point(0.24, 0)
	var axes := Basis.looking_at(_point(0.241, 0)-base)
	for i in 24:
		for j in 2:
			var center := base + axes*Vector3((i-11.5)*0.5, 0.014, j*0.5)
			g.box(center, Vector3(0.5, 0.012, 0.5), WHITE if (i+j)%2 else DARK, axes)
	for s in range(-1, 2, 2):
		var leg := base + axes.x*8.9*s
		g.box(leg+Vector3.UP*2.7, Vector3(0.4, 5.4, 0.5), DARK, axes)
		g.box(leg+Vector3.UP*0.7, Vector3(0.55, 1.4, 0.65), GOLD, axes)
	g.box(base+Vector3.UP*5.4, Vector3(18.4, 0.94, 0.52), DARK, axes)
	g.box(base+Vector3.UP*5.92, Vector3(18.5, 0.1, 0.55), GOLD, axes)
	for i in range(-2, 3):
		var light := base+axes*Vector3(i*0.68, 5.4, 0.27)
		g.tube(light, light+axes.z*0.06, 0.2, 0.2, Color("#30f389"), 10)
	for s in range(-1, 2, 2):
		for i in 5:
			for j in 2:
				var square := base+axes*Vector3(s*(5.7+i*0.44), 5.18+j*0.44, 0.27)
				if (i+j)%2:
					g.box(square, Vector3(0.44, 0.44, 0.02), WHITE, axes)


func _grandstand(g) -> void:
	for i in 7:
		var h := 0.65+i*0.43
		g.box(Vector3(34.5+i*0.78, h*0.5, 0), Vector3(0.8, h, 23), DARK)
		g.box(Vector3(34.5+i*0.78, h, 0), Vector3(0.78, 0.15, 23), RED if i%3 else WHITE)
	for i in 6:
		g.box(Vector3(39, 3, i*4.5-11.25), Vector3(0.21, 6, 0.21), DARK)
	g.box(Vector3(36.8, 6, 0), Vector3(7.2, 0.27, 24), WHITE)
	g.box(Vector3(33.2, 5.85, 0), Vector3(0.15, 0.4, 24), RED)
