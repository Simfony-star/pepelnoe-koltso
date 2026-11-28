shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform bool rect_shape = false;
uniform float darkness : hint_range(0.0, 1.0) = 0.58;

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float ao = 0.0;
	if (rect_shape) {
		float d = length(max(abs(q) - vec2(0.58), vec2(0.0))) / 0.42;
		ao = pow(clamp(1.0 - d, 0.0, 1.0), 1.85);
	} else {
		float r2 = dot(q, q);
		ao = exp(-r2 * 2.75) * smoothstep(1.0, 0.55, sqrt(r2));
	}
	if (ao * darkness < 0.004) {
		discard;
	}
	ALBEDO = vec3(0.02, 0.035, 0.04);
	ALPHA = ao * darkness;
}
