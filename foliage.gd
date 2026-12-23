extends RefCounted

# Three intersecting planes share a cutout texture and curved lighting normals.
# Keep a single mesh per species across races, including the shadow pass.
static var _spruce: ArrayMesh
static var _broadleaf: ArrayMesh


static func mesh(evergreen: bool) -> ArrayMesh:
	if evergreen and _spruce:
		return _spruce
	if not evergreen and _broadleaf:
		return _broadleaf
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer in 3:
		var axis := Vector3.RIGHT.rotated(Vector3.UP, PI * layer / 3.0)
		var width := 4.2 if evergreen else 5.2
		for side in range(-1, 2, 2):
			var normal := axis.cross(Vector3.UP) * side
			for strip in 4:
				for i in [0, 2, 1, 0, 3, 2]:
					var u := (strip + (1 if i == 1 or i == 2 else 0)) * 0.25
					var h := 1.0 if i > 1 else 0.0
					var x := side * (2.0 * u - 1.0)
					var pos := axis * x * width + Vector3.UP * (14.5 * h - 0.6)
					surface.set_uv(Vector2(u, 1.0 - h))
					surface.set_normal((normal * 0.42 + axis * x + Vector3.UP * (h - 0.25)).normalized())
					surface.add_vertex(pos)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _needles(evergreen)
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.46
	mat.roughness = 1.0
	mat.texture_repeat = false
	surface.set_material(mat)
	var result := surface.commit()
	if evergreen:
		_spruce = result
	else:
		_broadleaf = result
	return result


# Noise at three scales shapes the crown, branch tips and sunlit leaves.
static func _needles(evergreen: bool) -> ImageTexture:
	var image := Image.create(192, 256, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 512
	noise.frequency = 0.09
	noise.fractal_octaves = 3
	for y in 256:
		for x in 192:
			var h := (y - 3) / 228.0
			var r := absf(x - 96) / 96.0
			var tip := noise.get_noise_2d(x * 1.8, y * 3.0)
			var branch := noise.get_noise_2d(x * 0.42, y * 1.14)
			var shape := 0.0
			if evergreen:
				# Boughs sweep down from the centre of the tree.
				var tier := h * 17.0 - r * 1.32 + 0.41 * branch
				var bough := sin(tier * TAU)
				shape = pow(clampf(h, 0, 1), 0.80) * (0.80 + 0.19 * bough + 0.29 * branch + 0.18 * tip) - r
				shape = minf(shape, 0.92 - h + 0.09 * r + 0.12 * branch)
				branch += bough * 0.14
			else:
				shape = 0.88 - Vector2(r, (h - 0.46) * 2.17).length() + branch * 0.24 + tip * 0.12
			var lit := clampf(0.72 - 0.42 * h + 0.51 * branch + 0.50 * tip, 0, 1)
			var leaves := Color("#163423").lerp(Color("#6a934e") if evergreen else Color("#9bbd43"), lit)
			if shape <= 0 or x < 2 or x > 189 or y < 3:
				if h > 0.05 and r < 0.05 * h:
					leaves = Color("#574432")
				else:
					leaves.a = 0
			image.set_pixel(x, y, leaves)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
