shader_type spatial;
render_mode cull_disabled;

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool has_albedo_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform bool use_vertex_color = false;
uniform bool vertex_color_srgb = true;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.2;
uniform float roughness_val : hint_range(0.04, 1.0) = 0.55;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;

void fragment() {
	vec3 col = albedo_color.rgb;
	if (has_albedo_tex) {
		col *= texture(albedo_tex, UV * uv_scale).rgb;
	}
	if (use_vertex_color) {
		vec3 vc = COLOR.rgb;
		if (vertex_color_srgb) {
			vc = mix(pow((vc + vec3(0.055)) / 1.055, vec3(2.4)), vc / 12.92, lessThan(vc, vec3(0.04045)));
		}
		col *= vc;
	}
	float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = max(mix(vec3(lum), col, 1.14), vec3(0.0));
	ALBEDO = col;
	METALLIC = metallic_val;
	ROUGHNESS = roughness_val;
	SPECULAR = 0.5;
	EMISSION = emission_color * emission_energy;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = ndl * ATTENUATION;
	float band_mid = smoothstep(-0.06, 0.05, lit);
	float band_hi = smoothstep(0.32, 0.42, lit);
	vec3 shade = mix(vec3(0.12, 0.16, 0.28), vec3(0.68, 0.70, 0.76), band_mid);
	shade = mix(shade, vec3(1.12, 1.08, 1.00), band_hi);
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * shade * 0.95;
	} else {
		DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * smoothstep(0.02, 0.16, lit) * 0.72;
	}

	vec3 h_vec = normalize(VIEW + LIGHT);
	float spec_pow = mix(18.0, 72.0, 1.0 - ROUGHNESS);
	float spec_raw = pow(max(dot(NORMAL, h_vec), 0.0), spec_pow) * ATTENUATION * step(0.02, ndl);
	float spec_step = smoothstep(0.36, 0.44, spec_raw);
	float spec_gain = mix(0.18, 0.68, clamp(METALLIC * 0.8 + (1.0 - ROUGHNESS) * 0.45, 0.0, 1.0));
	SPECULAR_LIGHT += LIGHT_COLOR * spec_step * spec_gain;

	if (LIGHT_IS_DIRECTIONAL) {
		float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
		float rim_mask = smoothstep(0.42, 0.54, fresnel) * smoothstep(-0.15, 0.25, ndl) * clamp(ATTENUATION + 0.25, 0.0, 1.0);
		SPECULAR_LIGHT += LIGHT_COLOR * mix(vec3(1.0), ALBEDO, 0.35) * rim_mask * 0.34;
	}
}
