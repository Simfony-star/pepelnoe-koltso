shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 ring_color : source_color = vec3(0.28, 0.72, 1.0);

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	if (r > 1.0) {
		discard;
	}
	float ang = atan(q.y, q.x);
	float outer = exp(-pow((r - 0.84) * 26.0, 2.0));
	float inner = exp(-pow((r - 0.68) * 32.0, 2.0)) * 0.28;
	float ticks = smoothstep(0.35, 0.85, cos(ang * 4.0 + TIME * 2.2)) * exp(-pow((r - 0.84) * 16.0, 2.0)) * 0.55;
	float aura = (1.0 - smoothstep(0.60, 0.96, r)) * 0.10;
	float pulse = 0.88 + 0.12 * sin(TIME * 4.5);
	float mask = (outer + inner + ticks + aura) * pulse;
	if (mask < 0.005) {
		discard;
	}
	ALBEDO = ring_color * mask;
}
