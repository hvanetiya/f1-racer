extends Node3D

const Geometry = preload("res://geometry.gd")
const CARBON := Color("#17191c")
const EDGE := Color("#303237")
const BLACK := Color("#0a0b0d")
const SATIN := Color("#292c31")
const STEEL := Color("#8894a1")

var wheels: Array[MeshInstance3D] = []


func build(front: float, rear: float, radius: float) -> void:
	var body := Geometry.new()
	body.project_faces = true
	# Floor, nose, sidepods and tapered engine cover, facing local -Z.
	body.box(Vector3(0, 0.12, 0.24), Vector3(1.58, 0.08, 3.24), BLACK)
	_shell(body, -2.65, -0.45, 0.12, 0.36, 0.22, 0.65, CARBON)
	_shell(body, -0.45, 1.96, 0.36, 0.23, 0.65, 0.38, CARBON)
	_shell(body, 0.32, 1.72, 0.27, 0.11, 1.05, 0.42, EDGE)
	body.box(Vector3(0, 0.92, 0.31), Vector3(0.26, 0.17, 0.08), BLACK)
	body.box(Vector3(0, 1.07, 0.35), Vector3(0.32, 0.045, 0.08), SATIN)
	# Helmet, visor and cockpit hoop.
	body.tube(Vector3(0, 0.58, -0.14), Vector3(0, 0.85, -0.14), 0.19, 0.15, SATIN, 12)
	body.box(Vector3(0, 0.75, -0.28), Vector3(0.29, 0.09, 0.09), BLACK)
	body.tube(Vector3(0, 0.62, -0.61), Vector3(0, 0.86, -0.51), 0.025, 0.025, BLACK)
	for s in range(-1, 2, 2):
		var x := float(s)
		_shell(body, -0.62, 1.48, 0.32, 0.1, 0.55, 0.27, CARBON, 0.49*x)
		body.tube(Vector3(0, 0.86, -0.51), Vector3(0.29*x, 0.86, -0.22), 0.026, 0.026, BLACK)
		body.tube(Vector3(0.29*x, 0.86, -0.22), Vector3(0.24*x, 0.68, 0.32), 0.026, 0.026, BLACK)
		body.box(Vector3(0.52*x, 0.64, -0.54), Vector3(0.2, 0.085, 0.1), SATIN)
		body.tube(Vector3(0.3*x, 0.5, -0.54), Vector3(0.5*x, 0.64, -0.54), 0.022, 0.022, BLACK)
		# Intake lip, cooling slots, floor fences and lower wishbones.
		body.box(Vector3(0.54*x, 0.38, -0.632), Vector3(0.4, 0.19, 0.026), BLACK)
		for slot in 7:
			var z := -0.28 + slot * 0.105
			body.box(Vector3(0.5*x, 0.51 - slot*0.014, z), Vector3(0.25, 0.025, 0.038), BLACK)
		body.box(Vector3(0.79*x, 0.18, 0.19), Vector3(0.03, 0.14, 2.24), CARBON)
		for z in [-front, rear]:
			for arm in [-0.34, 0.34]:
				body.tube(Vector3(0.19*x, 0.48, z+arm), Vector3(0.87*x, 0.4, z), 0.028, 0.018, SATIN)
			body.tube(Vector3(0.16*x, 0.57, z), Vector3(0.81*x, 0.2, z), 0.027, 0.02, STEEL)
		for blade in 3:
			body.box(Vector3(0.63*x, 0.19+blade*0.047, -2.63+blade*0.088),
					Vector3(0.73, 0.024, 0.13), EDGE, Basis(Vector3.RIGHT, -0.15))
		# Wing endplates, supports and diffuser vanes.
		body.box(Vector3(1.01*x, 0.19, -2.54), Vector3(0.045, 0.26, 0.54), CARBON)
		body.box(Vector3(0.81*x, 0.77, 2.1), Vector3(0.055, 0.52, 0.54), CARBON)
		body.box(Vector3(0.16*x, 0.55, 2.04), Vector3(0.05, 0.72, 0.13), BLACK)
		for j in 3:
			body.box(Vector3(x*(0.21+j*0.18), 0.15, 1.95), Vector3(0.03, 0.19, 0.54), EDGE)
		for z in [-front, rear]:
			for offset in [-0.37, 0.37]:
				body.tube(Vector3(0.2*x, 0.29, z+offset), Vector3(0.99*x, radius, z), 0.04, 0.026, BLACK)
			var wheel := _wheel(x, radius, z > 0)
			wheel.position = Vector3(0.99*x, radius, z)
			wheels.append(wheel)
	body.box(Vector3(0, 0.14, -2.59), Vector3(2, 0.065, 0.45), CARBON)
	body.box(Vector3(0, 0.22, -2.4), Vector3(2, 0.04, 0.16), SATIN)
	body.box(Vector3(0, 0.72, 2.03), Vector3(1.6, 0.075, 0.32), EDGE)
	body.box(Vector3(0, 0.92, 2.16), Vector3(1.6, 0.17, 0.32), CARBON)
	body.box(Vector3(0, 1.015, 2.19), Vector3(1.62, 0.026, 0.29), SATIN)
	body.box(Vector3(0, 0.32, 2.17), Vector3(0.2, 0.19, 0.08), BLACK)
	for i in 3:
		body.box(Vector3(0, 0.265+i*0.055, 2.22), Vector3(0.14, 0.034, 0.015), Color("#ff2424"))
	# Hollow tailpipe, main plane, DRS pivot, split diffuser.
	body.tube(Vector3(0, 0.51, 1.6), Vector3(0, 0.51, 2.17), 0.097, 0.085, STEEL, 12)
	body.tube(Vector3(0, 0.51, 2.17), Vector3(0, 0.51, 2.18), 0.071, 0.071, BLACK, 12)
	body.box(Vector3(0, 0.86, 2.28), Vector3(1.58, 0.036, 0.15), EDGE, Basis(Vector3.RIGHT, -0.32))
	body.box(Vector3(0, 1.037, 2.08), Vector3(0.09, 0.06, 0.32), BLACK)
	body.box(Vector3(0, 0.175, 1.89), Vector3(1.48, 0.039, 0.62), SATIN, Basis(Vector3.RIGHT, -0.14))
	var finish := StandardMaterial3D.new()
	finish.albedo_texture = _weave()
	finish.uv1_scale = Vector3(4, 4, 1)
	finish.metallic = 0.32
	finish.roughness = 0.38
	body.bake(self, "Carbon", finish)


func _weave() -> ImageTexture:
	var image := Image.create(32, 32, false, Image.FORMAT_RGB8)
	for y in 32:
		for x in 32:
			var warp := (x / 4 + y / 4) % 4 < 2
			var thread := x if warp else y
			var shade := (0.94 if warp else 0.69) + 0.055 * (thread % 2)
			image.set_pixel(x, y, Color(shade, shade, shade))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _shell(g, a: float, b: float, w: float, v: float, h: float, k: float, color: Color, x := 0.0) -> void:
	var p := Vector3(x, 0, a)
	var q := Vector3(x, 0, b)
	var start := [p+Vector3(-w, 0.15, 0), p+Vector3(w, 0.15, 0), p+Vector3(w*0.68, h, 0), p+Vector3(-w*0.68, h, 0)]
	var end := [q+Vector3(-v, 0.15, 0), q+Vector3(v, 0.15, 0), q+Vector3(v*0.68, k, 0), q+Vector3(-v*0.68, k, 0)]
	for i in 4:
		g.quad(start[i-1], start[i], end[i], end[i-1], color)
	g.quad(start[3], start[2], start[1], start[0], color)
	g.quad(end[0], end[1], end[2], end[3], color)


func _wheel(side: float, r: float, rear: bool) -> MeshInstance3D:
	var g := Geometry.new()
	var width := 0.225 if rear else 0.18
	var out := Vector3.RIGHT * side
	g.tube(-out*width, out*width, r, r, Color("#181b21"), 20)
	g.tube(out*width, out*(width+0.008), r*0.84, r*0.84, SATIN, 20)
	g.tube(out*(width+0.008), out*(width+0.016), r*0.78, r*0.78, BLACK, 20)
	for bolt in 6:
		var radial := Vector3.UP.rotated(Vector3.RIGHT, TAU * bolt / 6) * 0.095
		g.tube(radial + out*(width+0.025), radial + out*(width+0.034), 0.014, 0.014, STEEL, 5)
	for i in 5:
		g.box(out*(width+0.02), Vector3(0.016, 0.025, r*1.18), STEEL, Basis(Vector3.RIGHT, i*PI/5))
	g.tube(out*(width+0.028), out*(width+0.045), 0.08, 0.06, CARBON)
	g.box(out*(width-0.045)+Vector3.UP*r, Vector3(0.07, 0.006, 0.046), STEEL)
	var axle := "RearWheel" if rear else "FrontWheel"
	return g.bake(self, axle + ("Left" if side < 0 else "Right"))


func animate(steer: float, spin: float) -> void:
	for i in wheels.size():
		wheels[i].rotation = Vector3(spin, -steer if i % 2 == 0 else 0.0, 0)
