shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

// Volumetric 3D air cones, physical headlamp lens flares + anamorphic streak,
// ruby rear tail-lights, and soft radial ground halos.

uniform bool radial_pool = false;
uniform float night_intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec3 outer_tint : source_color = vec3(0.58, 0.96, 0.88);
uniform vec3 core_tint : source_color = vec3(0.96, 1.0, 0.99);

varying float v_mode;
varying float v_gain;

void vertex() {
	v_mode = COLOR.a;
	v_gain = COLOR.r;
}

void fragment() {
	if (night_intensity <= 0.005) {
		discard;
	}
	vec3 rgb = vec3(0.0);
	if (radial_pool || v_mode < 0.25) {
		vec2 q = UV * 2.0 - 1.0;
		float r2 = dot(q, q);
		float edge_fade = smoothstep(1.0, 0.35, r2);
		float soft = pow(max(0.0, 1.0 - r2), 2.2);
		float center = exp(-4.5 * r2) * 0.35 * edge_fade;
		rgb = (outer_tint * soft * 0.36 + core_tint * center * 0.22) * (radial_pool ? 1.0 : v_gain);
	} else if (v_mode < 0.55) {
		float u = UV.x * 2.0 - 1.0;
		float v = UV.y;
		float lat_haze = pow(max(0.0, 1.0 - u * u), 1.85);
		float lat_axis = exp(-7.2 * u * u);
		float len_fade = smoothstep(0.0, 0.04, v) * pow(1.0 - smoothstep(0.04, 0.98, v), 2.05);
		rgb = (outer_tint * lat_haze * 0.30 + core_tint * lat_axis * 0.44) * len_fade * v_gain;
	} else if (v_mode < 0.85) {
		vec2 q = UV * 2.0 - 1.0;
		float r2 = dot(q, q);
		float bulb = exp(-9.0 * r2);
		float halo = exp(-2.6 * r2) * smoothstep(1.0, 0.62, length(q));
		float streak = exp(-32.0 * q.y * q.y) * exp(-2.4 * q.x * q.x);
		rgb = (core_tint * (bulb * 1.45 + streak * 0.52) + outer_tint * halo * 0.62) * v_gain;
	} else {
		vec2 q = UV * 2.0 - 1.0;
		float r2 = dot(q, q);
		float bulb = exp(-8.2 * r2) * smoothstep(1.0, 0.58, length(q));
		rgb = vec3(1.0, 0.16, 0.12) * bulb * v_gain * 1.25;
	}
	rgb *= night_intensity;
	if (max(rgb.r, max(rgb.g, rgb.b)) < 0.0005) {
		discard;
	}
	ALBEDO = rgb;
}
