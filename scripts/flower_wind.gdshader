shader_type spatial;
render_mode cull_disabled;

varying vec2 f_uv;
varying vec3 petal_col;
varying float f_height;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	f_uv = UV;
	f_height = clamp(VERTEX.y * 2.6, 0.0, 1.0);
	vec3 raw = COLOR.rgb;
	petal_col = mix(pow((raw + vec3(0.055)) / 1.055, vec3(2.4)), raw / 12.92, lessThan(raw, vec3(0.04045)));
	float breeze = sin(TIME * 1.85 + root.x * 0.36 + root.z * 0.29) + 0.35 * sin(TIME * 3.7 + root.x * 1.1 - root.z * 0.9);
	VERTEX.xz += vec2(0.058, 0.028) * f_height * f_height * (0.35 + breeze);
}

void fragment() {
	vec3 stem = mix(vec3(0.06, 0.13, 0.04), vec3(0.14, 0.28, 0.08), clamp(f_uv.y * 1.9, 0.0, 1.0));
	vec3 stamen = vec3(0.95, 0.74, 0.16);
	vec3 petal = petal_col * (0.86 + 0.22 * f_uv.x);
	vec3 bloom = mix(stamen, petal, smoothstep(0.18, 0.34, f_uv.x));
	float is_bloom = step(0.52, f_uv.y);
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.2);
	ALBEDO = mix(stem, bloom + petal_col * 0.12 * rim, is_bloom);
	ROUGHNESS = mix(0.76, 0.62, is_bloom);
	SPECULAR = 0.25;
}
