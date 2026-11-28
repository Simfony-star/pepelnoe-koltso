shader_type spatial;

// City windows, streetlamps, embankment lanterns & Metro 'M' signs.
// COLOR.rgb = sRGB lamp tint; COLOR.a > 0.5 = lit day & night (Metro 'M' / beacons),
// COLOR.a <= 0.5 = dark window/lantern glass by day, lights up organically at dusk/night!
uniform float night_glow : hint_range(0.0, 1.0) = 0.0;

varying vec3 lamp;
varying float always_on;
varying float stagger;

void vertex() {
	vec3 raw = COLOR.rgb;
	lamp = mix(pow((raw + vec3(0.055)) / 1.055, vec3(2.4)), raw / 12.92, lessThan(raw, vec3(0.04045)));
	always_on = step(0.5, COLOR.a);
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	stagger = fract(sin(dot(wp, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	float threshold = stagger * 0.38;
	float active = max(always_on * (0.42 + 0.58 * night_glow), smoothstep(threshold, threshold + 0.28, night_glow));
	vec3 day_glass = vec3(0.045, 0.075, 0.105);
	ALBEDO = mix(day_glass, lamp * 0.42, active);
	EMISSION = lamp * active * (1.35 + 0.08 * sin(TIME * 2.1 + stagger * 6.28));
	ROUGHNESS = mix(0.16, 0.40, active);
	METALLIC = mix(0.55, 0.05, active);
}
