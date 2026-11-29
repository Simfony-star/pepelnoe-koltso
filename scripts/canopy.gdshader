shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Alpha-cutout multi-card botanical canopy shader with dappled sun translucency & gentle wind sway.
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap;
uniform float palette_depth : hint_range(0.0, 1.0) = 0.62;

varying vec3 world_pos;
varying vec2 card_uv;
varying float card_ao;
varying vec3 leaf_tone;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	card_uv = UV;
	card_ao = clamp(VERTEX.y + 0.55, 0.0, 1.0);
	float gust = sin(TIME * 1.55 + world_pos.x * 0.55 + world_pos.z * 0.72);
	float flutter = sin(TIME * 4.4 + world_pos.x * 3.1 - world_pos.z * 2.7) * 0.34;
	VERTEX.xz += vec2(0.022, 0.012) * (gust + flutter) * card_ao;
	VERTEX.y += 0.008 * flutter * card_ao;
	vec3 raw = COLOR.rgb;
	vec3 exact = mix(pow((raw + vec3(0.055)) / 1.055, vec3(2.4)), raw / 12.92, lessThan(raw, vec3(0.04045)));
	leaf_tone = mix(raw, exact, palette_depth);
}

void fragment() {
	vec4 tex = texture(leaf_tex, card_uv);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.40;

	float mottling = sin(world_pos.x * 10.5 + world_pos.z * 6.8) * sin(world_pos.z * 9.2 - world_pos.y * 7.5);
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.4);
	// Warm backlit sun translucency (SSS) through upper leaves
	vec3 view_w = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 sun_w = normalize(vec3(0.48, 0.68, 0.54));
	float sss = pow(clamp(dot(-view_w, sun_w), 0.0, 1.0), 2.6) * smoothstep(0.25, 0.95, card_ao);
	// Deep cool shade inside lower crown, warm golden sun-soaked translucency on upper leaves
	vec3 shade_col = leaf_tone * tex.rgb * vec3(0.56, 0.63, 0.60);
	vec3 lit_col = leaf_tone * tex.rgb * vec3(1.28, 1.20, 0.90);
	vec3 foliage = mix(shade_col, lit_col, smoothstep(0.10, 0.92, card_ao));
	foliage *= (1.0 + 0.07 * mottling);
	foliage += leaf_tone * tex.rgb * vec3(0.42, 0.34, 0.12) * rim * card_ao;
	foliage += leaf_tone * vec3(0.46, 0.42, 0.14) * sss * 0.65;
	ALBEDO = foliage;
	EMISSION = leaf_tone * vec3(0.24, 0.22, 0.06) * sss * 0.32;
	ROUGHNESS = 0.76 - 0.12 * card_ao;
	SPECULAR = 0.28;
}
