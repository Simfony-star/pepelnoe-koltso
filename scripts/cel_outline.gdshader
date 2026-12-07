shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, fog_disabled, shadows_disabled;

uniform vec4 outline_color : source_color = vec4(0.06, 0.08, 0.12, 1.0);
uniform float outline_px : hint_range(0.5, 5.0) = 1.75;
uniform float world_max : hint_range(0.01, 0.25) = 0.042;

void vertex() {
	vec3 view_pos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	view_pos.z -= 0.004;
	vec3 view_nrm = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	vec4 clip_pos = PROJECTION_MATRIX * vec4(view_pos, 1.0);
	vec4 clip_cap = PROJECTION_MATRIX * vec4(view_pos + view_nrm * world_max, 1.0);
	vec2 clip_nrm = normalize((PROJECTION_MATRIX * vec4(view_nrm, 0.0)).xy + vec2(1e-5));
	vec2 px_offset = clip_nrm * (outline_px * 2.0 / VIEWPORT_SIZE) * clip_pos.w;
	float cap_len = length(clip_cap.xy - clip_pos.xy);
	float px_len = length(px_offset);
	if (px_len > cap_len && px_len > 1e-6) {
		px_offset *= cap_len / px_len;
	}
	clip_pos.xy += px_offset;
	POSITION = clip_pos;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
