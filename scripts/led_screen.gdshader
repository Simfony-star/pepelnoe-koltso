shader_type spatial;
render_mode unshaded;

// Animated Moscow street LED billboards, media facades & rooftop digital signs.
// Scrolls horizontal ticker text, cycles between 4 ad bands smoothly, and renders subtle LED pixel grid.

uniform sampler2D ad_atlas : source_color, filter_linear_mipmap, repeat_enable;
uniform float scroll_speed = 0.14;
uniform float cycle_period = 7.5;
uniform float brightness = 1.65;

void fragment() {
	// Per-instance band offset in COLOR.r (0..1), speed scale in COLOR.g, and aspect-correct UV.x span in COLOR.b
	float phase_off = COLOR.r * 4.0;
	float span_x = COLOR.b > 0.01 ? COLOR.b : 0.55;
	float spd = 0.022 + COLOR.g * 0.016;
	float band_f = floor(mod(TIME / cycle_period + phase_off, 4.0));
	float band_v0 = band_f * 0.25;

	// Subtle horizontal glitch shimmer during band transition
	float cycle_frac = fract(TIME / cycle_period + phase_off);
	float glitch = smoothstep(0.96, 1.0, cycle_frac) * sin(UV.y * 90.0 + TIME * 40.0) * 0.02;

	float ux = fract(UV.x * span_x + COLOR.r + TIME * spd + glitch);
	vec2 uv = vec2(ux, band_v0 + clamp(UV.y, 0.04, 0.96) * 0.25);
	vec3 col = texture(ad_atlas, uv).rgb;

	// Subtle LED dot-matrix / scanline texture for authentic outdoor LED feel
	float scan = 0.88 + 0.12 * sin(UV.y * 160.0) * sin(UV.x * 320.0);
	// Dark thin bezel around edges
	float bezel = step(0.025, UV.x) * step(UV.x, 0.975) * step(0.05, UV.y) * step(UV.y, 0.95);
	vec3 final_col = mix(vec3(0.04, 0.05, 0.07), col * scan * brightness, bezel);

	ALBEDO = final_col;
}
