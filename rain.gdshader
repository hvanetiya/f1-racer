shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform float fall;
uniform float velocity;
uniform float travel;

void vertex() {
	float phase = fract(float(INSTANCE_ID) * 0.61803);
	float drop = fall * (9.0 + phase * 3.0);
	float z = MODELVIEW_MATRIX[3].z;
	float y = MODELVIEW_MATRIX[3].y;
	VERTEX.x += VERTEX.y * 0.11;
	VERTEX.z += mod(z + travel + 25.0, 24.0) - 25.0 - z - VERTEX.y * velocity * 0.021;
	VERTEX.y += mod(y - drop + 7.0, 15.0) - 7.0 - y;
}

void fragment() {
	ALBEDO = vec3(0.75, 0.84, 0.97);
	ALPHA = 0.35 * (1.0 - abs(UV.y * 2.0 - 1.0)) * smoothstep(1.0, 4.0, -VERTEX.z);
}
