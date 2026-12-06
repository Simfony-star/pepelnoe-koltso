shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

// Red Alert 3 style soft-feathered billowing smoke & dust cloud with warm blast under-glow.
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec3 smoke_col : source_color = vec3(0.24, 0.26, 0.25);
uniform vec3 under_glow : source_color = vec3(1.0, 0.42, 0.10);
uniform float glow_strength : hint_range(0.0, 1.5) = 0.0;

varying vec3 v_local;
varying vec3 v_world;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

float fbm(vec3 p) {
	return vnoise(p) * 0.65 + vnoise(p * 2.15 + vec3(3.7, -1.9, 2.4)) * 0.35;
}

void vertex() {
	v_local = VERTEX;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float puff = sin(VERTEX.x * 6.5 + TIME * 3.0) * cos(VERTEX.z * 6.5 - TIME * 2.5)
		+ 0.45 * cos(VERTEX.y * 7.2 + TIME * 2.1);
	VERTEX += NORMAL * puff * 0.075;
}

void fragment() {
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float n = fbm(v_local * 3.8 + vec3(0.0, -TIME * 1.4, 0.0) + v_world * 0.24);
	float top_lit = 0.72 + 0.36 * clamp(v_local.y * 1.6 + 0.5, 0.0, 1.0);
	float under = clamp(-v_local.y * 1.8 + 0.45, 0.0, 1.0) * glow_strength * (1.0 - smoothstep(0.0, 0.65, progress));
	vec3 col = smoke_col * (top_lit * (0.82 + 0.34 * n)) + under_glow * under * (0.75 + 0.65 * n);
	float soft_rim = pow(ndv, 1.25);
	float alpha = soft_rim * (0.72 + 0.32 * n) * (1.0 - smoothstep(0.28, 1.0, progress)) * 0.84;
	if (alpha < 0.015) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha;
}
