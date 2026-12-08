shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D facade_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D facade_orm : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform int surface = 0;
// Instance colours arrive as raw hex values. 0 keeps the former pale reading,
// 1 shows the exact palette colour.
uniform float palette_depth : hint_range(0.0, 1.0) = 0.52;
uniform vec3 sun_dir = vec3(0.56, 0.55, 0.62);
uniform vec3 sun_tint = vec3(1.0, 0.94, 0.82);
uniform float cloud_strength : hint_range(0.0, 1.0) = 1.0;
uniform float sheen_strength : hint_range(0.0, 1.0) = 1.0;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
varying vec3 world_pos;
varying vec3 face;
varying vec3 base_tone;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 raw = COLOR.rgb;
	vec3 exact = mix(pow((raw + vec3(0.055)) / 1.055, vec3(2.4)), raw / 12.92, lessThan(raw, vec3(0.04045)));
	base_tone = mix(raw, exact, palette_depth) * tint.rgb;
}

void fragment() {
	vec3 n = abs(face);
	vec2 plane = n.y >= max(n.x, n.z) ? world_pos.xz : (n.x > n.z ? world_pos.zy : world_pos.xy);
	float stain = texture(grain, plane * 0.085).r;
	float grit = texture(grain, plane * 0.74).r;
	float grain_detail = texture(grain, plane * 2.4).r;
	vec3 base = base_tone;
	float patina = 0.90 + 0.16 * stain + 0.07 * (grit - 0.5);

	float px = max(fwidth(plane.x), fwidth(plane.y));
	float tex_fade = 1.0 - smoothstep(0.14, 0.44, px);

	// Synchronized drifting cumulus cloud shadows matching moscow_paving.gdshader
	vec2 cloud_drift = vec2(TIME * 2.6, TIME * 1.45);
	vec2 w_rot = vec2(world_pos.x * 0.80 - world_pos.z * 0.60, world_pos.x * 0.60 + world_pos.z * 0.80);
	vec2 p_cloud = (w_rot + cloud_drift) * vec2(0.042, 0.068);
	float cn1 = vnoise(p_cloud);
	float cn2 = vnoise(p_cloud * 2.2 + vec2(3.7, -2.9) - cloud_drift * 0.015);
	float cn3 = vnoise(p_cloud * 4.5 + vec2(-1.8, 5.4));
	float cloud_raw = cn1 * 0.62 + cn2 * 0.28 + cn3 * 0.10;
	float cloud_mask = smoothstep(0.45, 0.59, cloud_raw) * cloud_strength;
	vec3 cloud_tint = mix(vec3(1.07, 1.04, 0.98), vec3(0.70, 0.78, 0.92), cloud_mask);

	// Procedural staggered masonry/stucco walls and standing-seam metal roofs
	float is_wall = 1.0 - smoothstep(0.55, 0.85, n.y);
	float roof = smoothstep(0.65, 0.92, n.y);
	vec2 m_uv = plane * vec2(1.15, 2.4);
	m_uv.x += mod(floor(m_uv.y), 2.0) * 0.5;
	vec2 course = fract(m_uv);
	vec2 c_edge = min(course, 1.0 - course);
	float joint = (1.0 - min(smoothstep(0.0, 0.045, c_edge.x), smoothstep(0.0, 0.055, c_edge.y))) * is_wall * tex_fade;
	float block_tint = (hash12(floor(m_uv)) - 0.5) * 0.09 * is_wall * tex_fade;
	float fine_stucco = (vnoise(plane * 14.0) - 0.5) * 0.11 * tex_fade;

	float seam_u = fract(plane.x * 2.2);
	float roof_rib = (1.0 - smoothstep(0.0, 0.08, min(seam_u, 1.0 - seam_u))) * roof * tex_fade;
	float rib_dir = (step(0.5, seam_u) * 2.0 - 1.0) * roof_rib;
	float drip_streak = (vnoise(vec2(plane.x * 3.4, plane.y * 0.55)) - 0.5) * 0.09 * is_wall * smoothstep(0.9, 2.2, world_pos.y) * tex_fade;
	float rustication = (1.0 - smoothstep(0.0, 0.07, abs(fract(world_pos.y * 1.9) - 0.5))) * (1.0 - smoothstep(0.95, 1.45, world_pos.y)) * is_wall * tex_fade;

	vec2 f_uv = m_uv / vec2(6.0, 12.0);
	vec3 f_nrm_s = texture(facade_nrm, f_uv).xyz * 2.0 - 1.0;
	vec3 f_orm_s = texture(facade_orm, f_uv).rgb;
	vec3 bump = vec3((grit - 0.5) * 0.14 + fine_stucco * 0.8 + rib_dir * 0.22 + f_nrm_s.x * 0.22 * is_wall * tex_fade, (stain - 0.5) * 0.10 - joint * 0.26 - rustication * 0.18 + f_nrm_s.y * 0.22 * is_wall * tex_fade, (grain_detail - 0.5) * 0.14 + fine_stucco * 0.6);
	vec3 w_nrm = normalize(face + bump * 0.50);
	NORMAL = normalize((VIEW_MATRIX * vec4(w_nrm, 0.0)).xyz);

	ALBEDO = base * (patina + block_tint + fine_stucco - drip_streak) * (1.0 - joint * 0.14 - rustication * 0.08 + roof_rib * 0.14) * mix(1.0, f_orm_s.r, is_wall * tex_fade * 0.28);
	ROUGHNESS = clamp(mix(0.58 + 0.14 * grit - 0.10 * stain + (f_orm_s.g - 0.5) * 0.16 * is_wall * tex_fade, 0.30 + 0.14 * stain, roof), 0.24, 0.94);
	SPECULAR = mix(0.46, 0.74, roof) * (1.0 - cloud_mask * 0.55);
	METALLIC = roof * 0.28;
	EMISSION = vec3(0.0);

	if (surface == 0) {
		// Capillary moisture, earthy wall-foot moss & grounded street-level contact AO
		float damp = (1.0 - smoothstep(0.08, 0.85, world_pos.y)) * is_wall;
		ALBEDO *= 1.0 - 0.20 * damp * (0.65 + 0.35 * stain);
		float moss_foot = (1.0 - smoothstep(0.05, 0.65, world_pos.y)) * is_wall * smoothstep(0.45, 0.75, stain);
		ALBEDO *= mix(vec3(1.0), vec3(0.84, 0.90, 0.78), moss_foot * 0.65);
		float foot = (1.0 - smoothstep(0.0, 1.85, world_pos.y)) * is_wall;
		ALBEDO *= 1.0 - 0.24 * foot;
		// Subtle sunlit roof highlight & grime contrast
		ALBEDO *= mix(1.0, 0.94 + 0.12 * stain, roof);
		// Warm nocturnal streetlamp & storefront uplighting along lower Moscow facades
		float street_bounce = (1.0 - smoothstep(0.2, 4.6, world_pos.y)) * is_wall * night_factor;
		EMISSION += vec3(0.19, 0.115, 0.048) * street_bounce * (0.65 + 0.35 * stain);
	} else if (surface == 1) {
		float silt = (grit - 0.5) * 0.14 + (grain_detail - 0.5) * 0.08;
		ALBEDO = base * (patina + silt);
	} else if (surface == 2) {
		float shallow_water = smoothstep(0.66, 0.79, stain * 0.75 + grit * 0.25);
		vec3 wet = base * vec3(0.74, 0.86, 1.00);
		ALBEDO = mix(base * (0.95 + 0.16 * (grit - 0.5)), wet, shallow_water);
		ROUGHNESS = mix(0.86, 0.16, shallow_water);
		SPECULAR = mix(0.22, 0.78, shallow_water);
	}
	ALBEDO *= cloud_tint;
	// Soft RA3 satin specular highlight + creamy sunlit roof/cornice rim sheen
	vec3 sun_n = normalize(sun_dir);
	vec3 view_w = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 half_w = normalize(sun_n + view_w);
	float ndh = max(dot(w_nrm, half_w), 0.0);
	float ndl = smoothstep(-0.10, 0.65, dot(w_nrm, sun_n));
	float soft_spec = pow(ndh, mix(12.0, 22.0, roof)) * mix(0.22, 0.42, roof) * ndl;
	float height_catch = smoothstep(0.4, 3.8, world_pos.y);
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, normalize(VIEW))), 0.0, 1.0), 2.4);
	float sunlit = (1.0 - cloud_mask * 0.85) * sheen_strength;
	ALBEDO += mix(base, sun_tint, 0.55) * rim * (0.10 + 0.16 * ndl * height_catch * sunlit);
	EMISSION += sun_tint * soft_spec * sunlit * (0.55 + 0.45 * height_catch);
}
