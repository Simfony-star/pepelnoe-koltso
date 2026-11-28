shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec2 ray_dir = vec2(0.56, 0.83);
uniform vec3 ray_color = vec3(1.0, 0.94, 0.80);
uniform float ray_intensity : hint_range(0.0, 0.5) = 0.24;
uniform vec2 cam_offset = vec2(0.0);
uniform float phase_shift = 1.15;

void fragment() {
	vec2 d = normalize(ray_dir);
	vec2 n = vec2(-d.y, d.x);
	vec2 p = (UV - vec2(0.5)) * vec2(1.7777, 1.0);
	float along = dot(p, d);
	float across = dot(p, n) + dot(cam_offset * 0.012, n);

	float drift = TIME * 0.055;
	float b1 = pow(clamp(0.5 + 0.5 * sin(across * 4.6 - drift * 1.6 + phase_shift), 0.0, 1.0), 1.8);
	float b2 = pow(clamp(0.5 + 0.5 * sin(across * 8.4 + drift * 1.0 + 2.3), 0.0, 1.0), 2.5);
	float b3 = pow(clamp(0.5 + 0.5 * cos(across * 2.8 - drift * 0.7 + 0.7), 0.0, 1.0), 1.6);
	float shafts = b1 * 0.52 + b2 * 0.28 + b3 * 0.20;

	float len_fade = smoothstep(-0.92, -0.15, along) * (1.0 - smoothstep(0.15, 0.92, along));
	float edge_x = smoothstep(0.0, 0.08, UV.x) * (1.0 - smoothstep(0.60, 0.78, UV.x));
	float edge_y = smoothstep(0.0, 0.08, UV.y) * (1.0 - smoothstep(0.86, 0.99, UV.y));
	float swell = mix(0.18, 1.0, smoothstep(0.18, 0.82, 0.5 + 0.5 * (sin(TIME * 0.28 + phase_shift) * 0.76 + 0.24 * cos(TIME * 0.13 + across * 1.2))));

	float strength = shafts * len_fade * edge_x * edge_y * swell * ray_intensity;
	COLOR = vec4(ray_color * strength, strength);
}
