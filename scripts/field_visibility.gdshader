shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D coverage_mask : repeat_disable, filter_linear;
uniform float field_span = 96.0;
uniform float mask_texel = 0.0104167;
uniform bool gl_depth = true;
uniform vec4 remembered_ink : source_color = vec4(0.075, 0.112, 0.138, 1.0);
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;

const float FAR_CLEAR = 1e-6;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	float ndc_z = gl_depth ? depth * 2.0 - 1.0 : depth;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, ndc_z, 1.0);
	vec3 world = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	vec2 uv = world.xz / field_span + vec2(0.5);
	vec2 margin = min(uv, vec2(1.0) - uv) * field_span;
	float inside = smoothstep(-2.1, 0.1, min(margin.x, margin.y));
	vec2 d = vec2(mask_texel * 0.92);
	vec2 state = (
		textureLod(coverage_mask, uv, 0.0).rg * 0.40 +
		textureLod(coverage_mask, uv + vec2(d.x, d.y), 0.0).rg * 0.15 +
		textureLod(coverage_mask, uv + vec2(-d.x, d.y), 0.0).rg * 0.15 +
		textureLod(coverage_mask, uv + vec2(d.x, -d.y), 0.0).rg * 0.15 +
		textureLod(coverage_mask, uv + vec2(-d.x, -d.y), 0.0).rg * 0.15
	) * inside;

	// Subtle drifting ash-cloud mist curling softly along moving fog edges
	vec2 m_uv = world.xz * 0.062 + vec2(TIME * 0.032, TIME * 0.018);
	float mist = noise2(m_uv) * 0.65 + noise2(m_uv * 2.15 - vec2(TIME * 0.022, -TIME * 0.014)) * 0.35;
	float edge_wisp = (mist - 0.5) * 0.18;
	float edge_r = 4.0 * state.r * (1.0 - state.r);
	float edge_g = 4.0 * state.g * (1.0 - state.g);

	float visible = smoothstep(0.04, 0.92, clamp(state.r + edge_wisp * edge_r, 0.0, 1.0));
	float mapped = smoothstep(0.06, 0.92, clamp(state.g + edge_wisp * edge_g, 0.0, 1.0));

	vec3 shroud_col = mix(vec3(0.014, 0.022, 0.028), vec3(0.055, 0.072, 0.088), mist * smoothstep(-6.0, 4.0, min(margin.x, margin.y)));
	vec3 ink = mix(remembered_ink.rgb, vec3(0.105, 0.148, 0.215), night_factor) * (0.90 + 0.20 * mist);
	ALBEDO = mix(shroud_col, ink, mapped);
	ALPHA = depth < FAR_CLEAR ? 0.0 : mix(1.0, mix(0.58, 0.44, night_factor), mapped) * (1.0 - visible);
}
