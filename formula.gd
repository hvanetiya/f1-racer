extends Node3D

const Geometry = preload("res://geometry.gd")
# Half-track to wheel centres. With tyres and hubs the car spans 2.0 m.
const FRONT_TRACK_HALF := 0.820
const REAR_TRACK_HALF := 0.780
const CARBON := Color("#232831")
const EDGE := Color("#404853")
const BLACK := Color("#0b0f16")
const SATIN := Color("#333945")
const STEEL := Color("#a4afbb")
const ICE := Color("#e3f7ff")
const AMBER := Color("#ffaf30")
const PAINT := [Color("#ff6020"), Color("#16dbc2"), Color("#ffe32e"),
	Color("#54a4ff"), Color("#eb325c"), Color("#b283ff"), Color("#eef4ff"), Color("#9cfa32"), Color("#142957")]

# All six cars use the same generated parts. The wheel meshes are cached per compound.
static var _carbon: ArrayMesh
static var _paint: ArrayMesh
static var _lights: ArrayMesh
const Weekend = preload("res://weekend.gd")
static var _compounds := {}
static var _shadow: PlaneMesh
var chassis := Node3D.new()
var wheels: Array[MeshInstance3D] = []
var _paint_finish := StandardMaterial3D.new()
var _leds := StandardMaterial3D.new()
var _braking := false


func build(front: float, rear: float, radius: float, livery := 0) -> void:
	if not _carbon:
		_generate(front, rear, radius)
	chassis.scale.x = 0.94
	chassis.name = "Chassis"
	add_child(chassis)
	_part(_carbon, "Carbon", chassis)
	var paint := _paint_finish
	paint.albedo_color = PAINT[livery]
	paint.roughness = 0.23
	paint.clearcoat_enabled = true
	paint.clearcoat = 0.6
	paint.clearcoat_roughness = 0.19
	paint.metallic = 0.32
	_part(_paint, "Livery", chassis).material_override = paint
	_leds.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_leds.albedo_color = Color("#db1228")
	_part(_lights, "TailLights", chassis).material_override = _leds
	var shade := _part(_shadow, "ContactShadow")
	shade.position = Vector3(0, 0.019, -0.14)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for s in [-1, 1]:
		for axle in 2:
			var wheel := _part(_compounds[1][axle], "Wheel%d" % wheels.size())
			wheel.position = Vector3((FRONT_TRACK_HALF if axle == 0 else REAR_TRACK_HALF) * s, radius, -front if axle == 0 else rear)
			wheels.append(wheel)
	animate(0, 0)


func set_paint(index: int) -> void:
	_paint_finish.albedo_color = PAINT[index]


func set_compound(index: int) -> void:
	if not _compounds.has(index):
		_build_tyres(wheels[0].position.y, index)
	for i in wheels.size():
		wheels[i].mesh = _compounds[index][i % 2]


func _build_tyres(radius: float, index: int) -> void:
	var ring: Color = Weekend.RINGS[index]
	_compounds[index] = [_wheel(radius, 0.166, ring), _wheel(radius, 0.205, ring)]


func _part(mesh: Mesh, title: String, parent: Node = self) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = mesh
	parent.add_child(part)
	return part


func _generate(front: float, rear: float, radius: float) -> void:
	var g := Geometry.new()
	var trim := Geometry.new()
	var lights := Geometry.new()
	g.project_faces = true
	_monocoque(g,trim)
	_front_wing(g,trim)
	_loft(trim, [[0.16, 0.47, 0.93, 0.13], [0.32, 0.39, 1.075, 0.195],
		[0.62, 0.35, 1.01, 0.19], [1.12, 0.29, 0.77, 0.17],
		[1.7, 0.29, 0.57, 0.124], [1.99, 0.31, 0.50, 0.105]], SATIN)
	_loft(trim, [[0.20, 0.84, 1.07, 0.139], [0.44, 0.91, 1.10, 0.127],
		[0.94, 0.81, 0.88, 0.066], [1.58, 0.59, 0.625, 0.036]], Color.WHITE)
	_loft(g, [[0.184, 0.888, 1.039, 0.11], [0.27, 0.888, 1.039, 0.11]], BLACK)
	# Camera pod and a slim blade running down the engine cover.
	g.box(Vector3(0, 1.109, 0.422), Vector3(0.046, 0.109, 0.092), BLACK)
	trim.box(Vector3(0, 1.169, 0.422), Vector3(0.233, 0.047, 0.095), Color.WHITE)
	g.box(Vector3(0, 1.171, 0.474), Vector3(0.126, 0.035, 0.014), CARBON)
	for side in [-1, 1]:
		var x: float = 0.009 * side
		var a := Vector3(x, 1.04, 0.57)
		var b := Vector3(x, 0.888, 1.47)
		var c := Vector3(x, 0.59, 1.56)
		var d := Vector3(x, 0.869, 0.57)
		if side > 0:
			trim.quad(a, b, c, d, EDGE)
		else:
			trim.quad(d, c, b, a, EDGE)
	g.tube(Vector3(0, 1.04, 0.57), Vector3(0, 0.888, 1.47), 0.016, 0.011, AMBER)
	# Helmet, wraparound visor, cockpit padding and curved halo.
	_loft(g, [[-0.54, 0.53, 0.63, 0.12], [-0.33, 0.52, 0.64, 0.26],
		[0.12, 0.50, 0.67, 0.25]], BLACK)
	_loft(g, [[-0.29, 0.64, 0.8, 0.08], [-0.20, 0.59, 0.897, 0.146],
		[-0.065, 0.57, 0.91, 0.158], [0.058, 0.63, 0.84, 0.085]], AMBER)
	_loft(g, [[-0.307, 0.725, 0.793, 0.102], [-0.19, 0.70, 0.815, 0.158],
		[-0.105, 0.724, 0.79, 0.16]], Color("#146396"))
	g.tube(Vector3(0, 0.60, -0.64), Vector3(0, 0.864, -0.52), 0.035, 0.022, BLACK)
	for side in [-1, 1]:
		var x := float(side)
		var last := Vector3(0, 0.864, -0.52)
		for i in range(1, 9):
			var t := i * PI / 12.0
			var next := Vector3(x * 0.304 * sin(t), 0.864 - 0.08 * pow(i / 8.0, 4), -0.105 - 0.415 * cos(t))
			g.tube(last, next, 0.026, 0.026, CARBON)
			last = next
		g.tube(last, Vector3(x * 0.23, 0.61, 0.24), 0.03, 0.055, CARBON)
		g.tube(Vector3(x * 0.25, 0.54, -0.59), Vector3(x * 0.59, 0.64, -0.54), 0.019, 0.016, CARBON)
		_loft(trim, [[-0.61, 0.62, 0.66, 0.052], [-0.526, 0.593, 0.68, 0.11]], Color.WHITE, x * 0.585)
		g.box(Vector3(x * 0.585, 0.636, -0.521), Vector3(0.145, 0.046, 0.012), STEEL)
		_sidepod(g,trim,x)
		g.tube(Vector3(x*0.115,0.525,1.8),Vector3(x*0.55,0.25,2.0),0.024,0.017,STEEL)
		g.tube(Vector3(x*0.11,0.275,2.04),Vector3(x*0.28,0.73,2.08),0.024,0.016,EDGE)
		lights.box(Vector3(x*0.73,0.831,2.35),Vector3(0.046,0.29,0.015),Color.WHITE)
		# The front wishbones mount to the raised keel, the rear to the gearbox.
		for z in [-front,rear]:
			var high := 0.396 if z<0 else 0.357
			var low := 0.318 if z<0 else 0.206
			for arm in [-0.33,0.33]:
				g.tube(Vector3(0.092*x,high,z+arm),Vector3(0.736*x,0.447,z),0.024,0.018,CARBON)
				g.tube(Vector3(0.083*x,low,z+arm),Vector3(0.736*x,0.235,z),0.022,0.016,BLACK)
			g.tube(Vector3(0.125*x,high+0.043,z),Vector3(0.732*x,0.228,z),0.017,0.013,EDGE)
		# Carbon wheel deflectors arch above the inboard tyre shoulders.
		var hub := Vector3(0.656*x,radius,-front)
		g.tube(hub,hub+Vector3(0,0.373,0),0.022,0.012,BLACK)
		for i in range(-5,5):
			var a := hub+Vector3.UP.rotated(Vector3.RIGHT,i*0.135)*0.392
			var b := hub+Vector3.UP.rotated(Vector3.RIGHT,(i+1)*0.135)*0.392
			var lip := Vector3(0.074*x,0,0)
			if side>0:
				g.quad(a,b,b+lip,a+lip,CARBON)
			else:
				g.quad(a,a+lip,b+lip,b,CARBON)
			g.tube(a,b,0.011,0.011,EDGE,6)
		# Rear wing pylons, upper light strips, wing fences and diffuser vanes.
		g.tube(Vector3(0.14*x, 0.27, 1.76), Vector3(0.14*x, 0.83, 2.13), 0.042, 0.028, BLACK)
		var fence := []
		for row in [[1.788,0.76,0.83],[1.82,0.715,0.92],[1.91,0.643,1.006],
				[2.06,0.592,1.045],[2.247,0.582,1.071],[2.34,0.638,1.047]]:
			var ring := PackedVector3Array()
			for i in 12:
				var v := Vector2.from_angle(TAU*i/12)
				ring.append(Vector3(0.73*x+0.022*signf(v.x)*sqrt(absf(v.x)),lerpf(row[1],row[2],v.y*0.5+0.5),row[0]))
			fence.append(ring)
		_shell(trim,fence,Color.WHITE)
		for i in range(1,fence.size()):
			g.tube(fence[i-1][3],fence[i][3],0.009,0.009,AMBER,6)
		for led in 4:
			g.box(Vector3(x*0.73,0.73+led*0.067,2.361),Vector3(0.048,0.011,0.009),BLACK)
		# Carbon endplate slots, half-shafts and lower rear suspension.
		for slot in 3:
			g.box(Vector3(x * 0.733, 0.92 + slot * 0.033, 2.335), Vector3(0.042, 0.014, 0.028), BLACK)
		g.tube(Vector3(x * 0.108, 0.348, rear), Vector3(x * 0.649, 0.34, rear), 0.038, 0.031, STEEL)
		g.tube(Vector3(x * 0.142, 0.324, 2.07), Vector3(x * 0.629, 0.305, rear), 0.039, 0.018, BLACK)
		g.box(Vector3(x * 0.545, 0.204, 2.019), Vector3(0.088, 0.019, 0.46), SATIN, Basis(Vector3.RIGHT, -0.22))
		trim.box(Vector3(x * 0.492, 0.212, 2.182), Vector3(0.245, 0.014, 0.021), Color.WHITE)
		for j in 4:
			g.box(Vector3(x*(0.17+j*0.132), 0.143, 1.96), Vector3(0.018, 0.187, 0.60), EDGE)
	_wing(g, trim, 0.73, 2.014, 0.705, 0.37, 0.087)
	_flap(g, trim)
	_wing(g, trim, 0.685, 1.975, 0.431, 0.243, 0.045)
	g.box(Vector3(0, 0.94, 2.13), Vector3(0.076, 0.073, 0.24), EDGE)
	g.box(Vector3(0, 0.173, 1.88), Vector3(1.28, 0.052, 0.76), BLACK, Basis(Vector3.RIGHT, -0.16))
	g.tube(Vector3(0, 0.46, 1.65), Vector3(0, 0.48, 2.16), 0.101, 0.084, STEEL, 16)
	g.tube(Vector3(0, 0.48, 2.16), Vector3(0, 0.48, 2.17), 0.071, 0.071, BLACK, 16)
	g.tube(Vector3(0, 0.48, 2.17), Vector3(0, 0.48, 2.198), 0.083, 0.082, Color("#ab794b"), 24)
	g.tube(Vector3(0, 0.48, 2.198), Vector3(0, 0.48, 2.202), 0.071, 0.071, Color("#030407"), 24)
	g.box(Vector3(0, 0.302, 2.19), Vector3(0.168, 0.201, 0.085), BLACK)
	for i in 4:
		lights.box(Vector3(0, 0.239 + i*0.042, 2.237), Vector3(0.122, 0.029, 0.012), Color.WHITE)
	var finish := StandardMaterial3D.new()
	finish.albedo_texture = _weave()
	finish.uv1_scale = Vector3(13, 13, 1)
	finish.metallic = 0.38
	finish.metallic_specular = 0.34
	finish.roughness = 0.29
	_carbon = g.mesh(finish)
	_paint = trim.mesh()
	_lights = lights.mesh()
	_build_tyres(radius, 1)
	_shadow = _contact_patch(front, rear)


# Stitch counterclockwise XY sections along Z. Share normals around the
# perimeter and along the taper, keeping the intake and tail caps sharp.
func _shell(part: Geometry, sections: Array, ink: Color, close_front := true) -> void:
	var normals := []
	var n: int = sections[0].size()
	for j in sections.size():
		var ring: PackedVector3Array = sections[j]
		var ns := PackedVector3Array()
		for i in n:
			var across := ring[(i+1)%n]-ring[i-1]
			var along: Vector3 = sections[mini(j+1,sections.size()-1)][i]-sections[maxi(0,j-1)][i]
			ns.append(across.cross(along).normalized())
		normals.append(ns)
		if j == 0 or j == sections.size()-1:
			var centre := Vector3.ZERO
			for point in ring:
				centre += point/n
			for i in n:
				if j:
					part.triangle(centre,ring[i-1],ring[i],ink)
				elif close_front:
					part.triangle(centre,ring[i],ring[i-1],ink)
		if not j:
			continue
		for i in n:
			for k in [0,2,1,0,3,2]:
				var row := j-1 if k<2 else j
				var col := i-1 if k in [0,3] else i
				var v: Vector3 = sections[row][col]
				part.surface.set_color(ink)
				part.surface.set_normal(normals[row][col])
				part.surface.set_uv(Vector2(v.z,v.x+v.y))
				part.surface.add_vertex(v)


func _monocoque(g: Geometry, trim: Geometry) -> void:
	var sections := []
	# Nose tip, raised keel, front bulkhead, cockpit shoulders and gearbox.
	for row in [[-2.91,0.154,0.193,0.057],[-2.875,0.115,0.225,0.098],
			[-2.78,0.109,0.261,0.121],[-2.55,0.168,0.324,0.131],
			[-2.20,0.246,0.424,0.153],[-1.87,0.29,0.51,0.182],
			[-1.54,0.255,0.563,0.218],[-1.24,0.155,0.591,0.261],
			[-0.96,0.113,0.607,0.302],[-0.59,0.113,0.635,0.342],
			[-0.19,0.113,0.614,0.375],[0.17,0.113,0.66,0.382],
			[0.55,0.113,0.64,0.37],[1.08,0.113,0.51,0.301],
			[1.58,0.142,0.46,0.215],[2.13,0.20,0.42,0.14]]:
		var ring := PackedVector3Array()
		for i in 24:
			var unit := Vector2.from_angle(TAU*i/24)
			var y := signf(unit.y)*pow(absf(unit.y),0.65)
			var x := signf(unit.x)*pow(absf(unit.x),0.58)*(0.90+0.1*y)
			ring.append(Vector3(x*row[3],lerpf(row[1],row[2],0.5+0.5*y),row[0]))
		sections.append(ring)
	_shell(trim,sections,Color.WHITE)
	# Thin raised floor with a swept leading edge and tapered diffuser throat.
	for side in [-1.0,1.0]:
		var last := Vector3.ZERO
		for row in [[-1.27,0.22],[-1.06,0.57],[-0.86,0.91],[-0.5,0.93],
				[0.22,0.892],[0.80,0.875],[1.18,0.865],[1.34,0.534],[1.72,0.50]]:
			var edge := Vector3(row[1]*side,0.125,row[0])
			if last != Vector3.ZERO:
				var a := Vector3(0,last.y,last.z)
				var b := Vector3(0,edge.y,edge.z)
				var down := Vector3.DOWN*0.043
				if side>0:
					g.quad(a,b,edge,last,CARBON)
					g.quad(last,edge,edge+down,last+down,EDGE)
					g.quad(last+down,edge+down,b+down,a+down,BLACK)
				else:
					g.quad(a,last,edge,b,CARBON)
					g.quad(last,last+down,edge+down,edge,EDGE)
					g.quad(a+down,b+down,edge+down,last+down,BLACK)
				g.tube(last,edge,0.012,0.012,SATIN,6)
			last = edge
		for i in 3:
			var root := Vector3(side*(0.48+0.135*i),0.125,-1.0+0.08*i)
			var upper := root+Vector3(0.065*side,0.131,0.26)
			var back := root+Vector3(0.123*side,0,0.52)
			var mid := upper+Vector3(0.042*side,-0.045,0.151)
			g.quad(root,upper,mid,back,CARBON)
			g.quad(back,mid,upper,root,CARBON)
			g.tube(root,upper,0.008,0.009,EDGE,6)
			g.tube(upper,mid,0.009,0.005,EDGE,6)
		# Wrap the cockpit rim around the helmet rather than crossing the visor.
		g.tube(Vector3(0.22*side,0.61,-0.58),Vector3(0.292*side,0.656,-0.26),0.021,0.033,BLACK)
		g.tube(Vector3(0.292*side,0.656,-0.26),Vector3(0.256*side,0.71,0.16),0.033,0.051,BLACK)


func _sidepod(g: Geometry, trim: Geometry, side: float) -> void:
	# Broad shoulder above a deep undercut. The shell narrows behind the radiators.
	var profile := [Vector2(1,0.69),Vector2(0.994,0.85),Vector2(0.94,0.96),
		Vector2(0.80,1),Vector2(0.49,0.96),Vector2(0.21,0.98),Vector2(0,0.88),
		Vector2(0,0.04),Vector2(0.32,0),Vector2(0.49,0.05),Vector2(0.59,0.25),
		Vector2(0.76,0.44),Vector2(0.94,0.55)]
	var sections := []
	for row in [[-0.636,0.773,0.37,0.562],[-0.57,0.825,0.291,0.601],
			[-0.43,0.875,0.187,0.616],[-0.15,0.89,0.13,0.605],
			[0.16,0.844,0.12,0.547],[0.50,0.751,0.12,0.424],
			[0.83,0.606,0.12,0.307],[1.13,0.48,0.12,0.232],[1.41,0.369,0.12,0.188]]:
		var ring := PackedVector3Array()
		for pt in profile:
			ring.append(Vector3(side*lerpf(0.212,row[1],pt.x),lerpf(row[2],row[3],pt.y),row[0]))
		if side<0:
			ring.reverse()
		sections.append(ring)
	_shell(trim,sections,Color.WHITE,false)
	var rim: PackedVector3Array = sections[0]
	var centre := Vector3(side*0.51,0.494,-0.636)
	for i in rim.size():
		var a := rim[i-1]
		var b := rim[i]
		var c := b.lerp(centre,0.21)
		var d := a.lerp(centre,0.21)
		var back := Vector3.BACK*0.089
		trim.quad(b,a,d,c,Color.WHITE)
		g.quad(c,d,d+back,c+back,SATIN)
		g.triangle(centre+back,c+back,d+back,BLACK)
	for i in 7:
		var z := -0.37+0.075*i
		var y := 0.606-0.03*maxf(z+0.37,0)-0.16*maxf(z+0.15,0)
		g.box(Vector3(0.471*side,y,z),Vector3(0.181,0.012,0.036),BLACK,Basis(Vector3.RIGHT,0.22))
	# A narrow outboard lip following the shoulder back to the rear axle.
	var idx := 2 if side>0 else profile.size()-3
	for j in range(1,sections.size()):
		g.tube(sections[j-1][idx],sections[j][idx],0.009,0.009,ICE,6)


func _front_wing(g: Geometry, trim: Geometry) -> void:
	# Different chord, camber and incidence for the main plane and slotted flaps.
	for blade in 4:
		var last := PackedVector3Array()
		for i in range(-20,21):
			var u := absf(i/20.0)
			var shoulder := sin(PI*pow(u,1.26))
			var tip := smoothstep(0.78,1.0,u)
			var chord: float = [0.214,0.137,0.117,0.102][blade]*(1.0-0.20*tip)
			var rise: float = [0.042,0.058,0.062,0.066][blade]*(0.68+0.40*shoulder-0.27*tip)
			var z: float = [-2.961,-2.768,-2.65,-2.548][blade]+0.134*u*u-0.076*tip
			var y := 0.089+0.039*shoulder+0.039*tip+blade*(0.046+0.021*shoulder-0.013*tip)
			var ring := PackedVector3Array()
			for p in [Vector2(0,0),Vector2(0.05,0.26),Vector2(0.24,0.42),
					Vector2(0.75,0.79),Vector2(1,1),Vector2(1,0.84),
					Vector2(0.70,0.52),Vector2(0.24,-0.05),Vector2(0.04,-0.13)]:
				ring.append(Vector3(i*0.052,y+p.y*rise,z+p.x*chord))
			if i>-20:
				for j in ring.size():
					var part := trim if blade==3 or (blade==0 and j==1) else g
					part.quad(last[j-1],last[j],ring[j],ring[j-1],SATIN if j in [1,4] else CARBON)
				if blade==3:
					g.tube(last[4],ring[4],0.006,0.006,AMBER,6)
			last = ring
	for side in [-1.0,1.0]:
		# Sculpted endplates with rounded leading shoulders and a rolled foot.
		var sections := []
		for row in [[-2.915,0.109,0.137],[-2.888,0.081,0.195],[-2.808,0.073,0.273],
				[-2.693,0.072,0.332],[-2.548,0.066,0.35],[-2.409,0.064,0.306],
				[-2.38,0.066,0.247]]:
			var ring := PackedVector3Array()
			for pt in [Vector2(0.013,0),Vector2(0.016,0.1),Vector2(0.012,0.86),
					Vector2(0.006,1),Vector2(-0.008,1),Vector2(-0.016,0.87),
					Vector2(-0.02,0.17),Vector2(-0.067,0.055),Vector2(-0.072,0)]:
				ring.append(Vector3((1.04+pt.x)*side,lerpf(row[1],row[2],pt.y),row[0]))
			if side<0:
				ring.reverse()
			sections.append(ring)
		_shell(g,sections,CARBON)
		var idx := 3 if side>0 else 5
		for i in range(1,sections.size()):
			trim.tube(sections[i-1][idx],sections[i][idx],0.011,0.011,Color.WHITE,6)
		for at in [0.42,0.78]:
			var base := Vector3(side*at,0.147,-2.75+0.1*at)
			g.tube(base,base+Vector3(0,0.173,0.24),0.009,0.009,STEEL,6)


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



# Rounded cross sections. Each row is longitudinal position, bottom, top, half width.
func _loft(g: Geometry, rows: Array, color: Color, x := 0.0) -> void:
	const SIDES := 16
	var last := PackedVector3Array()
	var normals := PackedVector3Array()
	for j in rows.size():
		var row: Array = rows[j]
		var mid: float = (row[1] + row[2]) * 0.5
		var h: float = (row[2] - row[1]) * 0.5
		var centre := Vector3(x, mid, row[0])
		var ring := PackedVector3Array()
		var ns := PackedVector3Array()
		# Include the longitudinal taper in the normal so highlights follow
		# the bodywork over the shoulders and down to the exhaust.
		var prev: Array = rows[maxi(0, j - 1)]
		var following: Array = rows[mini(rows.size() - 1, j + 1)]
		var dz: float = following[0] - prev[0]
		for i in SIDES:
			var cs := Vector2.from_angle(TAU * i / SIDES)
			ring.append(centre + Vector3(cs.x * row[3], cs.y * h, 0))
			var dx: float = cs.x * (following[3] - prev[3])
			var dy: float = lerpf(following[1] - prev[1], following[2] - prev[2], cs.y * 0.5 + 0.5)
			var slope: float = (dx * cs.x / row[3] + dy * cs.y / h) / dz
			ns.append(Vector3(cs.x / row[3], cs.y / h, -slope).normalized())
		for i in SIDES:
			if j == 0:
				g.triangle(centre, ring[i], ring[i-1], color)
				continue
			if j == rows.size()-1:
				g.triangle(centre, ring[i-1], ring[i], color)
			for index in [0, 2, 1, 0, 3, 2]:
				var k := i - 1 if index in [0, 3] else i
				var p := last[k] if index < 2 else ring[k]
				g.surface.set_normal(normals[k] if index < 2 else ns[k])
				g.surface.set_color(color)
				g.surface.set_uv(Vector2(p.z, p.y + p.x))
				g.surface.add_vertex(p)
		last = ring
		normals = ns


# Swept airfoil with a dropped centre and a narrow painted trailing edge.
func _wing(g: Geometry, trim: Geometry, width: float, z: float, height: float, chord: float, bow: float) -> void:
	var last := PackedVector3Array()
	for i in range(-10, 11):
		var t := i * 0.1
		var rise := bow * t * t
		var p := Vector3(t * width, height + rise, z + absf(t) * 0.047)
		var ring := PackedVector3Array()
		for section in [Vector2(-0.5, 0), Vector2(-0.26, 0.11), Vector2(0.4, 0.34),
				Vector2(0.5, 0.4), Vector2(0.5, 0.29), Vector2(-0.26, -0.08)]:
			ring.append(p + Vector3(0, section.y, section.x) * chord)
		if not last.is_empty():
			for j in ring.size():
				var part := trim if j == 3 or (j == 2 and absf(t - 0.05) > 0.78) else g
				part.quad(last[j-1], last[j], ring[j], ring[j-1], EDGE if j == 4 else CARBON)
		last = ring


# Adjustable top flap with a rolled upper lip and inlaid diagonal flashes.
func _flap(g: Geometry, trim: Geometry) -> void:
	var last := PackedVector3Array()
	for i in range(-10, 11):
		var x := 0.073 * i
		var bow := 0.157 * x * x
		var ring := PackedVector3Array()
		for p in [Vector2(2.016, 0.809), Vector2(2.16, 0.934), Vector2(2.231, 0.986),
				Vector2(2.258, 0.969), Vector2(2.267, 0.831), Vector2(2.20, 0.811)]:
			ring.append(Vector3(x, p.y + bow, p.x))
		if not last.is_empty():
			for j in ring.size():
				var part := trim if j in [3,4] else g
				part.quad(last[j-1], last[j], ring[j], ring[j-1], CARBON)
		last = ring
	# Inlaid race stripes and a geometric FS monogram on the curved flap.
	for side in [-1.0,1.0]:
		for i in 3:
			var x: float = side*(0.34+i*0.102)
			_mark(g,x,0.836,0.065,0.126,ICE if i==0 else AMBER)
	for bar in [[-0.18,0.841,0.037,0.119],[-0.18,0.93,0.145,0.03],[-0.18,0.886,0.114,0.027]]:
		_mark(g,bar[0],bar[1],bar[2],bar[3],ICE)
	for bar in [[0.0,0.931,0.146,0.029],[0.0,0.89,0.034,0.06],[0.0,0.886,0.14,0.028],
			[0.108,0.841,0.032,0.056],[0.0,0.841,0.14,0.029]]:
		_mark(g,bar[0],bar[1],bar[2],bar[3],AMBER)


func _mark(g: Geometry,x: float,y: float,w: float,h: float,ink: Color) -> void:
	var a := Vector3(x+0.35*(y-0.84),y+x*x*0.157,2.274-0.065*(y-0.84))
	var across := Vector3(w,(2*x+w)*w*0.157,0)
	var up := Vector3(h*0.35,h*(1.0+x*0.11),-0.065*h)
	g.quad(a,a+across,a+across+up,a+up,ink)


# Continuous rounded tyre shoulders and recessed wheel covers, with a
# contrasting sidewall ring and index marks so rotation is visible.
func _wheel(r: float, width: float, stripe: Color) -> ArrayMesh:
	var g := Geometry.new()
	var rubber := Color("#292b30")
	var last := PackedVector3Array()
	var bands := [
		[-width, 0.68, BLACK], [-width, 0.93, rubber], [-width + 0.016, 0.986, SATIN],
		[-width + 0.036, 0.997, rubber], [-width + 0.061, 0.999, Color("#313138")],
		[0.0, 1.00, rubber], [width - 0.061, 0.999, rubber], [width - 0.036, 0.997, Color("#303037")],
		[width - 0.016, 0.986, rubber], [width, 0.93, SATIN],
		[width + 0.004, 0.87, rubber], [width + 0.005, 0.846, stripe],
		[width, 0.72, BLACK], [width, 0.69, STEEL], [width - 0.016, 0.64, BLACK]]
	for band in bands:
		var ring := PackedVector3Array()
		for j in 32:
			ring.append(Vector3.RIGHT * band[0] + Vector3.UP.rotated(Vector3.RIGHT, TAU * j / 32) * r * band[1])
		if not last.is_empty():
			for j in 32:
				# Smooth normals around the tyre while retaining the sidewall profile.
				var section := Vector2(band[0] - last[0].x, ring[0].y - last[0].y)
				var normal := Vector3(-section.y, section.x, 0).normalized()
				g.surface.set_color(band[2])
				for index in [0, 2, 1, 0, 3, 2]:
					var k := j - 1 if index in [0, 3] else j
					g.surface.set_normal(normal.rotated(Vector3.RIGHT, k * TAU / 32))
					var p := last[k] if index < 2 else ring[k]
					g.surface.set_uv(Vector2(p.x / (2.0 * width) + 0.5, k / 32.0))
					g.surface.add_vertex(p)
		last = ring
	g.tube(Vector3.LEFT * width, Vector3.RIGHT * (width-0.016), r*0.69, r*0.65, BLACK, 32)
	for i in 12:
		var axes := Basis(Vector3.RIGHT, TAU * i / 12)
		g.box(axes * Vector3(width-0.008, 0.137, 0.025), Vector3(0.014, 0.15, 0.025), EDGE, axes)
		if i % 4 == 0:
			g.box(axes * Vector3(width+0.006, r*0.78, 0), Vector3(0.004, 0.018, 0.074), Color("#f4e4ae"), axes)
	g.tube(Vector3.RIGHT * (width-0.018), Vector3.RIGHT * (width+0.007), 0.076, 0.058, STEEL, 12)
	g.tube(Vector3.RIGHT * width, Vector3.RIGHT * (width+0.014), 0.042, 0.036, BLACK, 8)
	var material := StandardMaterial3D.new()
	# Fine, circumferential wear follows the rotating tread. Use mipmaps
	# and low contrast to avoid flickering at racing speeds.
	var rubber_map := Image.create(64, 128, false, Image.FORMAT_RGB8)
	var random := RandomNumberGenerator.new()
	random.seed = 67
	for x in 64:
		var band := random.randf_range(0.82, 0.96)
		for y in 128:
			var scuff := 0.045 * sin(TAU * y / 32.0 + 0.03 * x)
			var value := band + scuff + random.randf_range(-0.045, 0.045)
			rubber_map.set_pixel(x, y, Color(value, value, value))
	rubber_map.generate_mipmaps()
	material.albedo_texture = ImageTexture.create_from_image(rubber_map)
	material.roughness = 0.55
	return g.mesh(material)


# Bake the diffuse underfloor shadow and four dark tyre contact patches
# together. The wheels and shadow stay on the road while the body moves.
func _contact_patch(front: float, rear: float) -> PlaneMesh:
	var size := Vector2(3.1, 6.65)
	var image := Image.create(64, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 64:
			var p := (Vector2(x+0.5, y+0.5) / Vector2(64, 128) - Vector2(0.5, 0.5)) * size
			var z := p.y - 0.14
			var body := (p / Vector2(1.41, 3.26)).length()
			var wheel := Vector2(absf(p.x) - (FRONT_TRACK_HALF if z < 0 else REAR_TRACK_HALF), z + front if z < 0 else z - rear)
			var contact := (wheel / Vector2(0.43, 0.60)).length()
			var shade := 0.80 * (1.0 - smoothstep(0.36, 1.0, body))
			shade = maxf(shade, 0.97 * (1.0 - smoothstep(0.24, 1.0, contact)))
			image.set_pixel(x, y, Color(0, 0, 0, shade))
	image.generate_mipmaps()
	var tex := ImageTexture.create_from_image(image)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var plane := PlaneMesh.new()
	plane.size = size
	plane.material = mat
	return plane


func animate(steer: float, spin: float, braking := false, load_g := Vector2.ZERO, speed := 0.0) -> void:
	# A stiff suspension with short travel. Positive pitch lifts the nose.
	chassis.rotation.x = clampf(load_g.x * 0.00065, -0.019, 0.012)
	chassis.rotation.z = clampf(load_g.y * 0.00073, -0.025, 0.025)
	chassis.position.y = -0.018 * smoothstep(8.0, 91.0, speed)
	if braking != _braking:
		_braking = braking
		_leds.albedo_color = Color("#ff3028") if braking else Color("#db1228")
	for i in wheels.size():
		var yaw := 0.0
		# The inner front tyre follows a smaller radius than the outer one.
		if i % 2 == 0:
			var wheelbase := wheels[1].position.z - wheels[0].position.z
			yaw = -atan2(wheelbase * sin(steer), wheelbase * cos(steer) - wheels[i].position.x * sin(steer))
		var roll := Basis(Vector3.RIGHT, spin)
		wheels[i].basis = Basis(Vector3.UP, yaw) * roll * Basis(Vector3.UP, PI if i < 2 else 0.0)
