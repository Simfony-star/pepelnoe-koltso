shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_front, fog_disabled, shadows_disabled;

// True 3D depth-projected twin automotive headlight shader for gl_compatibility.
// Conforms seamlessly to streets, bridges, base slabs, craters, walls, and units
// with zero polygon edges, zero wall bleed, and no 8-light WebGL object cap.

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform bool gl_depth = true;
uniform float night_intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec3 outer_tint : source_color = vec3(0.58, 0.96, 0.88);
uniform vec3 core_tint : source_color = vec3(0.95, 1.0, 0.98);

// x = left_x, y = right_x, z = lamp_y, w = lamp_z (vehicle local space, +Z forward)
uniform vec4 lamp_pos_lr = vec4(-0.48, 0.48, 0.54, 0.94);
// x = range, y = spread_x, z = spread_y, w = per_lamp_gain
uniform vec4 beam_shape = vec4(7.2, 0.28, 0.19, 0.68);
uniform vec3 box_half = vec3(2.8, 1.6, 4.2);
uniform vec3 box_center = vec3(0.0, 0.2, 4.4);

varying vec3 v_origin;
varying vec3 v_inv_x;
varying vec3 v_inv_y;
varying vec3 v_inv_z;

void vertex() {
	vec3 ax = MODEL_MATRIX[0].xyz;
	vec3 ay = MODEL_MATRIX[1].xyz;
	vec3 az = MODEL_MATRIX[2].xyz;
	v_origin = MODEL_MATRIX[3].xyz;
	v_inv_x = ax / max(dot(ax, ax), 1e-6);
	v_inv_y = ay / max(dot(ay, ay), 1e-6);
	v_inv_z = az / max(dot(az, az), 1e-6);
}

void fragment() {
	if (night_intensity <= 0.005) {
		discard;
	}
	float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	if (depth < 1e-6) {
		discard;
	}
	float ndc_z = gl_depth ? depth * 2.0 - 1.0 : depth;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, ndc_z, 1.0);
	vec3 surf_world = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;

	vec3 rel = surf_world - v_origin;
	vec3 p = vec3(dot(rel, v_inv_x), dot(rel, v_inv_y), dot(rel, v_inv_z));
	vec3 b = abs(p - box_center) - box_half;
	if (max(b.x, max(b.y, b.z)) > 0.0) {
		discard;
	}

	vec3 nw = cross(dFdx(surf_world), dFdy(surf_world));
	if (dot(nw, INV_VIEW_MATRIX[2].xyz) < 0.0) {
		nw = -nw;
	}
	vec3 n_world = normalize(nw + vec3(0.0, 1e-6, 0.0));
	vec3 n_local = normalize(vec3(dot(n_world, v_inv_x), dot(n_world, v_inv_y), dot(n_world, v_inv_z)));

	float reach = beam_shape.x;
	float spread_x = beam_shape.y;
	float spread_y = beam_shape.z;
	float gain = beam_shape.w;
	float ly = lamp_pos_lr.z;
	float lz = lamp_pos_lr.w;

	float total_flood = 0.0;
	float total_core = 0.0;
	for (int i = 0; i < 2; i++) {
		float lx = (i == 0) ? lamp_pos_lr.x : lamp_pos_lr.y;
		vec3 orig = vec3(lx, ly, lz);
		vec3 d = p - orig;
		float fwd = d.z;
		if (fwd > 0.02 && fwd < reach) {
			float splay = clamp(lx, -1.0, 1.0) * 0.055;
			float cx = lx + splay * fwd;
			float cy = ly - 0.112 * fwd;
			float rx = 0.12 + fwd * spread_x;
			float ry = 0.11 + fwd * spread_y;
			float dx = (p.x - cx) / rx;
			float dy = (p.y - cy) / ry;
			float r2 = dx * dx + dy * dy;
			float upper_cut = smoothstep(1.10, 0.18, dy);
			float t = fwd / reach;
			float near_in = smoothstep(0.02, 0.26, fwd);
			float far_out = 1.0 - smoothstep(0.45, 0.98, t);
			float dist_curve = near_in * mix(1.0, 0.38, t) * far_out * far_out;
			vec3 to_lamp = normalize(-d);
			float facing = smoothstep(-0.05, 0.08, dot(n_local, to_lamp));
			float wall_boost = 1.0 + 0.45 * max(0.0, -n_local.z);
			float w = dist_curve * upper_cut * facing * wall_boost * gain;
			total_flood += exp(-1.80 * r2) * w;
			total_core += exp(-6.20 * r2) * w;
		}
	}

	vec3 edge_f = smoothstep(vec3(0.0), vec3(0.32, 0.24, 0.42), box_half - abs(p - box_center));
	float box_fade = edge_f.x * edge_f.y * edge_f.z;
	vec3 light_rgb = (outer_tint * total_flood * 0.52 + core_tint * total_core * 0.46) * box_fade * night_intensity;
	if (max(light_rgb.r, max(light_rgb.g, light_rgb.b)) < 0.002) {
		discard;
	}
	ALBEDO = light_rgb;
}
