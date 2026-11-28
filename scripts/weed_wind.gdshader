shader_type spatial;
render_mode cull_disabled;

varying float blade_height;
varying float dry_patch;
varying vec3 blade_tint;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	blade_height = clamp(VERTEX.y * 2.8, 0.0, 1.0);
	dry_patch = smoothstep(-0.75, 0.75, sin(root.x * 0.19 + root.z * 0.14) + 0.6 * cos(root.z * 0.27));
	vec3 raw = COLOR.rgb;
	blade_tint = mix(pow((raw + vec3(0.055)) / 1.055, vec3(2.4)), raw / 12.92, lessThan(raw, vec3(0.04045)));
	float breeze = sin(TIME * 1.85 + root.x * 0.36 + root.z * 0.29) + 0.35 * sin(TIME * 3.7 + root.x * 1.1 - root.z * 0.9);
	VERTEX.xz += vec2(0.058, 0.028) * blade_height * blade_height * (0.35 + breeze);
}

void fragment() {
	vec3 roots = vec3(0.14, 0.24, 0.08);
	vec3 tips = blade_tint * mix(vec3(0.82, 0.94, 0.56), vec3(1.12, 1.00, 0.52), dry_patch);
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.5);
	ALBEDO = mix(roots, tips, blade_height) + blade_tint * 0.08 * rim * blade_height;
	ROUGHNESS = 0.72;
	SPECULAR = 0.24;
}
