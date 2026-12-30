extends RefCounted

const Geo = preload("res://geometry.gd")
const Route = preload("res://monza_route.gd")
const WHITE := Color("#fff4d9")
const RED := Color("#e84623")
const STONE := Color("#89725c")


func build(parent: Node3D, route: Route, high: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 119
	var bay := Geo.new()
	bay.quad(Vector3(-4000,-19,4000),Vector3(4000,-19,4000),
		Vector3(4000,-19,-4000),Vector3(-4000,-19,-4000),Color("#228398"))
	bay.bake(parent,"Bay")
	for start in range(0,route.count,48):
		var g := Geo.new()
		var trees: Array[Transform3D] = []
		for i in range(start,mini(start+48,route.count)):
			var axes := route.axes(i)
			_strip(g,route,i,-7.5,7.5,Color("#474852"))
			for side in [-1,1]:
				_strip(g,route,i,side*7.5,side*7.72,WHITE)
				_strip(g,route,i,side*7.72,side*9.85,Color("#486361"))
				_strip(g,route,i,side*9.85,side*10.2,STONE)
				var a := route.at(i,side*10)
				var b := route.at(i+1,side*10)
				var mid := (a+b)/2
				var basis := Basis.looking_at(b-a)
				g.box(mid+Vector3.UP*0.42,Vector3(0.34,1,3.2),RED if (i/4)%2 else WHITE,basis)
				g.box(mid+Vector3.UP,Vector3(0.18,0.14,3.2),Color("#4a5259"),basis)
				if i%5 == 0:
					g.box(route.at(i,side*3.4,0.024),Vector3(0.11,0.025,2.9),WHITE,basis)
				if i%12 == 0:
					g.box(mid+Vector3.UP*1.38,Vector3(0.13,1.3,0.16),WHITE,axes)
					g.box(mid+Vector3.UP*1.99,Vector3(0.18,0.26,0.18),RED,axes)
				# The cliff alternates with open bridge spans over the bay.
				if i%6 == 0 and ((i/145)%3 == 0 or (side == 1 and (i/180)%3 != 1)):
					var h := rng.randf_range(6,32)
					var base := route.at(i,side*37)
					base.y = route.altitude[i]
					var shelf := base + Vector3.UP*(h-9)
					g.tube(base-Vector3.UP*95,shelf,31,18,STONE.darkened(0.16),9)
					g.tube(shelf,shelf+Vector3.UP*1.6,18.1,17.7,STONE.lightened(0.13),9)
					g.tube(shelf+Vector3.UP*1.6,base+Vector3.UP*h,17.7,13,STONE,9)
					g.tube(base+Vector3.UP*h,base+Vector3.UP*(h+1),13.2,12,Color("#749543"),8)
					for j in (5 if high else 2):
						var root := base+Vector3.UP*(h+1)+axes.z*rng.randf_range(-7,7)+axes.x*rng.randf_range(-7,7)
						var scale := rng.randf_range(0.62,1.28)
						trees.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*scale),root))
				if i%10 == 0 and absf(route.banking[i])>0.20 and side*route.banking[i]<0:
					var arrow := mid+Vector3.UP*2.1
					g.box(arrow,Vector3(2.3,1.6,0.12),Color("#142237"),axes)
					for j in [-1,1]:
						g.box(arrow+axes*Vector3(0,j*0.32,0.09),Vector3(1.2,0.29,0.08),Color("#ffbf22"),axes*Basis(Vector3.BACK,side*j*0.62))
			if i%16 == 0:
				g.box(route.at(i,0,-47),Vector3(8,89,3),STONE,axes)
				g.box(route.at(i,0,-3.2),Vector3(12,1.6,4),STONE,axes)
		g.bake(parent,"Ridge")
		if not trees.is_empty():
			var grove := MultiMeshInstance3D.new()
			var mesh := MultiMesh.new()
			mesh.transform_format = MultiMesh.TRANSFORM_3D
			mesh.mesh = preload("res://foliage.gd").mesh(true)
			mesh.instance_count = trees.size()
			for j in trees.size():
				mesh.set_instance_transform(j,trees[j])
			grove.multimesh = mesh
			parent.add_child(grove)


func _strip(g: Geo,r: Route,i: int,a: float,b: float,color: Color) -> void:
	var l := minf(a,b)
	var h := maxf(a,b)
	g.quad(r.at(i,l),r.at(i,h),r.at(i+1,h),r.at(i+1,l),color)
