shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform float cloud_strength : hint_range(0.0, 1.0) = 1.0;
uniform float night_glow : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_pos;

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
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.28;

	// Synchronized drifting cumulus cloud shadows matching weathered.gdshader
	vec2 cloud_drift = vec2(TIME * 2.6, TIME * 1.45);
	vec2 w_rot = vec2(world_pos.x * 0.80 - world_pos.z * 0.60, world_pos.x * 0.60 + world_pos.z * 0.80);
	vec2 p_cloud = (w_rot + cloud_drift) * vec2(0.042, 0.068);
	float cn1 = vnoise(p_cloud);
	float cn2 = vnoise(p_cloud * 2.2 + vec2(3.7, -2.9) - cloud_drift * 0.015);
	float cn3 = vnoise(p_cloud * 4.5 + vec2(-1.8, 5.4));
	float cloud_raw = cn1 * 0.62 + cn2 * 0.28 + cn3 * 0.10;
	float cloud_mask = smoothstep(0.45, 0.59, cloud_raw) * cloud_strength;
	vec3 cloud_tint = mix(vec3(1.07, 1.04, 0.98), vec3(0.70, 0.78, 0.92), cloud_mask);

	float glow_mask = COLOR.a;
	ALBEDO = tex.rgb * COLOR.rgb * cloud_tint;
	ROUGHNESS = mix(0.76, 0.34, glow_mask);
	SPECULAR = mix(0.28, 0.60, glow_mask);
	EMISSION = tex.rgb * COLOR.rgb * glow_mask * (0.14 + 0.95 * night_glow);
}
