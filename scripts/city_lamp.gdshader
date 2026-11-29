shader_type spatial;

// City windows, streetlamps, embankment lanterns & Metro 'M' signs.
// COLOR.rgb = sRGB lamp tint; COLOR.a > 0.5 = lit day & night (Metro 'M' / beacons),
// COLOR.a <= 0.5 = dark window/lantern glass by day, lights up organically at dusk/night!
uniform float night_glow : hint_range(0.0, 1.0) = 0.0;
uniform vec4 audio_spectrum = vec4(0.0);
uniform float audio_react = 0.0;
uniform float audio_overdrive = 0.0;
uniform vec3 audio_origin = vec3(12.0, 0.0, -2.0);

varying vec3 lamp;
varying float always_on;
varying float stagger;
varying float win_h;
varying float win_dist;

void vertex() {
	vec3 raw = COLOR.rgb;
	lamp = mix(pow((raw + vec3(0.055)) / 1.055, vec3(2.4)), raw / 12.92, lessThan(raw, vec3(0.04045)));
	always_on = step(0.5, COLOR.a);
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	stagger = fract(sin(dot(wp, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	win_h = wp.y;
	win_dist = length(wp.xz - audio_origin.xz);
}

void fragment() {
	float threshold = stagger * 0.38;
	float active = max(always_on * (0.42 + 0.58 * night_glow), smoothstep(threshold, threshold + 0.28, night_glow));
	vec3 day_glass = vec3(0.045, 0.075, 0.105);
	vec3 final_lamp = lamp;
	float eq_boost = 0.0;
	if (audio_react > 0.01) {
		float h_norm = clamp(win_h / 7.0, 0.0, 1.0);
		float w_bass = 1.0 - smoothstep(0.05, 0.45, h_norm);
		float w_mid = smoothstep(0.15, 0.50, h_norm) * (1.0 - smoothstep(0.55, 0.90, h_norm));
		float w_high = smoothstep(0.55, 0.92, h_norm);
		float band = audio_spectrum.x * w_bass + audio_spectrum.y * w_mid + audio_spectrum.z * w_high;
		float wave = 0.5 + 0.5 * sin(win_dist * 0.42 - TIME * 7.5);
		eq_boost = (band * 2.1 + audio_spectrum.w * wave * 1.4) * audio_react;
		vec3 boss_tint = mix(vec3(0.18, 0.98, 0.82), vec3(1.0, 0.22, 0.38), clamp(w_high * 0.65 + wave * 0.35, 0.0, 1.0));
		vec3 od_tint = mix(vec3(1.0, 0.14, 0.30), vec3(0.86, 0.18, 1.0), wave);
		vec3 spec_col = mix(boss_tint, od_tint, audio_overdrive);
		final_lamp = mix(lamp, spec_col, clamp(eq_boost * 0.48, 0.0, 0.82));
		active = max(active, clamp(eq_boost * 0.52, 0.0, 0.92));
	}
	ALBEDO = mix(day_glass, final_lamp * 0.42, active);
	EMISSION = final_lamp * active * (1.35 + eq_boost * 1.45 + 0.08 * sin(TIME * 2.1 + stagger * 6.28));
	ROUGHNESS = mix(0.16, 0.40, active);
	METALLIC = mix(0.55, 0.05, active);
}
