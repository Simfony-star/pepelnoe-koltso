shader_type spatial;
render_mode specular_schlick_ggx;

uniform int theme_id = 0; // 0 = Komsomolskaya (warm marble), 1 = Mayakovskaya (cool steel & slate), 2 = GOST-74 (1974 archive olive-ochre terrazzo + brass)
uniform float wetness = 0.25;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world_pos.xz;
	vec2 tile_uv = fract(uv * 1.35);
	vec2 tile_id = floor(uv * 1.35);
	float checker = mod(tile_id.x + tile_id.y, 2.0);
	float seam = smoothstep(0.03, 0.0, min(min(tile_uv.x, 1.0 - tile_uv.x), min(tile_uv.y, 1.0 - tile_uv.y)));

	float vein = noise2(uv * 0.65 + vec2(noise2(uv * 1.4) * 1.6));
	float grit = noise2(uv * 4.5) * 0.06;

	vec3 col_a = theme_id == 0 ? vec3(0.46, 0.36, 0.33) : (theme_id == 2 ? vec3(0.37, 0.40, 0.31) : vec3(0.32, 0.36, 0.42));
	vec3 col_b = theme_id == 0 ? vec3(0.36, 0.33, 0.32) : (theme_id == 2 ? vec3(0.30, 0.33, 0.26) : vec3(0.25, 0.28, 0.34));
	float border_ring = (mod(tile_id.x, 4.0) < 0.5 || mod(tile_id.y, 4.0) < 0.5) ? 1.0 : 0.0;
	vec3 col = mix(col_a, col_b, checker * 0.72);
	if (theme_id == 0) {
		col = mix(col, vec3(0.32, 0.19, 0.18), border_ring * 0.28);
	} else if (theme_id == 2) {
		col = mix(col, vec3(0.56, 0.43, 0.22), border_ring * 0.34);
	}
	col += vec3(vein * 0.065 - grit);

	col = mix(col, vec3(0.08, 0.09, 0.10), seam * 0.65);

	float puddle = smoothstep(0.58, 0.78, noise2(uv * 0.28 + vec2(3.1, 7.4))) * wetness;
	ALBEDO = col * (1.0 - puddle * 0.22);
	ROUGHNESS = clamp(mix(theme_id == 0 ? 0.34 : (theme_id == 2 ? 0.38 : 0.46), 0.12, puddle), 0.1, 0.85);
	SPECULAR = mix(0.48, 0.85, puddle);
	METALLIC = theme_id == 1 ? 0.12 : (theme_id == 2 ? 0.08 : 0.04);
}
