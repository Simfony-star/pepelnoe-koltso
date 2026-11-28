shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform int distort_mode = 0; // 0 = blast shockwave refraction lens, 1 = rising hot-air shimmer
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float strength : hint_range(0.0, 0.12) = 0.032;
uniform vec3 tint : source_color = vec3(1.0, 0.90, 0.70);

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	if (r > 1.0) {
		discard;
	}
	vec2 offset = vec2(0.0);
	float edge_glow = 0.0;
	float alpha_mask = 0.0;

	if (distort_mode == 0) {
		float wave_r = mix(0.14, 0.88, progress);
		float band = exp(-pow((r - wave_r) / 0.11, 2.0));
		float fade = (1.0 - smoothstep(0.35, 1.0, progress)) * (1.0 - smoothstep(0.86, 1.0, r));
		vec2 dir = r > 0.001 ? q / r : vec2(0.0);
		float slope = -(r - wave_r) * band;
		offset = dir * slope * strength * 4.2 * fade;
		edge_glow = band * 0.24 * fade;
		alpha_mask = clamp(band * fade * 1.15, 0.0, 1.0);
	} else {
		float radial = pow(smoothstep(1.0, 0.20, r), 1.45);
		float fade = sin(clamp(progress, 0.05, 0.95) * 3.14159265);
		float t = TIME * 4.8;
		float wx = sin(UV.y * 54.0 - t * 4.2 + UV.x * 16.0) * 0.62 + sin(UV.y * 88.0 - t * 6.5 - UV.x * 23.0) * 0.38;
		float wy = cos(UV.x * 46.0 + t * 3.2 - UV.y * 28.0) * 0.5 + sin(UV.y * 74.0 - t * 5.4) * 0.5;
		offset = vec2(wx, wy) * (strength * 0.28) * radial * (0.35 + 0.65 * fade);
		edge_glow = radial * 0.015 * (0.35 + 0.65 * fade);
		alpha_mask = clamp(radial * fade * 0.85, 0.0, 0.85);
	}

	if (alpha_mask < 0.01) {
		discard;
	}
	vec3 refracted = vec3(0.0);
	if (distort_mode == 0) {
		vec2 uv_r = clamp(SCREEN_UV + offset * 1.25, vec2(0.002), vec2(0.998));
		vec2 uv_g = clamp(SCREEN_UV + offset, vec2(0.002), vec2(0.998));
		vec2 uv_b = clamp(SCREEN_UV + offset * 0.78, vec2(0.002), vec2(0.998));
		refracted = vec3(
			texture(screen_tex, uv_r).r,
			texture(screen_tex, uv_g).g,
			texture(screen_tex, uv_b).b
		);
	} else {
		vec2 uv_s = clamp(SCREEN_UV + offset, vec2(0.002), vec2(0.998));
		refracted = texture(screen_tex, uv_s).rgb;
	}
	ALBEDO = refracted + tint * edge_glow;
	ALPHA = alpha_mask;
}
