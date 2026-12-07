shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

varying vec2 v_center_xz;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	v_center_xz = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	if (r >= 0.98) {
		discard;
	}
	float ang = atan(q.y, q.x);
	float seed = hash12(floor(v_center_xz * 4.0)) * 6.283;
	float lobes = 0.08 * sin(ang * 3.0 + seed) + 0.05 * cos(ang * 5.0 - seed * 1.4);
	float pool = 1.0 - smoothstep(0.28 + lobes, 0.78 + lobes, r);
	float alpha = clamp(pool * 0.44, 0.0, 0.44);
	if (alpha < 0.04) {
		discard;
	}
	vec3 deep = vec3(0.10, 0.032, 0.032);
	vec3 fresh = vec3(0.20, 0.048, 0.048);
	ALBEDO = mix(fresh, deep, smoothstep(0.0, 0.6, r));
	ROUGHNESS = 0.78;
	SPECULAR = 0.14;
	ALPHA = alpha;
}
