shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec4 albedo_col : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float metal_val = 0.35;
uniform float rough_val = 0.45;
uniform vec4 emissive_col : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emissive_str = 0.0;
uniform float clip_z_min = -13.55;
uniform float clip_z_max = 13.55;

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
	ALBEDO = albedo_col.rgb * edge_fade;
	METALLIC = metal_val;
	ROUGHNESS = rough_val;
	EMISSION = emissive_col.rgb * (emissive_str * edge_fade);
}
