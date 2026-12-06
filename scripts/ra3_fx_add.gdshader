shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

// Red Alert 3 style procedural additive VFX shader (gl_compatibility / WebGL 2.0 safe):
//   fx_mode 0: Turbulent fireball / plasma core (white-hot Fresnel core + churning flame dissolve)
//   fx_mode 1: Razor-sharp expanding shockwave ring (bright leading shock-front + heat trail)
//   fx_mode 2: 3D Electric EMP hemisphere dome (Fresnel rim + scanlines + crackling energy veins)
//   fx_mode 3: Starburst flash flare (incandescent cross-rays + radial core bloom)
//   fx_mode 4: Molten cooling crater glow (glowing hot ember cracks fading to dark ash)

uniform int fx_mode = 0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec3 core_col : source_color = vec3(1.0, 0.96, 0.78);
uniform vec3 edge_col : source_color = vec3(1.0, 0.34, 0.06);
uniform float intensity = 1.65;

varying vec3 v_local;
varying vec3 v_world;
varying vec3 v_nrm;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

float fbm(vec3 p) {
	return vnoise(p) * 0.65 + vnoise(p * 2.13 + vec3(4.2, -1.7, 2.9)) * 0.35;
}

void vertex() {
	v_local = VERTEX;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nrm = normalize(NORMAL);
	if (fx_mode == 0) {
		float w = sin(VERTEX.x * 9.0 + TIME * 11.0) * cos(VERTEX.y * 9.0 - TIME * 9.5) * sin(VERTEX.z * 9.0 + TIME * 8.0);
		VERTEX += NORMAL * w * (0.075 + progress * 0.11);
	}
}

void fragment() {
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fade = 1.0 - smoothstep(0.18, 1.0, progress);
	vec3 rgb = vec3(0.0);

	if (fx_mode == 0) {
		// Turbulent boiling multi-lobe fireball with 3-stop blackbody ramp
		float n = fbm(v_local * 4.8 + vec3(0.0, -TIME * 4.2, 0.0) + v_world * 0.35);
		float thresh = progress * 0.85;
		float mask = smoothstep(thresh - 0.18, thresh + 0.26, n + ndv * 0.44);
		float early_core = smoothstep(0.0, 0.45, 1.0 - progress);
		float heat = clamp(ndv * 0.68 + n * 0.58 - progress * 0.50 + early_core * 0.18, 0.0, 1.0);
		float soft_edge = pow(ndv, 0.62);
		vec3 deep_ember = edge_col * vec3(0.75, 0.28, 0.15);
		vec3 col = heat < 0.45 ? mix(deep_ember, edge_col, heat / 0.45) : mix(edge_col, core_col, (heat - 0.45) / 0.55);
		rgb = col * mask * soft_edge * fade * intensity;
	} else if (fx_mode == 1) {
		// Razor-sharp RA3 expanding shockwave disc/ring (on PlaneMesh UV 0..1)
		vec2 q = UV * 2.0 - 1.0;
		float r = length(q);
		if (r > 1.0) {
			discard;
		}
		float ang = atan(q.y, q.x);
		float ripple = 0.025 * sin(ang * 12.0 + TIME * 14.0) * (1.0 - progress);
		float front = exp(-pow((r - (0.86 + ripple)) * 13.5, 2.0));
		float trail = smoothstep(0.38, 0.88, r) * (1.0 - smoothstep(0.88, 1.0, r)) * 0.52;
		float inner = exp(-pow((r - 0.62) * 16.0, 2.0)) * 0.42 * (1.0 - progress);
		float wave = (front * 1.35 + trail + inner) * pow(1.0 - progress, 1.25);
		rgb = mix(edge_col, core_col, clamp(front * 1.1, 0.0, 1.0)) * wave * intensity;
	} else if (fx_mode == 2) {
		// 3D Electric EMP hemisphere dome
		if (v_local.y < -0.02) {
			discard;
		}
		float rim = pow(1.0 - ndv, 2.2);
		float n = fbm(v_local * 7.5 + vec3(TIME * 3.8, -TIME * 6.5, TIME * 2.4));
		float arc = smoothstep(0.66, 0.84, n);
		float scan = 0.5 + 0.5 * sin(v_local.y * 42.0 - TIME * 18.0);
		float pulse = (rim * 1.25 + arc * 1.45 + scan * 0.18 * (0.35 + rim)) * pow(1.0 - progress, 1.15);
		rgb = mix(edge_col, core_col, clamp(arc + rim * 0.65, 0.0, 1.0)) * pulse * intensity;
	} else if (fx_mode == 3) {
		// Organic noisy fireball / muzzle bloom (PlaneMesh UV 0..1)
		vec2 q = UV * 2.0 - 1.0;
		float r = length(q);
		if (r > 1.0) {
			discard;
		}
		float core = exp(-r * r * 9.5) * 1.85;
		float petal_n = fbm(vec3(q * 3.8, TIME * 2.2));
		float corona = smoothstep(0.95, 0.15, r) * (0.45 + 0.85 * petal_n) * exp(-r * 2.3);
		float glint = exp(-abs(q.y) * 10.0) * exp(-abs(q.x) * 2.4) * 0.42;
		float flare = (core + corona + glint) * pow(1.0 - progress, 1.35);
		rgb = mix(edge_col, core_col, clamp(core * 0.75, 0.0, 1.0)) * flare * intensity;
	} else {
		// Molten cooling crater glow (PlaneMesh UV 0..1)
		vec2 q = UV * 2.0 - 1.0;
		float r = length(q);
		if (r > 1.0) {
			discard;
		}
		float n = fbm(vec3(q * 4.2, TIME * 0.45) + v_world * 0.25);
		float cracks = smoothstep(0.46, 0.78, n) * (1.0 - smoothstep(0.20, 0.95, r));
		float center = exp(-r * r * 5.5) * 0.75;
		float cool = pow(1.0 - progress, 1.6);
		rgb = mix(edge_col, core_col, clamp(center * cool, 0.0, 1.0)) * (cracks * 1.15 + center) * cool * intensity;
	}

	if (max(rgb.r, max(rgb.g, rgb.b)) < 0.004) {
		discard;
	}
	ALBEDO = rgb;
}
