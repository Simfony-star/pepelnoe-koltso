shader_type canvas_item;

uniform vec2 view_size = vec2(1280.0, 720.0);
uniform vec2 tex_size = vec2(1024.0, 576.0);
uniform vec2 pan = vec2(0.0, 0.0);
uniform float zoom = 1.055;
uniform float flash = 0.0;
uniform float tint_mode = 0.0; // 0 = normal, 1 = alarm red, 2 = mosadmin green
uniform float bottom_dim = 0.72;
uniform float vignette = 0.28;

// Backwards-compatible animation uniforms (zero UV distortion so anime lineart stays razor-sharp)
uniform vec2 parallax_shift = vec2(0.0, 0.0);
uniform float depth_strength = 0.0;
uniform float anim_time = 0.0;
uniform float water_shimmer = 0.0;
uniform float glow_pulse = 0.0;
uniform float chroma = 0.0;

void fragment() {
	float eff_zoom = max(1.0, zoom);
	float cover = max(view_size.x / max(1.0, tex_size.x), view_size.y / max(1.0, tex_size.y));
	vec2 draw_sz = tex_size * cover * eff_zoom;
	vec2 draw_pos = (view_size - draw_sz) * 0.5 + pan * view_size;
	vec2 px = UV * view_size;
	vec2 uv = clamp((px - draw_pos) / draw_sz, vec2(0.001), vec2(0.999));

	// Subtle periodic broadcast glitch bar ONLY when Roskomnadzor-chan transmits
	float scan_glitch = 0.0;
	if (tint_mode > 1.5 && anim_time > 0.0) {
		float band = sin(floor(uv.y * 28.0) * 19.3 + floor(anim_time * 6.0) * 7.1);
		float burst = smoothstep(0.92, 0.995, sin(anim_time * 1.9 + sin(anim_time * 4.7)));
		scan_glitch = step(0.84, band) * burst;
		uv.x = clamp(uv.x + scan_glitch * 0.012 * sin(anim_time * 55.0), 0.001, 0.999);
	}

	vec3 col = texture(TEXTURE, uv).rgb;
	float ch_amt = clamp(chroma, 0.0, 1.0) * 0.0025 + scan_glitch * 0.004;
	if (ch_amt > 0.0002) {
		col.r = texture(TEXTURE, clamp(uv + vec2(ch_amt, 0.0), vec2(0.001), vec2(0.999))).r;
		col.b = texture(TEXTURE, clamp(uv - vec2(ch_amt, 0.0), vec2(0.001), vec2(0.999))).b;
	}

	// Non-distorting reflective shimmer on bright lower-band water/wet-pavement highlights
	if (water_shimmer > 0.01) {
		float w_mask = smoothstep(0.68, 0.92, uv.y) * water_shimmer;
		float refl_hi = smoothstep(0.48, 0.92, max(col.r, max(col.g, col.b)));
		float shimmer = 0.5 + 0.5 * sin(uv.x * 42.0 + uv.y * 75.0 - anim_time * 2.4);
		col += col * refl_hi * w_mask * shimmer * 0.08;
	}

	// Subtle emissive highlight breathing & drifting upper light shaft
	if (glow_pulse > 0.01) {
		float hi = smoothstep(0.68, 0.96, max(col.r, max(col.g, col.b)));
		float breath = 0.5 + 0.5 * sin(anim_time * 2.4 + uv.x * 4.2 - uv.y * 2.0);
		col += col * hi * breath * 0.09 * glow_pulse;
		float shaft = sin((uv.x * 3.0 - uv.y * 1.4) + anim_time * 0.40);
		float shaft_m = smoothstep(0.80, 1.0, shaft) * (1.0 - smoothstep(0.45, 0.90, uv.y));
		col += vec3(0.035, 0.052, 0.070) * shaft_m * glow_pulse;
	}

	// Clean bottom gradient so the Advance Wars CO dialogue bar reads crisply
	float bot_grad = smoothstep(0.56, 0.96, UV.y);
	col = mix(col, vec3(0.04, 0.07, 0.095), bot_grad * bottom_dim);

	// Subtle tactical frame vignette
	float edge = length((UV - vec2(0.5)) * vec2(1.12, 1.24));
	col *= 1.0 - smoothstep(0.58, 1.18, edge) * vignette;

	// Subtle tint on enemy intrusion or MOS-ADMIN broadcast
	if (tint_mode > 1.5) {
		col = mix(col, col * vec3(0.84, 1.12, 0.88), 0.22);
		if (anim_time > 0.0) {
			float crt = 0.955 + 0.045 * sin(px.y * 1.6 + anim_time * 10.0);
			col *= crt;
		}
	} else if (tint_mode > 0.5) {
		col = mix(col, col * vec3(1.14, 0.86, 0.82), 0.18);
	}

	col += vec3(0.90, 0.95, 1.0) * clamp(flash, 0.0, 1.0) * 0.24;
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
