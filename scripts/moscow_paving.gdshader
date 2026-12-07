shader_type spatial;
render_mode cull_disabled;
uniform sampler2D atlas : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D cobble_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cobble_orm : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform sampler2D asphalt_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D asphalt_orm : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float square_enabled = 1.0;
uniform float cloud_strength : hint_range(0.0, 1.0) = 1.0;
varying vec2 world_xz;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 rain_ripple_layer(vec2 uv, float t) {
	vec2 cell_id = floor(uv);
	vec2 local = fract(uv) - 0.5;
	float rnd = hash12(cell_id);
	vec2 center = (vec2(rnd, fract(rnd * 17.3)) - 0.5) * 0.52;
	float phase = fract(t * 0.85 + rnd * 6.2831);
	vec2 d = local - center;
	float dist = length(d) + 0.0001;
	float ring = sin((dist - phase * 0.48) * 38.0) * exp(-abs(dist - phase * 0.48) * 18.0) * (1.0 - phase);
	return (d / dist) * ring;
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
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 cell = (world_xz + vec2(48.0)) * 0.5;
	vec2 uv0 = cell / 48.0;
	vec3 ink_raw = texture(atlas, uv0, -0.65).rgb;
	if (ink_raw.b > ink_raw.g * 1.6 && ink_raw.r > ink_raw.g * 1.6 && ink_raw.b > 0.32) {
		discard;
	}
	float rough = texture(grain, world_xz * 0.45).r;
	float broad = texture(grain, world_xz * 0.075).r;
	float grit = texture(grain, world_xz * 2.45).r;
	float micro = texture(grain, world_xz * 5.8).r;

	float is_square = square_enabled * step(21.86, cell.x) * step(cell.x, 26.39) * step(13.45, cell.y) * step(cell.y, 24.88);
	float luma_raw = dot(ink_raw, vec3(0.2126, 0.7152, 0.0722));
	float raw_road = smoothstep(0.002, 0.009, ink_raw.b - ink_raw.r) * (1.0 - smoothstep(0.18, 0.26, luma_raw));
	float raw_paint = smoothstep(0.45, 0.62, luma_raw) * (1.0 - smoothstep(0.05, 0.10, abs(ink_raw.r - ink_raw.b)));

	// Domain-warped organic splatmap transitions strictly for lawns and soil paths (keeping sidewalks & roads crisp).
	vec2 organic_warp = (vec2(vnoise(world_xz * 1.15), vnoise(world_xz * 1.15 + vec2(17.3, 9.1))) - 0.5) * 0.0075
		+ (vec2(vnoise(world_xz * 3.1), vnoise(world_xz * 3.1 + vec2(5.7, 13.4))) - 0.5) * 0.0032;
	vec3 ink_warp = texture(atlas, clamp(uv0 + organic_warp, vec2(0.001), vec2(0.999)), -0.65).rgb;
	float luma_w = dot(ink_warp, vec3(0.2126, 0.7152, 0.0722));
	float warp_road = smoothstep(0.002, 0.009, ink_warp.b - ink_warp.r) * (1.0 - smoothstep(0.18, 0.26, luma_w));
	float warp_paint = smoothstep(0.45, 0.62, luma_w) * (1.0 - smoothstep(0.05, 0.10, abs(ink_warp.r - ink_warp.b)));
	float warp_river = step(0.32, ink_warp.b) * step(ink_warp.g * 1.5, ink_warp.b) * step(ink_warp.g * 1.5, ink_warp.r);
	float raw_is_organic = smoothstep(0.008, 0.025, ink_raw.g - ink_raw.r) * smoothstep(0.02, 0.055, ink_raw.g - ink_raw.b)
		+ smoothstep(0.18, 0.11, luma_raw) * smoothstep(0.03, 0.07, ink_raw.r - ink_raw.b) * (1.0 - is_square);
	float warp_is_organic = smoothstep(0.008, 0.025, ink_warp.g - ink_warp.r) * smoothstep(0.02, 0.055, ink_warp.g - ink_warp.b)
		+ smoothstep(0.18, 0.11, luma_w) * smoothstep(0.03, 0.07, ink_warp.r - ink_warp.b) * (1.0 - is_square);
	float allow_warp = clamp(max(raw_is_organic, warp_is_organic), 0.0, 1.0)
		* (1.0 - max(max(raw_road, raw_paint), is_square))
		* (1.0 - max(max(warp_road, warp_paint), warp_river));
	vec3 ink = mix(ink_raw, ink_warp, allow_warp);

	float luma = dot(ink, vec3(0.2126, 0.7152, 0.0722));
	float is_asphalt = smoothstep(0.002, 0.009, ink.b - ink.r) * (1.0 - smoothstep(0.18, 0.26, luma));
	float is_paint = smoothstep(0.42, 0.56, luma) * (1.0 - smoothstep(0.05, 0.10, abs(ink.r - ink.b)));
	float is_curb = smoothstep(0.42, 0.50, luma) * (1.0 - is_paint) * smoothstep(0.05, 0.11, ink.r - ink.b);
	float is_grass = smoothstep(0.008, 0.026, ink.g - ink.r) * smoothstep(0.02, 0.055, ink.g - ink.b);
	float is_soil = smoothstep(0.21, 0.13, luma) * smoothstep(0.025, 0.065, ink.r - ink.b) * (1.0 - is_square) * (1.0 - is_asphalt) * (1.0 - is_grass);

	vec2 module = mix(vec2(1.05, 0.66), vec2(0.33, 0.22), is_square);
	vec2 tile = world_xz / module;
	tile.x += mod(floor(tile.y), 2.0) * 0.5;
	vec2 f_tile = fract(tile);
	vec2 grout = min(f_tile, 1.0 - f_tile);
	vec2 aa = max(fwidth(world_xz) / module, vec2(0.001));
	float seam = 1.0 - min(smoothstep(0.0, 0.032 + aa.x, grout.x), smoothstep(0.0, 0.032 + aa.y, grout.y));
	float legible = 1.0 - smoothstep(0.22, 0.55, max(aa.x, aa.y));
	seam = mix(0.10, seam, legible);

	float paving = smoothstep(-0.008, 0.015, ink.r - ink.b * 0.96) * (1.0 - is_grass) * (1.0 - is_asphalt) * (1.0 - is_paint) * (1.0 - is_soil);
	float seam_weight = paving * (1.0 - is_curb * 0.78);
	float chip = (fract(sin(dot(floor(tile), vec2(27.1, 19.7))) * 4375.18) - 0.5) * legible;

	// Dynamic rain puddles only during active weather (zero dry-weather blotches)
	float puddle_noise = broad * 0.62 + rough * 0.38;
	float puddle = smoothstep(0.42, 0.76, puddle_noise);
	float wet_mask = clamp(wetness * (0.45 + 0.55 * puddle), 0.0, 1.0);

	// Bold drifting cumulus cloud shadows sweeping diagonally across streets and parks (synchronized with weathered.gdshader)
	vec2 cloud_drift = vec2(TIME * 2.6, TIME * 1.45);
	vec2 w_rot = vec2(world_xz.x * 0.80 - world_xz.y * 0.60, world_xz.x * 0.60 + world_xz.y * 0.80);
	vec2 p_cloud = (w_rot + cloud_drift) * vec2(0.042, 0.068);
	float cn1 = vnoise(p_cloud);
	float cn2 = vnoise(p_cloud * 2.2 + vec2(3.7, -2.9) - cloud_drift * 0.015);
	float cn3 = vnoise(p_cloud * 4.5 + vec2(-1.8, 5.4));
	float cloud_raw = cn1 * 0.62 + cn2 * 0.28 + cn3 * 0.10;
	float cloud_mask = smoothstep(0.45, 0.59, cloud_raw) * cloud_strength;
	vec3 cloud_tint = mix(vec3(1.07, 1.04, 0.98), vec3(0.70, 0.78, 0.92), cloud_mask);

	// High-frequency crushed mineral aggregate and sparse tar-sealed cracks for asphalt
	float px_size = max(fwidth(world_xz.x), fwidth(world_xz.y));
	float grain_fade = 1.0 - smoothstep(0.08, 0.28, px_size);
	float micro_fade = 1.0 - smoothstep(0.035, 0.14, px_size);
	float agg_med = vnoise(world_xz * 7.5);
	float agg_fine = hash12(floor(world_xz * 22.0));
	float agg_spark = hash12(floor(world_xz * 42.0));
	float stone = (agg_med - 0.5) * 0.14 + (agg_fine - 0.5) * 0.16 * grain_fade + (agg_spark - 0.5) * 0.10 * micro_fade;

	float c_warp = vnoise(world_xz * 0.65) * 0.55;
	float c_field = vnoise(world_xz * 1.15 + vec2(c_warp, -c_warp));
	float c_ridge = smoothstep(0.925, 0.985, 1.0 - abs(c_field * 2.0 - 1.0));
	float crack = c_ridge * smoothstep(0.56, 0.76, broad) * is_asphalt * grain_fade;

	// Procedural world-space normal relief: cobblestone bevels + granite stone + turf + asphalt
	float bevel_x = (step(0.5, f_tile.x) * 2.0 - 1.0) * (1.0 - smoothstep(0.0, 0.085, grout.x));
	float bevel_z = (step(0.5, f_tile.y) * 2.0 - 1.0) * (1.0 - smoothstep(0.0, 0.085, grout.y));
	float agg_dx = vnoise((world_xz + vec2(0.04, 0.0)) * 8.5) - vnoise((world_xz - vec2(0.04, 0.0)) * 8.5);
	float agg_dz = vnoise((world_xz + vec2(0.0, 0.04)) * 8.5) - vnoise((world_xz - vec2(0.0, 0.04)) * 8.5);
	float pave_nx = seam_weight * bevel_x * 0.22 * legible + (grit - 0.5) * 0.10 + agg_dx * 0.16 * grain_fade;
	float pave_nz = seam_weight * bevel_z * 0.22 * legible + (rough - 0.5) * 0.10 + agg_dz * 0.16 * grain_fade;
	vec2 p_uv = world_xz / (module * vec2(8.0, 12.0));
	vec2 a_uv = world_xz * 0.44;
	vec3 cobble_map_n = texture(cobble_nrm, p_uv).xyz * 2.0 - 1.0;
	vec3 cobble_orm_v = texture(cobble_orm, p_uv).rgb;
	vec3 asphalt_map_n = texture(asphalt_nrm, a_uv).xyz * 2.0 - 1.0;
	vec3 asphalt_orm_v = texture(asphalt_orm, a_uv).rgb;
	pave_nx += cobble_map_n.x * 0.24 * seam_weight * grain_fade;
	pave_nz += cobble_map_n.y * 0.24 * seam_weight * grain_fade;
	float grass_nx = (vnoise((world_xz + vec2(0.03, 0.0)) * 18.0) - vnoise((world_xz - vec2(0.03, 0.0)) * 18.0)) * 0.28 * grain_fade;
	float grass_nz = (vnoise((world_xz + vec2(0.0, 0.03)) * 18.0) - vnoise((world_xz - vec2(0.0, 0.03)) * 18.0)) * 0.28 * grain_fade;
	float dirt_nx = (vnoise((world_xz + vec2(0.04, 0.0)) * 12.0) - vnoise((world_xz - vec2(0.04, 0.0)) * 12.0)) * 0.34 * grain_fade;
	float dirt_nz = (vnoise((world_xz + vec2(0.0, 0.04)) * 12.0) - vnoise((world_xz - vec2(0.0, 0.04)) * 12.0)) * 0.34 * grain_fade;
	float road_nx = agg_dx * 0.36 * grain_fade + (agg_fine - 0.5) * 0.08 * grain_fade + asphalt_map_n.x * 0.30 * grain_fade;
	float road_nz = agg_dz * 0.36 * grain_fade - (agg_fine - 0.5) * 0.08 * grain_fade + asphalt_map_n.y * 0.30 * grain_fade;
	float surf_road = clamp(is_asphalt + is_paint, 0.0, 1.0);
	float ground_nx = mix(mix(pave_nx, dirt_nx, is_soil), grass_nx, is_grass);
	float ground_nz = mix(mix(pave_nz, dirt_nz, is_soil), grass_nz, is_grass);
	float nx = mix(ground_nx, road_nx, surf_road) * (1.0 - wet_mask * 0.80);
	float nz = mix(ground_nz, road_nz, surf_road) * (1.0 - wet_mask * 0.80);
	float puddle_mirror = smoothstep(0.32, 0.78, wet_mask) * (1.0 - is_grass * 0.85);
	if (wetness > 0.08 && puddle_mirror > 0.02) {
		vec2 rip = rain_ripple_layer(world_xz * 0.85, TIME) + rain_ripple_layer(world_xz * 1.35 + vec2(4.7, 9.2), TIME * 1.18 + 0.37);
		float rip_str = puddle_mirror * wetness * 0.24 * grain_fade;
		nx += rip.x * rip_str;
		nz += rip.y * rip_str;
	}
	vec3 w_nrm = normalize(vec3(nx, 1.0, nz));
	NORMAL = normalize((VIEW_MATRIX * vec4(w_nrm, 0.0)).xyz);

	// Rich RA3 warm-graphite bitumen + crisp traffic paint + masonry + soil paths + fresh meadow
	vec3 neutral_bitumen = vec3(luma * 1.04, luma * 1.01, luma * 0.96);
	vec3 asphalt_col = mix(ink, neutral_bitumen, 0.85);
	asphalt_col *= (0.94 + 0.08 * broad + stone * 1.25) * mix(1.0, asphalt_orm_v.r, 0.40 * grain_fade);
	asphalt_col += vec3(0.014) * smoothstep(0.82, 0.96, agg_fine) * grain_fade;
	asphalt_col *= (1.0 - crack * 0.52);

	vec3 paint_col = ink * (0.96 + 0.06 * broad - 0.07 * (1.0 - agg_med) * grain_fade);

	float paver_seed = hash12(floor(tile));
	vec3 paver_tint = mix(vec3(0.95, 0.94, 0.92), vec3(1.05, 1.03, 0.99), paver_seed);
	float granite = (vnoise(world_xz * 12.0) - 0.5) * 0.12 + (hash12(floor(world_xz * 26.0)) - 0.5) * 0.10 * grain_fade;
	float slab_grain = (vnoise(world_xz * 10.0) - 0.5) * 0.12 * grain_fade;
	float seam_moss = seam * seam_weight * smoothstep(0.58, 0.82, vnoise(world_xz * 0.85)) * (1.0 - is_square * 0.7);
	vec3 pave_col = ink * mix(vec3(1.0), paver_tint, seam_weight) * (0.86 + 0.14 * broad + 0.08 * rough + mix(slab_grain, granite, seam_weight)) * (1.0 - seam_weight * seam * 0.24 + seam_weight * chip * 0.095);
	pave_col *= mix(1.0, cobble_orm_v.r, seam_weight * 0.34 * grain_fade);
	pave_col = mix(pave_col, vec3(0.18, 0.28, 0.11), seam_moss * 0.16);

	float dirt_grain = (vnoise(world_xz * 9.5) - 0.5) * 0.22 + (hash12(floor(world_xz * 24.0)) - 0.5) * 0.14 * grain_fade;
	vec3 soil_col = ink * (0.86 + 0.14 * broad + dirt_grain);
	soil_col += vec3(0.018, 0.015, 0.010) * smoothstep(0.84, 0.98, agg_fine) * grain_fade;

	float blade_weave = vnoise(world_xz * vec2(15.0, 25.0)) * 0.55 + vnoise(world_xz * vec2(26.0, 14.0)) * 0.45;
	float grass_mottle = vnoise(world_xz * 1.8);
	float micro_flower = smoothstep(0.978, 0.996, hash12(floor(world_xz * 14.0))) * grain_fade;
	vec3 grass_col = ink * (0.84 + 0.24 * grass_mottle + 0.16 * (blade_weave - 0.5) * grain_fade + 0.10 * broad);
	grass_col = mix(grass_col * vec3(0.90, 1.00, 0.88), grass_col * vec3(1.06, 1.04, 0.86), smoothstep(0.45, 0.85, rough));
	grass_col += vec3(0.22, 0.20, 0.10) * micro_flower;

	vec3 base_col = mix(pave_col, soil_col, is_soil);
	base_col = mix(base_col, grass_col, is_grass);
	base_col = mix(base_col, asphalt_col, is_asphalt);
	base_col = mix(base_col, paint_col, is_paint);
	base_col *= mix(1.0, 0.74, wet_mask) * cloud_tint;

	float rough_dry = mix(mix(0.66 + 0.10 * grit + (cobble_orm_v.g - 0.5) * 0.14 * seam_weight * grain_fade, 0.90, is_soil), 0.86, is_grass);
	rough_dry = mix(rough_dry, clamp(0.58 - stone * 0.25 - crack * 0.35 + (asphalt_orm_v.g - 0.5) * 0.16 * grain_fade, 0.28, 0.78), is_asphalt);
	rough_dry = mix(rough_dry, 0.62, is_paint);
	float spec_dry = mix(mix(0.38, 0.12, is_soil), 0.16, is_grass);
	spec_dry = mix(spec_dry, 0.50, is_asphalt);
	spec_dry = mix(spec_dry, 0.32, is_paint);

	// Wet puddle sky & nocturnal city-light Fresnel reflection
	float p_fresnel = pow(1.0 - clamp(abs(dot(NORMAL, normalize(VIEW))), 0.0, 1.0), 2.6);
	vec3 day_refl = vec3(0.28, 0.33, 0.40) * (1.0 - cloud_mask * 0.42);
	float city_pat = 0.5 + 0.5 * sin(world_xz.x * 0.42 + world_xz.y * 0.31 + w_nrm.x * 5.0);
	vec3 night_refl = mix(vec3(0.95, 0.62, 0.24), vec3(0.28, 0.74, 0.98), smoothstep(0.35, 0.80, city_pat));
	vec3 puddle_refl = mix(day_refl, night_refl, night_factor) * puddle_mirror * (0.16 + 0.52 * p_fresnel);

	ALBEDO = base_col + puddle_refl * 0.32;
	EMISSION = puddle_refl * (0.08 + 0.48 * night_factor);
	ROUGHNESS = clamp(mix(rough_dry, 0.11, wet_mask), 0.08, 0.96);
	SPECULAR = mix(spec_dry * (1.0 - cloud_mask * 0.65), 0.92, wet_mask);
	METALLIC = wet_mask * 0.16;
}
