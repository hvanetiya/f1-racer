extends RefCounted

# Bake many coloured primitives into one static surface per moving part.
var project_faces := false
var surface := SurfaceTool.new()


func _init() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func triangle(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	surface.set_color(color)
	var normal := (b - a).cross(c - a).normalized()
	surface.set_normal(normal)
	# Godot uses clockwise front faces.
	for point in [a, c, b]:
		var uv := Vector2(point.x, point.z) * 0.2
		if project_faces:
			match normal.abs().max_axis_index():
				Vector3.AXIS_X: uv = Vector2(point.z, point.y)
				Vector3.AXIS_Y: uv = Vector2(point.x, point.z)
				Vector3.AXIS_Z: uv = Vector2(point.x, point.y)
		surface.set_uv(uv)
		surface.add_vertex(point)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	triangle(a, b, c, color)
	triangle(a, c, d, color)


func box(center: Vector3, size: Vector3, color: Color, axes := Basis.IDENTITY) -> void:
	var x := axes.x * size.x * 0.5
	var y := axes.y * size.y * 0.5
	var z := axes.z * size.z * 0.5
	for side in range(-1, 2, 2):
		var p := center + x * side
		quad(p-y-z*side, p+y-z*side, p+y+z*side, p-y+z*side, color)
		p = center + y * side
		quad(p-z-x*side, p+z-x*side, p+z+x*side, p-z+x*side, color)
		p = center + z * side
		quad(p-x-y*side, p+x-y*side, p+x+y*side, p-x+y*side, color)


# Tapered cylinders, including wheel rims, suspension rods and tree crowns.
func tube(a: Vector3, b: Vector3, r1: float, r2: float, color: Color, sides := 8) -> void:
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	var last := u
	for i in range(1, sides + 1):
		var angle := TAU * i / sides
		var next := u * cos(angle) + v * sin(angle)
		triangle(a, a + next*r1, a + last*r1, color)
		triangle(a + last*r1, a + next*r1, b + next*r2, color)
		if r2 > 0:
			triangle(a + last*r1, b + next*r2, b + last*r2, color)
			triangle(b, b + last*r2, b + next*r2, color)
		last = next


func mesh(material: Material = StandardMaterial3D.new()) -> ArrayMesh:
	if material is StandardMaterial3D:
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
	surface.set_material(material)
	return surface.commit()


func bake(parent: Node3D, title: String, material: Material = StandardMaterial3D.new()) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = mesh(material)
	if title == "GrassAndAsphalt" or title == "Horizon":
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part, true)
	return part
