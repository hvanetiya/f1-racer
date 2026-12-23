shader_type sky;

// One small, repeating noise texture supplies the haze, distant ridges and clouds.
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform vec3 horizon : source_color = vec3(0.78, 0.88, 0.99);
uniform vec3 zenith : source_color = vec3(0.04, 0.24, 0.52);
uniform float overcast = 0.0;
uniform float hills = 0.075;

void sky() {
	vec3 dir = EYEDIR;
	float elevation = max(dir.y, 0.0);
	vec3 air = mix(horizon, zenith, pow(elevation, 0.39));
	float sun = 0.0;
	if (LIGHT0_ENABLED) {
		sun = max(0.0, dot(dir, LIGHT0_DIRECTION));
	}
	vec2 uv = dir.xz / (0.15 + elevation) * vec2(0.16, 0.27);
	float density = texture(weather, uv).r * 0.80 + texture(weather, uv * 3.8).r * 0.20;
	float cloud = smoothstep(0.44, 0.73, density) * smoothstep(0.0, 0.22, elevation);
	float thickness = texture(weather, uv + vec2(0.006, 0.014)).r;
	vec3 silver = mix(vec3(0.39, 0.49, 0.65), vec3(1.02, 1.0, 0.97), smoothstep(-0.10, 0.16, density - thickness));
	air = mix(air, silver, cloud * 0.94);
	air += vec3(1.0, 0.86, 0.69) * (0.20 * pow(sun, 30.0) + 1.6 * pow(sun, 580.0));
	air = mix(air, vec3(0.22, 0.28, 0.37) * (0.49 + 0.96 * density), max(0.0, overcast));
	air = mix(air, mix(horizon, zenith, pow(elevation, 0.39)), max(0.0, -overcast));
	// Sample around the horizon only. Broad rolling ridges, then a finer
	// band of distant forest with atmosphere between the two silhouettes.
	vec2 azimuth = dir.xz / max(length(dir.xz), 0.001);
	float ridge = textureLod(weather, azimuth * 0.32, 2.0).r;
	float forest = textureLod(weather, azimuth * 0.61 + 0.39, 1.0).r;
	float detail = texture(weather, azimuth * 4.0).r;
	float far_peak = hills * (ridge * 0.74 + 0.43);
	float near_peak = hills * (forest * 0.63 + 0.19) + detail * 0.009;
	float mist = smoothstep(-0.02, 0.21, dir.y);
	vec3 far_color = mix(horizon * 0.68, vec3(0.21, 0.29, 0.37), mist);
	vec3 near_color = mix(horizon * vec3(0.39, 0.49, 0.52), vec3(0.058, 0.125, 0.12), mist);
	vec3 glow = vec3(0.23, 0.15, 0.07) * pow(sun, 12.0);
	air = mix(air, far_color + glow, 1.0 - smoothstep(far_peak, far_peak + 0.003, dir.y));
	air = mix(air, near_color + 0.55 * glow, 1.0 - smoothstep(near_peak, near_peak + 0.002, dir.y));
	COLOR = mix(air, vec3(0.10, 0.12, 0.14), smoothstep(0.0, 0.42, -dir.y));
}
