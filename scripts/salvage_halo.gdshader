shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

// Additive view-aligned luminous aura for active lithium battery pallets.
varying vec3 v_col;
varying float v_alpha;
varying float v_phase;

void vertex() {
	vec3 raw = COLOR.rgb;
	v_col = mix(pow((raw + vec3(0.055)) / 1.055, vec3(2.4)), raw / 12.92, lessThan(raw, vec3(0.04045)));
	v_alpha = COLOR.a;
	vec3 world_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	v_phase = world_origin.x * 0.73 + world_origin.z * 0.59;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 center_view = (VIEW_MATRIX * vec4(world_origin, 1.0)).xyz;
	center_view.xy += VERTEX.xy * vec2(sx, sy);
	center_view.z += 0.16;
	POSITION = PROJECTION_MATRIX * vec4(center_view, 1.0);
}

void fragment() {
	if (v_alpha <= 0.01) {
		discard;
	}
	vec2 q = UV * 2.0 - 1.0;
	float r2 = dot(q, q);
	if (r2 >= 1.0) {
		discard;
	}
	float core = exp(-7.2 * r2);
	float halo = pow(max(0.0, 1.0 - r2), 2.35) * 0.54;
	float streak = exp(-28.0 * q.y * q.y) * exp(-3.4 * q.x * q.x) * 0.30;
	float pulse = 0.76 + 0.24 * sin(TIME * 3.1 + v_phase);
	ALBEDO = v_col * (core + halo + streak) * pulse * v_alpha;
}
