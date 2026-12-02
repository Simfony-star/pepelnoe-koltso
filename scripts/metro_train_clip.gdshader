shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec4 albedo_col : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float metal_val = 0.35;
uniform float rough_val = 0.45;
uniform vec4 emissive_col : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emissive_str = 0.0;
uniform float clip_z_min = -13.55;
uniform float clip_z_max = 13.55;
uniform sampler2D albedo_tex : source_color, hint_default_white;
uniform sampler2D normal_tex : hint_normal;
uniform float use_normal_map = 0.0;
uniform float normal_strength = 0.85;

varying float world_z;

void vertex() {
	world_z = (MODEL_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	if (world_z < clip_z_min || world_z > clip_z_max) {
		discard;
	}
	float dist_edge = min(world_z - clip_z_min, clip_z_max - world_z);
	float edge_fade = smoothstep(0.0, 0.85, dist_edge);
	vec4 tex = texture(albedo_tex, UV);
	ALBEDO = albedo_col.rgb * tex.rgb * edge_fade;
	METALLIC = metal_val;
	ROUGHNESS = rough_val;
	EMISSION = emissive_col.rgb * (emissive_str * edge_fade);
	if (use_normal_map > 0.5) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
}
