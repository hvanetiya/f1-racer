shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// R is stone grain, G a tileable height field, B small pits. All surfaces
// share the same texture and mesh batch. UV2 stores the road coordinates.
uniform sampler2D detail_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool full_detail = true;
uniform bool wet = false;
varying vec3 tint;
varying float turf;
varying highp vec4 near_uv;
varying highp vec2 far_uv;

void vertex() {
	// Keep coordinates small on mobile GPUs with half precision varyings.
	// Subtract whole tiles, using the same origin across every road batch.
	highp vec2 anchor = CAMERA_POSITION_WORLD.xz;
	near_uv = VERTEX.xzxz * vec4(0.43, 0.43, 0.076, 0.076) - floor(anchor.xyxy * vec4(0.43, 0.43, 0.076, 0.076));
	far_uv = VERTEX.xz * 0.0164 - floor(anchor * 0.0164);
	tint = pow(COLOR.rgb * 0.947867 + 0.052133, vec3(2.4));
	turf = step(COLOR.r * 1.035, COLOR.g);
}

void fragment() {
	vec3 grit = texture(detail_map, near_uv.xy).rgb;
	vec3 pattern = texture(detail_map, near_uv.zw).rgb;
	float variation = texture(detail_map, far_uv).g - 0.5;
	float relief = 0.32;
	float rough = 0.83;
	vec3 base = tint;
	float shade = 0.89 + 0.39 * (grit.r - 0.5) + 0.18 * (pattern.g - 0.5);
	if (UV2.y >= 0.0) {
		float x = abs(UV2.x);
		// Long, broken rubber streaks follow the actual racing line.
		vec2 tread = vec2(x * 0.52, UV2.y * 0.024);
		vec3 rubber = texture(detail_map, tread).rgb;
		float worn = 1.0 - smoothstep(0.08, 0.39, abs(x - 0.80) + 0.15 * (rubber.g - 0.5));
		float lane = 1.0 - smoothstep(0.9, 3.1, x);
		float patch = smoothstep(0.48, 0.53, pattern.g + variation * 0.5);
		shade += 0.27 * variation - grit.b * 0.45 - 0.035 * patch;
		shade -= lane * 0.065 + worn * (0.095 + (rubber.r - 0.5) * 0.22 + (rubber.g - 0.5) * 0.17);
		rough = 0.84 - lane * 0.10 - worn * 0.045 + (pattern.g - 0.5) * 0.09;
		// Sparse rubber debris off the normal line, softened by the mip chain.
		shade -= (1.0 - lane) * 0.48 * smoothstep(0.91, 0.99, pattern.r);
		relief = 0.24;
		if (wet) {
			float water = smoothstep(0.24, 0.7, pattern.g + variation * 0.6);
			rough = mix(0.53, 0.30, water) + worn * 0.08;
			base *= vec3(0.58, 0.64, 0.73);
			relief *= 0.27;
		}
	} else if (turf > 0.5) {
		base = mix(tint * vec3(0.60, 0.82, 0.62), tint * vec3(1.32, 1.1, 1.12),
			smoothstep(0.21, 0.79, pattern.g + variation));
		shade += variation * 0.56 + (pattern.r - 0.5) * 0.36;
		rough = 0.97;
	} else {
		shade += (pattern.r - 0.5) * 0.52 + variation * 0.5 - pattern.b * 0.27;
	}
	if (full_detail) {
		// Filter the micro-normal perturbation with distance. World XZ is
		// continuous across sections, even at the start/finish seam.
		vec2 ripple = (grit.rg - vec2(0.5)) * relief * (1.0 - smoothstep(5.0, 29.0, -VERTEX.z));
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * vec3(ripple.x, 0.0, ripple.y));
	}
	ALBEDO = base * max(0.24, shade);
	ROUGHNESS = clamp(rough, 0.29, 1.0);
	SPECULAR = 0.27;
}
