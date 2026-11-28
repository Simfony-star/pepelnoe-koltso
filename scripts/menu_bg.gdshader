shader_type canvas_item;

uniform vec2 view_size = vec2(1280.0, 720.0);
uniform vec2 tex_size = vec2(1376.0, 768.0);
uniform vec2 parallax = vec2(0.0, 0.0);
uniform float victory_tint = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * noise(p);
		p = p * 2.04 + vec2(13.7, 7.3);
		amp *= 0.5;
	}
	return v;
}

float fire_plume(vec2 uv, vec2 src, vec2 spread, float t, float seed) {
	vec2 d = uv - src;
	float rise = clamp(-d.y / spread.y, 0.0, 1.0);
	if (d.y > 0.04 || d.y < -spread.y) return 0.0;
	float drift = rise * 0.095 + sin(rise * 5.0 - t * 1.5 + seed) * 0.020 * rise;
	float width = spread.x * (0.40 + rise * 2.10);
	float radial = exp(-pow((d.x - drift) / width, 2.0));
	float vert = smoothstep(0.04, -0.025, d.y) * (1.0 - smoothstep(0.58, 1.0, rise));
	float n1 = fbm(vec2(uv.x * 6.5 - t * 0.24 + seed, uv.y * 5.5 + t * 0.78));
	float n2 = fbm(vec2(uv.x * 13.5 - t * 0.36 + seed * 2.1, uv.y * 11.0 + t * 1.25));
	return radial * vert * smoothstep(0.26, 0.76, n1 * 0.62 + n2 * 0.38);
}

void fragment() {
	float cover = max(view_size.x / max(1.0, tex_size.x), view_size.y / max(1.0, tex_size.y));
	float breathe = 1.034 + 0.012 * sin(TIME * 0.42);
	vec2 draw_sz = tex_size * cover * breathe;
	vec2 drift = vec2(sin(TIME * 0.27) * 9.0, cos(TIME * 0.21) * 5.0) + parallax;
	vec2 draw_pos = (view_size - draw_sz) * 0.5 + drift;
	vec2 px = UV * view_size;
	vec2 uv = (px - draw_pos) / draw_sz;
	vec2 safe_uv = clamp(uv, vec2(0.001), vec2(0.999));

	vec3 base = texture(TEXTURE, safe_uv).rgb;
	float lum = dot(base, vec3(0.30, 0.52, 0.18));

	// --- 1. STRICT MASKS (ZERO DISTORTION ON ARCHITECTURE!) ---
	float kremlin_fire = smoothstep(0.45, 0.50, uv.x) * (1.0 - smoothstep(0.76, 0.81, uv.x))
		* smoothstep(0.38, 0.43, uv.y) * (1.0 - smoothstep(0.60, 0.65, uv.y));
	float scooter_fire = smoothstep(0.58, 0.61, uv.x) * (1.0 - smoothstep(0.66, 0.69, uv.x))
		* smoothstep(0.68, 0.72, uv.y) * (1.0 - smoothstep(0.82, 0.85, uv.y));
	float fire_zone = clamp(kremlin_fire + scooter_fire, 0.0, 1.0);
	float puddle_zone = smoothstep(0.52, 0.57, uv.x) * (1.0 - smoothstep(0.81, 0.87, uv.x))
		* smoothstep(0.82, 0.85, uv.y) * (1.0 - smoothstep(0.96, 0.99, uv.y));

	float warmth = clamp((base.r - base.b * 1.45) * 2.0, 0.0, 1.0) * smoothstep(0.52, 0.88, base.r);
	float fire_mask = warmth * fire_zone;

	float greenness = smoothstep(0.025, 0.085, base.g - max(base.r * 1.04, base.b * 1.12)) * smoothstep(0.11, 0.28, base.g);
	float foliage_region = smoothstep(0.26, 0.34, uv.x) * smoothstep(0.50, 0.58, uv.y);
	float not_basil = 1.0 - (smoothstep(0.75, 0.78, uv.x) * (1.0 - smoothstep(0.62, 0.68, uv.y)));
	float foliage_mask = greenness * foliage_region * not_basil;
	float fg_grass_mask = foliage_mask * smoothstep(0.72, 0.80, uv.y);
	float tree_mask = foliage_mask * (1.0 - smoothstep(0.74, 0.82, uv.y));

	// --- 2. WIND SWAY FOR FOREGROUND FERNS/GRASS & MIDGROUND TREES ---
	float gust = sin(TIME * 1.8 + uv.x * 5.0) * 0.5 + 0.5;
	float grass_wave = sin(TIME * 2.9 + uv.x * 22.0 + uv.y * 8.0) * 0.65
		+ sin(TIME * 5.4 + uv.x * 44.0 - uv.y * 12.0) * 0.35;
	float grass_amp = (0.0032 + 0.0028 * gust) * (1.0 - smoothstep(0.93, 1.0, uv.y));
	vec2 grass_offset = vec2(grass_wave * grass_amp, abs(grass_wave) * grass_amp * 0.18) * fg_grass_mask;

	float tree_wave = sin(TIME * 2.1 + uv.x * 16.0 - uv.y * 8.0) * 0.65
		+ sin(TIME * 4.2 + uv.x * 34.0 + uv.y * 16.0) * 0.35;
	float tree_amp = 0.0024 + 0.0018 * gust;
	vec2 tree_offset = vec2(tree_wave * tree_amp, cos(TIME * 2.7 + uv.x * 20.0) * tree_amp * 0.25) * tree_mask;

	// --- 3. FLAME TURBULENCE (KREMLIN + LIVELY CLOSE-UP SCOOTER FLAME!) ---
	float flame_n1 = fbm(vec2(uv.x * 26.0, uv.y * 20.0 + TIME * 3.3));
	float flame_n2 = fbm(vec2(uv.x * 46.0 - TIME * 1.2, uv.y * 34.0 + TIME * 5.1));
	float scooter_n1 = fbm(vec2(uv.x * 20.0, uv.y * 16.0 + TIME * 4.6));
	float scooter_n2 = fbm(vec2(uv.x * 38.0 - TIME * 1.6, uv.y * 28.0 + TIME * 6.8));
	float k_weight = (warmth * kremlin_fire) * (warmth * kremlin_fire);
	float s_warmth = clamp((base.r - base.b * 1.15) * 2.1, 0.0, 1.0) * smoothstep(0.32, 0.72, base.r);
	float s_weight = s_warmth * scooter_fire;
	vec2 kremlin_offset = vec2((flame_n1 - 0.5) * 0.009, (flame_n2 - 0.30) * 0.018) * k_weight;
	vec2 scooter_offset = vec2((scooter_n1 - 0.5) * 0.024 + sin(TIME * 9.5 + uv.y * 36.0) * 0.008, (scooter_n2 - 0.22) * 0.044) * s_weight;
	vec2 fire_offset = kremlin_offset + scooter_offset;

	// --- 4. PUDDLE WATER RIPPLES ---
	float not_grass = 1.0 - smoothstep(0.02, 0.10, base.g - max(base.r, base.b));
	float puddle_mask = clamp((smoothstep(0.24, 0.43, lum) * 0.85 + warmth * 0.9) * not_grass * puddle_zone, 0.0, 1.0);
	float wave_n = fbm(vec2(uv.x * 16.0, uv.y * 55.0 - TIME * 1.8));
	float ripple_x = (sin(uv.y * 230.0 - TIME * 5.6 + wave_n * 7.0) * 0.0075 + (wave_n - 0.5) * 0.010) * puddle_mask;
	float ripple_y = cos(uv.x * 95.0 + uv.y * 140.0 - TIME * 4.2) * 0.005 * puddle_mask;

	vec2 sample_uv = clamp(uv + fire_offset + grass_offset + tree_offset + vec2(ripple_x * 0.35, 0.0), vec2(0.001), vec2(0.999));
	vec3 col = texture(TEXTURE, sample_uv).rgb;

	col *= 1.0 + (grass_wave * fg_grass_mask + tree_wave * tree_mask) * 0.07;

	// --- 5. CRACKLING FLAMES & RISING TONGUES ---
	float flicker = 0.80 + 0.28 * flame_n1 + 0.18 * sin(TIME * 7.5 + uv.x * 19.0);
	float col_warmth = clamp((col.r - col.b * 1.35) * 1.9, 0.0, 1.0) * smoothstep(0.46, 0.86, col.r);
	float live_fire = col_warmth * fire_zone;
	col += vec3(0.48, 0.19, 0.02) * live_fire * (flicker - 0.54);

	float tongue = 0.0;
	vec2 fires[6];
	fires[0] = vec2(0.525, 0.535);
	fires[1] = vec2(0.595, 0.495);
	fires[2] = vec2(0.642, 0.455);
	fires[3] = vec2(0.626, 0.588);
	fires[4] = vec2(0.728, 0.515);
	fires[5] = vec2(0.634, 0.790);
	for (int i = 0; i < 6; i++) {
		vec2 d = uv - fires[i];
		float rise = clamp(-d.y / 0.090, 0.0, 1.0);
		float w = (i == 5 ? 0.018 : 0.022) * (1.0 - rise * 0.65);
		float sway = (flame_n2 - 0.5) * 0.024 * rise;
		float shape = exp(-pow((d.x - sway) / w, 2.0)) * smoothstep(0.014, -0.005, d.y) * (1.0 - rise);
		tongue += shape * smoothstep(0.32, 0.76, flame_n2);
	}
	col += vec3(1.0, 0.48, 0.09) * clamp(tongue, 0.0, 1.0) * 0.72;

	// Dedicated roaring multi-tongue close-up fire on the burning scooter battery!
	float s_tongue = 0.0;
	float s_core = 0.0;
	vec2 sfires[2];
	sfires[0] = vec2(0.625, 0.818);
	sfires[1] = vec2(0.646, 0.808);
	for (int j = 0; j < 2; j++) {
		vec2 d = uv - sfires[j];
		float h_max = j == 0 ? 0.115 : 0.135;
		float rise = clamp(-d.y / h_max, 0.0, 1.0);
		float w = (j == 0 ? 0.024 : 0.022) * (1.0 - rise * 0.72);
		float sway = (scooter_n2 - 0.5) * 0.032 * rise + sin(TIME * 8.5 + float(j) * 2.1 + rise * 7.0) * 0.010 * rise;
		float shape = exp(-pow((d.x - sway) / w, 2.0)) * smoothstep(0.012, -0.006, d.y) * (1.0 - rise);
		float mask = shape * smoothstep(0.24, 0.74, scooter_n2 * 0.65 + scooter_n1 * 0.35);
		s_tongue += mask;
		s_core += shape * (1.0 - smoothstep(0.0, 0.45, rise)) * smoothstep(0.30, 0.78, scooter_n1);
	}
	col += vec3(1.0, 0.44, 0.06) * clamp(s_tongue, 0.0, 1.0) * 0.85;
	col += vec3(1.0, 0.92, 0.52) * clamp(s_core, 0.0, 1.0) * 0.65;
	// Warm pulsing firelight cast onto the scooter deck & surrounding wet cobblestones!
	float s_glow = exp(-length((uv - vec2(0.635, 0.815)) * vec2(7.5, 9.0)));
	col += vec3(0.32, 0.12, 0.02) * s_glow * (0.45 + 0.55 * sin(TIME * 8.2) * cos(TIME * 4.7));

	// --- 6. MIRRORED ANIMATED FIRE REFLECTIONS IN PUDDLES ---
	if (puddle_mask > 0.01) {
		vec2 refl_uv = clamp(vec2(uv.x + ripple_x * 1.8, 1.66 - uv.y + ripple_y * 2.2), vec2(0.001), vec2(0.999));
		vec3 refl = texture(TEXTURE, refl_uv).rgb;
		float refl_fire = clamp((refl.r - refl.b * 1.15) * 2.0, 0.0, 1.0) * smoothstep(0.28, 0.78, refl.r);
		float streak = 0.55 + 0.45 * sin(uv.y * 260.0 - TIME * 6.4 + wave_n * 9.0);
		vec3 fire_refl_col = mix(vec3(0.92, 0.34, 0.06), vec3(1.0, 0.82, 0.32), refl_fire * streak);
		float refl_strength = puddle_mask * (0.28 + 0.72 * refl_fire) * (0.72 + 0.28 * flicker);
		col = mix(col, max(col, fire_refl_col * (0.65 + 0.55 * streak)), refl_strength * 0.82);
		col += vec3(1.0, 0.58, 0.16) * puddle_mask * refl_fire * streak * 0.45;
	}

	// --- 7. VOLUMETRIC BILLOWING SMOKE PILLARS & SCOOTER SMOKE WISP ---
	float smoke = 0.0;
	smoke += fire_plume(uv, vec2(0.525, 0.52), vec2(0.064, 0.54), TIME * 1.18, 1.1);
	smoke += fire_plume(uv, vec2(0.598, 0.47), vec2(0.078, 0.56), TIME * 1.26, 3.7);
	smoke += fire_plume(uv, vec2(0.642, 0.44), vec2(0.060, 0.50), TIME * 1.12, 6.2);
	smoke += fire_plume(uv, vec2(0.728, 0.50), vec2(0.088, 0.58), TIME * 1.22, 9.4);
	smoke += fire_plume(uv, vec2(0.638, 0.75), vec2(0.036, 0.24), TIME * 1.38, 12.7) * 0.65;
	float high_sky = (1.0 - smoothstep(0.18, 0.38, uv.y)) * smoothstep(0.18, 0.40, uv.x);
	float cloud_drift = fbm(vec2(uv.x * 4.2 - TIME * 0.09, uv.y * 3.8 + TIME * 0.05));
	float sky_smoke = high_sky * smoothstep(0.35, 0.78, cloud_drift) * 0.34;
	smoke = clamp(smoke * 0.92 + sky_smoke, 0.0, 0.92);

	float underlit = smoothstep(0.24, 0.56, uv.y) * (0.72 + 0.28 * flicker);
	vec3 smoke_col = mix(vec3(0.06, 0.07, 0.08), vec3(0.68, 0.27, 0.09), underlit * 0.72);
	col = mix(col, smoke_col, smoke * 0.76);

	float radial_glow = exp(-length((uv - vec2(0.64, 0.50)) * vec2(2.6, 3.2)));
	col += vec3(0.22, 0.08, 0.02) * radial_glow * (0.35 + 0.45 * sin(TIME * 4.7) * cos(TIME * 2.9));

	col = mix(col, col * vec3(0.92, 1.06, 0.98), victory_tint);

	float vig = 1.0 - smoothstep(0.08, 0.54, UV.x);
	col = mix(col, vec3(0.042, 0.068, 0.080), vig * 0.80);
	float edge = length((UV - vec2(0.5)) * vec2(1.15, 1.35));
	col *= 1.0 - smoothstep(0.58, 1.18, edge) * 0.34;

	COLOR = vec4(col, 1.0);
}
