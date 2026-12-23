shader_type sky;

// One small, repeating noise texture supplies the haze, distant ridges and clouds.
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform vec3 horizon : source_color = vec3(0.78, 0.88, 0.99);
uniform vec3 zenith : source_color = vec3(0.10, 0.36, 0.67);
uniform float hills = 0.075;

void sky() {
	vec3 dir = EYEDIR;
	float elevation = max(dir.y, 0.0);
	vec3 air = mix(horizon, zenith, pow(elevation, 0.46));
	float sun = 0.0;
	if (LIGHT0_ENABLED) {
		sun = max(0.0, dot(dir, LIGHT0_DIRECTION));
	}
	vec2 uv = dir.xz / (0.22 + elevation) * vec2(0.31, 0.52);
	float density = texture(weather, uv).r;
	float cloud = smoothstep(0.54, 0.76, density) * smoothstep(0.01, 0.18, elevation);
	air = mix(air, vec3(0.83, 0.88, 0.95) + density * 0.2, cloud * 0.88);
	air += vec3(1.0, 0.86, 0.69) * (0.47 * pow(sun, 18.0) + 2.1 * pow(sun, 540.0));
	float far_peak = hills * (texture(weather, dir.xz * 1.5).r + 0.31);
	float near_peak = hills * (texture(weather, dir.xz * 3.0).r + 0.08);
	air = mix(air, horizon * vec3(0.66, 0.73, 0.81), 1.0 - smoothstep(far_peak, far_peak + 0.002, dir.y));
	air = mix(air, horizon * vec3(0.46, 0.57, 0.63), 1.0 - smoothstep(near_peak, near_peak + 0.002, dir.y));
	COLOR = mix(air, vec3(0.10, 0.12, 0.14), smoothstep(0.0, 0.42, -dir.y));
}
