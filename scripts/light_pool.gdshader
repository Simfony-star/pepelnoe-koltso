shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 light_col : source_color = vec3(1.0, 0.64, 0.32);
uniform float intensity : hint_range(0.0, 3.0) = 1.0;

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r2 = dot(d, d);
	float falloff = pow(clamp(1.0 - r2, 0.0, 1.0), 2.2);
	float core = pow(clamp(1.0 - r2 * 2.8, 0.0, 1.0), 2.0) * 0.45;
	ALBEDO = light_col * (falloff + core) * intensity;
	ALPHA = clamp(falloff, 0.0, 1.0);
}
