shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float edge_threshold : hint_range(0.02, 0.25) = 0.0625;
uniform float edge_threshold_min : hint_range(0.005, 0.1) = 0.0312;
uniform float subpixel_quality : hint_range(0.0, 1.0) = 0.85;
uniform float bloom_intensity : hint_range(0.0, 1.0) = 0.42;
uniform float bloom_threshold : hint_range(0.3, 1.0) = 0.70;
uniform vec3 bloom_tint = vec3(1.04, 1.00, 0.94);
uniform float sharpen_strength : hint_range(0.0, 0.6) = 0.24;
uniform float vignette_strength : hint_range(0.0, 0.35) = 0.13;

float fxaa_luma(vec3 rgb) {
	return dot(rgb, vec3(0.299, 0.587, 0.114));
}

vec3 sample_bloom(vec2 uv, vec2 off) {
	vec3 s = textureLod(screen_texture, clamp(uv + off, vec2(0.001), vec2(0.999)), 0.0).rgb;
	float w = smoothstep(bloom_threshold, 1.02, fxaa_luma(s));
	return s * w;
}

void fragment() {
	vec2 inv_vp = SCREEN_PIXEL_SIZE;
	vec2 uv = SCREEN_UV;

	vec3 rgbM  = textureLod(screen_texture, uv, 0.0).rgb;
	vec3 rgbNW = textureLod(screen_texture, uv + vec2(-1.0, -1.0) * inv_vp, 0.0).rgb;
	vec3 rgbNE = textureLod(screen_texture, uv + vec2( 1.0, -1.0) * inv_vp, 0.0).rgb;
	vec3 rgbSW = textureLod(screen_texture, uv + vec2(-1.0,  1.0) * inv_vp, 0.0).rgb;
	vec3 rgbSE = textureLod(screen_texture, uv + vec2( 1.0,  1.0) * inv_vp, 0.0).rgb;

	float lumaM  = fxaa_luma(rgbM);
	float lumaNW = fxaa_luma(rgbNW);
	float lumaNE = fxaa_luma(rgbNE);
	float lumaSW = fxaa_luma(rgbSW);
	float lumaSE = fxaa_luma(rgbSE);

	float lumaMin = min(lumaM, min(min(lumaNW, lumaNE), min(lumaSW, lumaSE)));
	float lumaMax = max(lumaM, max(max(lumaNW, lumaNE), max(lumaSW, lumaSE)));
	float lumaRange = lumaMax - lumaMin;

	vec3 aa_col = rgbM;
	if (lumaRange >= max(edge_threshold_min, lumaMax * edge_threshold)) {
		vec2 dir;
		dir.x = -((lumaNW + lumaNE) - (lumaSW + lumaSE));
		dir.y =  ((lumaNW + lumaSW) - (lumaNE + lumaSE));

		float dirReduce = max((lumaNW + lumaNE + lumaSW + lumaSE) * 0.03125, 0.0078125);
		float rcpDirMin = 1.0 / (min(abs(dir.x), abs(dir.y)) + dirReduce);
		dir = clamp(dir * rcpDirMin, vec2(-8.0), vec2(8.0)) * inv_vp;

		vec3 rgbA = 0.5 * (
			textureLod(screen_texture, uv + dir * (1.0 / 3.0 - 0.5), 0.0).rgb +
			textureLod(screen_texture, uv + dir * (2.0 / 3.0 - 0.5), 0.0).rgb
		);
		vec3 rgbB = rgbA * 0.5 + 0.25 * (
			textureLod(screen_texture, uv + dir * -0.5, 0.0).rgb +
			textureLod(screen_texture, uv + dir *  0.5, 0.0).rgb
		);
		float lumaB = fxaa_luma(rgbB);
		vec3 aa = (lumaB < lumaMin || lumaB > lumaMax) ? rgbA : rgbB;
		aa_col = mix(rgbM, aa, subpixel_quality);
	}

	vec3 bloom = vec3(0.0);
	float r_in = 4.5;
	bloom += sample_bloom(uv, vec2(-r_in, -r_in) * inv_vp);
	bloom += sample_bloom(uv, vec2( r_in, -r_in) * inv_vp);
	bloom += sample_bloom(uv, vec2(-r_in,  r_in) * inv_vp);
	bloom += sample_bloom(uv, vec2( r_in,  r_in) * inv_vp);

	float r_out = 11.5;
	float r_diag = 8.1;
	bloom += sample_bloom(uv, vec2( r_out,  0.0) * inv_vp) * 0.75;
	bloom += sample_bloom(uv, vec2(-r_out,  0.0) * inv_vp) * 0.75;
	bloom += sample_bloom(uv, vec2( 0.0,  r_out) * inv_vp) * 0.75;
	bloom += sample_bloom(uv, vec2( 0.0, -r_out) * inv_vp) * 0.75;
	bloom += sample_bloom(uv, vec2( r_diag,  r_diag) * inv_vp) * 0.75;
	bloom += sample_bloom(uv, vec2(-r_diag,  r_diag) * inv_vp) * 0.75;
	bloom += sample_bloom(uv, vec2( r_diag, -r_diag) * inv_vp) * 0.75;
	bloom += sample_bloom(uv, vec2(-r_diag, -r_diag) * inv_vp) * 0.75;
	bloom /= 10.0;

	// Zero-extra-tap Contrast-Adaptive Sharpening (CAS) reusing the 4 FXAA neighbor samples
	vec3 avg_n = (rgbNW + rgbNE + rgbSW + rgbSE) * 0.25;
	float cas_w = sharpen_strength * (1.0 - smoothstep(0.18, 0.52, lumaRange));
	aa_col = clamp(aa_col + (aa_col - avg_n) * cas_w, vec3(0.0), vec3(1.0));

	vec3 glow = min(bloom * bloom_tint * bloom_intensity, vec3(0.45));
	vec3 out_col = 1.0 - (1.0 - aa_col) * (1.0 - glow);

	// Subtle Filmic S-curve contrast + warm highlight / cool deep shadow split + gentle vignette
	vec3 s_curve = out_col * out_col * (3.0 - 2.0 * out_col);
	out_col = mix(out_col, s_curve, 0.14);
	float lum_out = fxaa_luma(out_col);
	vec3 split_tint = mix(vec3(0.975, 0.992, 1.028), vec3(1.022, 1.006, 0.985), smoothstep(0.18, 0.78, lum_out));
	out_col *= split_tint;
	vec2 v_pos = uv * 2.0 - 1.0;
	float vig = 1.0 - dot(v_pos * vec2(0.85, 0.95), v_pos * vec2(0.85, 0.95)) * vignette_strength;
	out_col = clamp(out_col * clamp(vig, 0.75, 1.0), vec3(0.0), vec3(1.0));
	COLOR = vec4(out_col, 1.0);
}
