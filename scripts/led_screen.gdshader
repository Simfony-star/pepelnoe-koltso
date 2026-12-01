shader_type spatial;
render_mode unshaded;

// Animated Moscow street LED billboards, media facades & rooftop digital signs.
// Scrolls horizontal ticker text, cycles between 4 ad bands smoothly, and renders subtle LED pixel grid.

uniform sampler2D ad_atlas : source_color, filter_linear_mipmap, repeat_enable;
uniform float scroll_speed = 0.14;
uniform float cycle_period = 7.5;
uniform float brightness = 1.65;

void fragment() {
	// Per-instance band offset encoded in COLOR.r (0..1) and speed scale in COLOR.g
	float phase_off = COLOR.r * 4.0;
	float spd = scroll_speed * mix(0.75, 1.35, COLOR.g);
	float band_f = floor(mod(TIME / cycle_period + phase_off, 4.0));
	float band_v0 = band_f * 0.25;

	// Subtle horizontal glitch shimmer during band transition
	float cycle_frac = fract(TIME / cycle_period + phase_off);
	float glitch = smoothstep(0.96, 1.0, cycle_frac) * sin(UV.y * 90.0 + TIME * 40.0) * 0.04;

	vec2 uv = vec2(fract(UV.x + TIME * spd + glitch), band_v0 + clamp(UV.y, 0.02, 0.98) * 0.25);
	vec3 col = texture(ad_atlas, uv).rgb;

	// Subtle LED dot-matrix / scanline texture for authentic outdoor LED feel
	float scan = 0.88 + 0.12 * sin(UV.y * 160.0) * sin(UV.x * 320.0);
	// Dark thin bezel around edges
	float bezel = step(0.025, UV.x) * step(UV.x, 0.975) * step(0.05, UV.y) * step(UV.y, 0.95);
	vec3 final_col = mix(vec3(0.04, 0.05, 0.07), col * scan * brightness, bezel);

	ALBEDO = final_col;
}
