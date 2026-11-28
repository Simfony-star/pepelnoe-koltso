shader_type spatial;

varying vec3 v_local;
varying vec3 v_world;
varying vec3 v_local_nrm;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_local = VERTEX;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_local_nrm = NORMAL;
}

void fragment() {
	float is_top = step(0.5, v_local_nrm.y);
	vec2 cloud_uv = v_world.xz * 0.015 + vec2(TIME * 0.0055, TIME * 0.0032);
	float c1 = vnoise(cloud_uv * 4.0);
	float c2 = vnoise(cloud_uv * 7.6 - vec2(TIME * 0.0028, -TIME * 0.0021));
	float cloud_shade = mix(0.93, 1.03, smoothstep(0.28, 0.72, c1 * 0.6 + c2 * 0.4));

	if (is_top > 0.5) {
		vec2 mod_sz = vec2(0.40, 0.22);
		vec2 tile = v_world.xz / mod_sz;
		tile.x += mod(floor(tile.y), 2.0) * 0.5;
		vec2 cell_id = floor(tile);
		vec2 f_tile = fract(tile);
		vec2 grout = min(f_tile, 1.0 - f_tile);
		vec2 aa = max(fwidth(v_world.xz) / mod_sz, vec2(0.001));
		float seam = 1.0 - min(smoothstep(0.0, 0.042 + aa.x, grout.x), smoothstep(0.0, 0.042 + aa.y, grout.y));
		float legible = 1.0 - smoothstep(0.24, 0.58, max(aa.x, aa.y));
		seam = mix(0.12, seam, legible);

		float h = hash12(cell_id);
		float h2 = hash12(cell_id + vec2(13.7, 7.1));
		vec3 stone_a = vec3(0.42, 0.44, 0.46);
		vec3 stone_b = vec3(0.51, 0.50, 0.47);
		vec3 stone_c = vec3(0.35, 0.37, 0.40);
		vec3 stone = mix(stone_a, stone_b, h);
		stone = mix(stone, stone_c, smoothstep(0.76, 0.96, h2) * 0.68);

		float px_size = max(fwidth(v_world.x), fwidth(v_world.z));
		float grain_fade = 1.0 - smoothstep(0.04, 0.18, px_size);
		float speck = (hash12(floor(v_world.xz * 26.0)) - 0.5) * 0.075 * grain_fade + (vnoise(v_world.xz * 11.0) - 0.5) * 0.065;
		stone += vec3(speck);

		float border = max(smoothstep(0.915, 0.942, abs(v_local.x)), smoothstep(0.915, 0.942, abs(v_local.z)));
		vec3 border_col = vec3(0.26, 0.28, 0.30) + vec3(speck * 0.7);
		stone = mix(stone, border_col, border * 0.72);

		vec3 grout_col = vec3(0.13, 0.135, 0.145);
		vec3 col = mix(stone, grout_col, seam) * cloud_shade;

		float bevel_x = (step(0.5, f_tile.x) * 2.0 - 1.0) * (1.0 - smoothstep(0.0, 0.10, grout.x));
		float bevel_z = (step(0.5, f_tile.y) * 2.0 - 1.0) * (1.0 - smoothstep(0.0, 0.10, grout.y));
		float gd_x = vnoise((v_world.xz + vec2(0.03, 0.0)) * 12.0) - vnoise((v_world.xz - vec2(0.03, 0.0)) * 12.0);
		float gd_z = vnoise((v_world.xz + vec2(0.0, 0.03)) * 12.0) - vnoise((v_world.xz - vec2(0.0, 0.03)) * 12.0);
		float nx = bevel_x * 0.28 * legible + gd_x * 0.14 * grain_fade;
		float nz = bevel_z * 0.28 * legible + gd_z * 0.14 * grain_fade;
		vec3 w_nrm = normalize(vec3(nx, 1.0, nz));
		NORMAL = normalize((VIEW_MATRIX * vec4(w_nrm, 0.0)).xyz);

		ALBEDO = col;
		ROUGHNESS = mix(0.66, 0.92, seam);
		SPECULAR = mix(0.42, 0.16, seam);
	} else {
		float jx = fract((v_world.x + v_world.z) * 2.5);
		float vseam = 1.0 - smoothstep(0.0, 0.05, min(jx, 1.0 - jx));
		float bot_ao = smoothstep(-0.046, 0.02, v_local.y);
		vec3 curb_col = vec3(0.24, 0.25, 0.27) * (0.72 + 0.28 * bot_ao) * (1.0 - vseam * 0.28) * cloud_shade;
		ALBEDO = curb_col;
		ROUGHNESS = 0.78;
		SPECULAR = 0.30;
	}
}
