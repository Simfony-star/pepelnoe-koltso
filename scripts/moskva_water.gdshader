shader_type spatial;
render_mode cull_disabled;
uniform vec4 deep_water : source_color = vec4(0.085, 0.225, 0.34, 1.0);
uniform vec4 sky_water : source_color = vec4(0.22, 0.50, 0.62, 1.0);
uniform vec4 bank_water : source_color = vec4(0.045, 0.105, 0.145, 1.0);
uniform vec3 sun_glint_color : source_color = vec3(0.45, 0.58, 0.62);
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
varying vec2 river_xz;

void vertex() {
	river_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = river_xz;
	float sweep = sin(p.x * 0.22 + p.y * 0.37 - TIME * 0.52) + sin(p.x * 0.46 - p.y * 0.32 + TIME * 0.31);
	float phase = p.y * 6.8 + 1.3 * sin(p.x * 1.1 + TIME * 0.58) + sweep * 0.95 + TIME * 0.84;
	float line = sin(phase);
	float swell = p.x * 1.65 + p.y * 0.85 + sweep + TIME * 0.60;
	float fetch = sin(swell) + 0.68 * sin(p.x * 2.35 - p.y * 1.74 - TIME * 0.45);
	float fine = sin(p.x * 4.4 + p.y * 3.8 - TIME * 1.15) * cos(p.x * 3.1 - p.y * 5.2 + TIME * 0.92);

	float legible = 1.0 - smoothstep(0.7, 1.7, fwidth(phase));
	float glint = smoothstep(0.64, 0.98, line) * smoothstep(0.22, 1.50, fetch) * (0.45 + 0.25 * sweep) * legible;
	float sparkle = smoothstep(0.78, 0.98, fine) * smoothstep(0.45, 0.95, line) * legible;

	// UV.y runs bank to bank: 0 and 1 at the granite quay walls, 0.5 in mid-stream
	float bank_dist = min(UV.y, 1.0 - UV.y) * 2.0;
	float open = smoothstep(0.0, 0.40, bank_dist);

	// Wave normals for crisp sun/sky specular reflection
	vec3 slope = vec3(0.085 * cos(swell) + 0.035 * fine, 1.0, 0.11 * cos(phase) * legible - 0.03 * cos(swell));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(slope), 0.0)).xyz);

	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, normalize(VIEW))), 0.0, 1.0), 3.0);
	vec3 body = mix(deep_water.rgb, sky_water.rgb, clamp((0.38 + 0.24 * sweep) * mix(0.45, 1.0, open) + fresnel * 0.55, 0.0, 1.0));
	body = mix(bank_water.rgb, body, mix(0.48, 1.0, open));

	// Animated subtle shoreline foam lapping against the granite embankments
	float foam_band = (1.0 - smoothstep(0.0, 0.095, bank_dist)) * smoothstep(0.15, 0.85, 0.5 + 0.5 * sin(p.x * 3.6 + TIME * 1.6 + sweep * 1.8));
	vec3 foam_col = mix(vec3(0.78, 0.86, 0.90), vec3(0.28, 0.42, 0.54), night_factor);

	// Shallow-water sunlit caustics shimmering along the granite banks in daylight
	float c1 = sin(p.x * 4.2 + p.y * 3.1 + TIME * 1.45);
	float c2 = sin(p.x * 3.3 - p.y * 4.7 - TIME * 1.18);
	float caustics = pow(clamp(0.5 + 0.5 * c1 * c2, 0.0, 1.0), 4.0) * (1.0 - smoothstep(0.04, 0.42, bank_dist)) * (1.0 - night_factor * 0.85);
	vec3 caustic_col = vec3(0.55, 0.86, 0.92) * caustics * 0.28;

	// Warm golden embankment lantern + subtle cyan/magenta Moscow skyline shimmer at dusk & night
	float quay_shimmer = (1.0 - smoothstep(0.0, 0.58, bank_dist)) * (0.55 + 0.45 * sin(phase * 0.72));
	float neon_band = smoothstep(0.55, 0.98, 0.5 + 0.5 * sin(p.x * 0.35 + TIME * 0.35)) * open * (0.4 + 0.6 * fresnel);
	vec3 lamp_refl = vec3(0.62, 0.34, 0.10) * quay_shimmer * night_factor
		+ mix(vec3(0.14, 0.48, 0.72), vec3(0.52, 0.16, 0.42), 0.5 + 0.5 * sin(p.x * 0.18)) * neon_band * night_factor * 0.38;

	ALBEDO = mix(body, foam_col, foam_band * 0.42) + caustic_col + sun_glint_color * (glint * 0.95 + sparkle * 0.76) * mix(0.35, 1.28, open) + lamp_refl;
	EMISSION = lamp_refl * 0.55 + caustic_col * 0.25 + sun_glint_color * (glint * 0.24 + sparkle * 0.38) * open * (0.22 + 0.30 * night_factor);
	ROUGHNESS = mix(0.32, 0.09, open) + foam_band * 0.45;
	SPECULAR = 0.86;
	METALLIC = 0.16 * open;
}
