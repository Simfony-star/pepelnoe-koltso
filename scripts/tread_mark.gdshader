shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform float heavy_track = 0.0;
uniform float fade = 1.0;

float _hash2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	// Dual parallel rails along local Z (direction of travel) with open center gap.
	float track_off = mix(0.60, 0.66, heavy_track);
	float half_w = mix(0.16, 0.24, heavy_track);
	float rail_dist = abs(abs(q.x) - track_off);
	float rail = 1.0 - smoothstep(half_w * 0.52, half_w, rail_dist);

	// Chevron tread lugs across each tire / track belt.
	float lug_freq = mix(22.0, 14.0, heavy_track);
	float lug = 0.5 + 0.5 * sin(UV.y * lug_freq * 3.14159265 + abs(q.x) * 2.2);
	lug = mix(0.42, 1.0, smoothstep(0.20, 0.85, lug));

	// Smooth longitudinal end fade so consecutive decals overlap seamlessly.
	float end_fade = smoothstep(0.0, 0.26, UV.y) * (1.0 - smoothstep(0.74, 1.0, UV.y));

	// Subtle asphalt rubber / grit breakup.
	float grit = _hash2(floor(UV * vec2(44.0, 56.0)));
	float wear = mix(0.76, 1.0, grit);

	vec3 col_dust = vec3(0.115, 0.105, 0.098);
	vec3 col_rubber = vec3(0.055, 0.052, 0.048);
	ALBEDO = mix(col_dust, col_rubber, lug * 0.72 + grit * 0.28);
	SPECULAR = 0.03;
	ROUGHNESS = 0.96;

	float alpha = rail * lug * end_fade * wear * 0.34 * fade;
	ALPHA = clamp(alpha, 0.0, 0.36 * fade);
}
