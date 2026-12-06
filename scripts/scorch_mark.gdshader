shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

varying vec2 v_center_xz;
varying vec2 v_rot_x;
varying vec2 v_rot_z;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_center_xz = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz;
	v_rot_x = normalize((MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xz);
	v_rot_z = normalize((MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xz);
}

float crater_radial(vec2 q, float seed, out float r_out, out float n_rays_out, out float n_fine_out) {
	float r = length(q);
	r_out = r;
	vec2 dir = (r > 0.0005) ? (q / r) : vec2(1.0, 0.0);
	float n_blob = vnoise(q * 2.8 + vec2(seed, seed * 0.67));
	float n_rays = vnoise(dir * 3.4 + vec2(seed, r * 1.2));
	float n_fine = vnoise(dir * 8.5 - vec2(seed * 1.3, -r * 2.0));
	n_rays_out = n_rays;
	n_fine_out = n_fine;
	return r + (n_blob - 0.5) * 0.24 + (n_rays - 0.5) * 0.16 + (n_fine - 0.5) * 0.10;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = 0.0;
	float n_rays = 0.0;
	float n_fine = 0.0;
	float seed = hash12(floor(v_center_xz * 4.0)) * 41.0;
	float r_w = crater_radial(q, seed, r, n_rays, n_fine);
	if (r >= 0.99) {
		discard;
	}

	float grit = vnoise(q * 18.0 + vec2(seed * 1.7)) * 0.65 + vnoise(q * 42.0 - vec2(seed)) * 0.35;

	// Layer 1: Charred inner blast pit
	float pit = 1.0 - smoothstep(0.16, 0.46, r_w);
	// Layer 2: Pulverized scorched earth / crushed stone rim
	float rim = exp(-pow((r_w - 0.43) / 0.13, 2.0)) * (0.55 + 0.45 * grit);
	// Layer 3: Radial fracture cracks
	vec2 dir = (r > 0.0005) ? (q / r) : vec2(1.0, 0.0);
	float c_ang = vnoise(dir * 4.6 + vec2(seed * 0.7, r * 1.5)) * 0.55 + vnoise(dir * 10.5 - vec2(seed, -r * 2.6)) * 0.45;
	float crack = smoothstep(0.85, 0.97, 1.0 - abs(c_ang * 2.0 - 1.0)) * smoothstep(0.08, 0.22, r) * (1.0 - smoothstep(0.56, 0.80, r));
	// Layer 4: Feathered radial soot streaks
	float ray_mask = smoothstep(0.26, 0.88, n_rays * 0.65 + n_fine * 0.35);
	float soot = (1.0 - smoothstep(0.24, 0.92, r_w)) * (0.56 + 0.44 * ray_mask);
	float edge_kill = 1.0 - smoothstep(0.78, 0.98, r);

	vec3 pit_col = vec3(0.018, 0.016, 0.015) + vec3(0.018, 0.015, 0.012) * grit;
	vec3 rim_col = vec3(0.25, 0.21, 0.18) * (0.72 + 0.52 * grit);
	vec3 soot_col = vec3(0.042, 0.036, 0.032) * (0.85 + 0.30 * grit);

	vec3 col = mix(soot_col, rim_col, clamp(rim * 1.15, 0.0, 1.0));
	col = mix(col, pit_col, pit);
	col *= (1.0 - crack * 0.72);

	float alpha = max(soot * 0.86, max(pit * 0.96, max(rim * 0.80, crack * 0.74))) * edge_kill;
	alpha = clamp(alpha, 0.0, 0.95);
	if (alpha < 0.008) {
		discard;
	}

	// Concave crater + raised lip + crushed rubble bump in normal relief
	vec2 rad = (r > 0.001) ? (q / r) : vec2(0.0);
	float slope = (smoothstep(0.06, 0.36, r_w) * (1.0 - smoothstep(0.36, 0.42, r_w)) * 0.52)
		- (exp(-pow((r_w - 0.50) / 0.10, 2.0)) * 0.36);
	float grit_dx = vnoise((q + vec2(0.02, 0.0)) * 22.0 + vec2(seed)) - vnoise((q - vec2(0.02, 0.0)) * 22.0 + vec2(seed));
	float grit_dz = vnoise((q + vec2(0.0, 0.02)) * 22.0 + vec2(seed)) - vnoise((q - vec2(0.0, 0.02)) * 22.0 + vec2(seed));
	float lx = -rad.x * slope + grit_dx * 0.32 * (pit * 0.4 + rim + 0.2);
	float lz = -rad.y * slope + grit_dz * 0.32 * (pit * 0.4 + rim + 0.2);
	vec2 w_slope = v_rot_x * lx + v_rot_z * lz;
	vec3 w_nrm = normalize(vec3(w_slope.x, 1.0, w_slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(w_nrm, 0.0)).xyz);

	ALBEDO = col;
	float ember_pulse = 0.68 + 0.32 * sin(TIME * 3.4 + seed);
	vec2 ec = floor(q * 11.0);
	vec2 ef = fract(q * 11.0) - 0.5;
	float eh = hash12(ec + vec2(seed));
	float coal_dot = (eh > 0.72) ? smoothstep(0.32, 0.05, length(ef)) : 0.0;
	float coal_flick = 0.55 + 0.45 * sin(TIME * (4.0 + eh * 4.0) + eh * 25.0);
	float ember_zone = clamp(pit + rim * 0.45, 0.0, 1.0);
	vec3 crack_glow = vec3(1.35, 0.36, 0.05) * pit * clamp(crack * 1.45 + (1.0 - r_w * 2.1) * 0.38, 0.0, 1.0) * 0.48 * ember_pulse;
	vec3 coal_glow = vec3(1.6, 0.72, 0.14) * coal_dot * ember_zone * coal_flick * 0.95;
	EMISSION = crack_glow + coal_glow;
	ROUGHNESS = mix(0.96, 0.84, rim);
	SPECULAR = 0.14;
	ALPHA = alpha;
}
