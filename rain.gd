extends MultiMeshInstance3D

# Camera-relative 3D drops. One mesh, no screen copy, no per-drop scripts.
var effect := ShaderMaterial.new()
var elapsed := 0.0
var travel := 0.0


func _ready() -> void:
	var streak := QuadMesh.new()
	streak.size = Vector2(0.009, 0.32)
	effect.shader = preload("res://rain.gdshader")
	streak.material = effect
	var drops := MultiMesh.new()
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.mesh = streak
	drops.instance_count = 1500
	var rng := RandomNumberGenerator.new()
	rng.seed = 102
	for i in drops.instance_count:
		var origin := Vector3(rng.randf_range(-15, 15), rng.randf_range(-7, 8), rng.randf_range(-25, -1))
		drops.set_instance_transform(i, Transform3D(Basis.IDENTITY, origin))
	multimesh = drops
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 4


func advance(dt: float, speed: float, detail: int) -> void:
	elapsed += dt
	travel = fmod(travel + speed * dt, 24.0)
	effect.set_shader_parameter("travel", travel)
	effect.set_shader_parameter("fall", elapsed)
	effect.set_shader_parameter("velocity", speed)
	multimesh.visible_instance_count = 1500 if detail >= 3 else 700
