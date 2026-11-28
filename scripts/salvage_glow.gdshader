shader_type spatial;

// High-energy Moscow lithium indicator lamps & battery status bars: pulsing emissive core,
// Fresnel edge shimmer, and vertical energy wave. Alpha < 0.5 powers the lamp cleanly off.
varying vec3 lamp;
varying vec3 v_world;
varying float v_lit;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 raw = COLOR.rgb;
	lamp = mix(pow((raw + vec3(0.055)) / 1.055, vec3(2.4)), raw / 12.92, lessThan(raw, vec3(0.04045)));
	v_lit = step(0.5, COLOR.a);
}

void fragment() {
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.1);
	float phase = v_world.x * 0.85 + v_world.z * 0.65;
	float pulse = 0.5 + 0.5 * sin(TIME * 3.0 + phase);
	float wave = smoothstep(0.30, 0.95, 0.5 + 0.5 * sin(v_world.y * 6.5 - TIME * 4.0 + phase));
	vec3 lit_albedo = mix(lamp * 0.85, vec3(1.0, 1.0, 0.92), 0.24 + 0.14 * pulse);
	vec3 off_albedo = vec3(0.05, 0.07, 0.06);
	ALBEDO = mix(off_albedo, lit_albedo, v_lit);
	EMISSION = lamp * v_lit * (2.15 + 0.78 * pulse + 0.48 * rim + 0.30 * wave);
	ROUGHNESS = mix(0.34, 0.16, v_lit);
	METALLIC = mix(0.22, 0.08, v_lit);
	SPECULAR = 0.72;
}
