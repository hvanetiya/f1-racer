shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform float strength = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 ray = uv - vec2(0.5, 0.41);
	float amount = smoothstep(0.25, 0.5, abs(ray.x)) * strength;
	// Five symmetric taps, capped at ~6 pixels either side at 1080p.
	vec2 step_uv = ray * (0.006 * amount);
	vec3 sum = texture(scene, uv).rgb * 0.32;
	sum += (texture(scene, uv + step_uv).rgb + texture(scene, uv - step_uv).rgb) * 0.22;
	sum += (texture(scene, uv + step_uv * 2.0).rgb + texture(scene, uv - step_uv * 2.0).rgb) * 0.12;
	COLOR = vec4(sum, 1.0);
}
