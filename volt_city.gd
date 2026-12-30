extends RefCounted

const Geo = preload("res://geometry.gd")
const Route = preload("res://monza_route.gd")
const Goal = preload("res://challenge.gd")
const CYAN := Color("#22faff")
const PINK := Color("#ff327f")
const GOLD := Color("#ffce58")
const DARK := Color("#19192f")


func build(parent: Node3D, route: Route, high: bool) -> void:
	var lights := StandardMaterial3D.new()
	lights.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var rng := RandomNumberGenerator.new()
	rng.seed = 4331
	for start in range(0,route.count,64):
		var solid := Geo.new()
		var lit := Geo.new()
		for i in range(start,mini(start+64,route.count)):
			var axes := route.axes(i)
			var tint := PINK if (i / 96) % 2 else CYAN
			solid.quad(route.at(i,-7.5),route.at(i,7.5),route.at(i+1,7.5),route.at(i+1,-7.5),Color("#414365"))
			for side in [-1,1]:
				var color := tint if side == 1 else (PINK if tint == CYAN else CYAN)
				var a := route.at(i,7.3*side)
				var b := route.at(i+1,7.3*side)
				var axis := Basis.looking_at(b-a)
				var mid := (a+b)*0.5
				solid.box(mid+Vector3.UP*0.55,Vector3(0.36,1.25,3.12),DARK,axis)
				for y in [0.16,1.13]:
					lit.box(mid+Vector3.UP*y,Vector3(0.40,0.095,3.09),color,axis)
				if i%4==0:
					lit.box(route.at(i,side*5.85,0.045),Vector3(0.13,0.03,2.95),color,axis)
				if i%12==0:
					var post := axes * Basis(Vector3.BACK,side*0.36)
					solid.box(route.at(i,side*6.4,3.4),Vector3(0.42,6,0.52),DARK,post)
					lit.box(route.at(i,side*6.4,3.4)+axes.z*0.29,Vector3(0.21,5.9,0.06),color,post)
					if i%192 < 72 and i > 20:
						lit.box(route.at(i,0,6.20),Vector3(10.9,0.18,0.25),color,axes)
				if i%8==0:
					var h := rng.randf_range(10,86)
					var lane: float = side*rng.randf_range(45,135)
					var width := rng.randf_range(11,22)
					solid.box(route.at(i,lane,h/2-30),Vector3(width,h+60,19),DARK.lerp(Color("#53476b"),rng.randf()),axes)
					lit.box(route.at(i,lane,h),Vector3(width+0.5,0.6,19.4),color,axes)
					if high:
						for j in range(2,int(h),4):
							lit.box(route.at(i,lane-side*width/2,j),Vector3(0.18,0.45,14),color.darkened(rng.randf_range(0.12,0.69)),axes)
		solid.bake(parent,"Skyway")
		lit.bake(parent,"LightStrips",lights).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in Goal.LANES.size():
		var index := roundi(Goal.gate_at(i)/route.step)
		var axes := route.axes(index)
		var arch := Geo.new()
		var lane: float = Goal.LANES[i]
		for side in [-1,1]:
			arch.box(route.at(index,lane+side*2.08,1.6),Vector3(0.16,3.2,0.18),GOLD,axes)
			for j in 3:
				arch.box(route.at(index+j-3,lane+side*0.55,0.05),Vector3(1.48,0.05,0.27),GOLD,axes*Basis(Vector3.UP,-side*0.55))
		arch.box(route.at(index,lane,3.2),Vector3(4.32,0.16,0.18),GOLD,axes)
		arch.box(route.at(index,lane,0.05),Vector3(4.32,0.08,0.38),GOLD,axes)
		arch.bake(parent,"Portal",lights).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
