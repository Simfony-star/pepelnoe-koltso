shader_type spatial;
render_mode cull_disabled;

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool has_albedo_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);
uniform bool has_normal_tex = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_depth : hint_range(0.0, 2.0) = 0.5;
uniform bool use_vertex_color = false;
uniform bool vertex_color_srgb = true;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.2;
uniform float roughness_val : hint_range(0.04, 1.0) = 0.55;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;
uniform bool has_emission_tex = false;
uniform sampler2D emission_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform int emission_op = 0;

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec3 col = albedo_color.rgb;
	if (has_albedo_tex) {
		col *= texture(albedo_tex, uv).rgb;
	}
	if (use_vertex_color) {
		vec3 vc = COLOR.rgb;
		if (vertex_color_srgb) {
			vc = mix(pow((vc + vec3(0.055)) / 1.055, vec3(2.4)), vc / 12.92, lessThan(vc, vec3(0.04045)));
		}
		col *= vc;
	}
	float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = max(mix(vec3(lum), col, 1.08), vec3(0.0));
	ALBEDO = col;
	if (has_normal_tex) {
		NORMAL_MAP = texture(normal_tex, uv).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}
	METALLIC = 0.0;
	ROUGHNESS = roughness_val;
	SPECULAR = 0.5;
	vec3 em = emission_color;
	if (has_emission_tex) {
		vec3 em_t = texture(emission_tex, uv).rgb;
		em = (emission_op == 1) ? (emission_color * em_t) : (emission_color + em_t);
	}
	EMISSION = em * emission_energy;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = ndl * ATTENUATION;
	float band_mid = smoothstep(-0.04, 0.08, lit);
	float band_hi = smoothstep(0.32, 0.44, lit);
	vec3 shade = mix(vec3(0.03, 0.04, 0.08), vec3(0.16, 0.17, 0.20), band_mid);
	shade = mix(shade, vec3(0.31, 0.30, 0.28), band_hi);
	shade *= mix(1.0, 0.88, metallic_val * (1.0 - band_hi));
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += LIGHT_COLOR * shade;
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR * smoothstep(0.02, 0.16, lit) * 0.16;
	}

	vec3 h_vec = normalize(VIEW + LIGHT);
	float spec_pow = mix(24.0, 96.0, 1.0 - ROUGHNESS);
	float spec_raw = pow(max(dot(NORMAL, h_vec), 0.0), spec_pow) * ATTENUATION * step(0.04, ndl);
	float spec_step = smoothstep(0.56, 0.68, spec_raw);
	float spec_gain = mix(0.06, 0.26, clamp(metallic_val * 0.65 + (1.0 - ROUGHNESS) * 0.35, 0.0, 1.0));
	vec3 spec_tint = mix(vec3(1.0), max(ALBEDO * 1.4, vec3(0.35)), metallic_val * 0.55);
	SPECULAR_LIGHT += LIGHT_COLOR * spec_tint * spec_step * spec_gain;

	if (LIGHT_IS_DIRECTIONAL) {
		float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.2);
		float rim_mask = smoothstep(0.46, 0.58, fresnel) * smoothstep(-0.15, 0.25, ndl) * clamp(ATTENUATION + 0.25, 0.0, 1.0);
		SPECULAR_LIGHT += LIGHT_COLOR * mix(vec3(1.0), ALBEDO, 0.35) * rim_mask * 0.18;
	}
}
