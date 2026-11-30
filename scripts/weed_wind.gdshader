shader_type spatial;
render_mode cull_disabled;

uniform float wind_strength : hint_range(0.2, 2.5) = 1.0;

varying float blade_height;
varying float dry_patch;
varying vec3 blade_tint;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	blade_height = clamp(VERTEX.y * 2.8, 0.0, 1.0);
	dry_patch = smoothstep(-0.75, 0.75, sin(root.x * 0.19 + root.z * 0.14) + 0.6 * cos(root.z * 0.27));
	vec3 raw = COLOR.rgb;
	blade_tint = mix(pow((raw + vec3(0.055)) / 1.055, vec3(2.4)), raw / 12.92, lessThan(raw, vec3(0.04045)));
	vec2 wind_dir = vec2(0.84, 0.54);
	vec2 wind_perp = vec2(-0.54, 0.84);
	float phase = dot(root.xz, wind_dir) * 0.28;
	float gust_env = 0.65 + 0.35 * sin(TIME * 0.82 - dot(root.xz, wind_dir) * 0.09);
	float breeze = sin(TIME * 2.15 - phase) * 0.70 + sin(TIME * 4.10 - phase * 1.8 + root.x * 0.9 - root.z * 0.7) * 0.30;
	float cross_w = cos(TIME * 1.65 - phase * 0.9 + root.z * 0.5);
	float bend = blade_height * blade_height;
	vec2 xz_disp = (wind_dir * (0.045 + 0.165 * breeze) + wind_perp * (0.048 * cross_w)) * gust_env * bend * wind_strength;
	float y_disp = -0.045 * abs(breeze) * bend * wind_strength;
	vec3 world_disp = vec3(xz_disp.x, y_disp, xz_disp.y);
	vec3 c0 = MODEL_MATRIX[0].xyz;
	vec3 c1 = MODEL_MATRIX[1].xyz;
	vec3 c2 = MODEL_MATRIX[2].xyz;
	VERTEX += vec3(
		dot(world_disp, c0) / max(dot(c0, c0), 0.0001),
		dot(world_disp, c1) / max(dot(c1, c1), 0.0001),
		dot(world_disp, c2) / max(dot(c2, c2), 0.0001)
	);
}

void fragment() {
	vec3 roots = vec3(0.14, 0.24, 0.08);
	vec3 tips = blade_tint * mix(vec3(0.82, 0.94, 0.56), vec3(1.12, 1.00, 0.52), dry_patch);
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.5);
	ALBEDO = mix(roots, tips, blade_height) + blade_tint * 0.08 * rim * blade_height;
	ROUGHNESS = 0.72;
	SPECULAR = 0.24;
}
