extends RefCounted

const CelShader := preload("res://scripts/cel_actor.gdshader")
const OutlineShader := preload("res://scripts/cel_outline.gdshader")

const MODE_PBR := 0
const MODE_TOON := 1
const MODE_TOON_OUTLINE := 2

const SKIP_NODES := {
	"UberHaloRing": true,
	"HeatHaze": true,
	"ChimneySmoke": true,
	"ContactShadow": true,
	"NightPool": true,
	"Selected": true,
	"SelectionOutline": true,
	"Zombie5GHalo": true,
	"Zombie5GVisor": true,
	"HeadlightProj": true,
	"HeadlightVol": true,
	"AbilityTargetRing": true,
	"TurretRangeRing": true,
	"GhostBorder": true,
	"PlacementPreview": true,
	"BattleEffects": true,
	"BossEnergyMotes": true
}

static var _mat_cache: Dictionary = {}
static var _outline_unit_mat: ShaderMaterial
static var _outline_bldg_mat: ShaderMaterial


static func _get_outline_mat(is_building: bool) -> ShaderMaterial:
	if is_building:
		if _outline_bldg_mat == null:
			var m := ShaderMaterial.new()
			m.shader = OutlineShader
			m.set_shader_parameter("outline_color", Color("#0f141e"))
			m.set_shader_parameter("outline_px", 1.95)
			m.set_shader_parameter("world_max", 0.068)
			_outline_bldg_mat = m
		return _outline_bldg_mat
	if _outline_unit_mat == null:
		var m := ShaderMaterial.new()
		m.shader = OutlineShader
		m.set_shader_parameter("outline_color", Color("#0f141e"))
		m.set_shader_parameter("outline_px", 1.75)
		m.set_shader_parameter("world_max", 0.042)
		_outline_unit_mat = m
	return _outline_unit_mat


static func _is_cel_candidate(mat: Material) -> bool:
	if not (mat is StandardMaterial3D):
		return false
	var sm := mat as StandardMaterial3D
	return sm.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and sm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED


static func _to_cel_mat(src_mat: StandardMaterial3D, mode: int, is_building: bool) -> ShaderMaterial:
	var key := "%d_%d_%d" % [src_mat.get_instance_id(), mode, 1 if is_building else 0]
	if _mat_cache.has(key):
		return _mat_cache[key] as ShaderMaterial
	var cel := ShaderMaterial.new()
	cel.shader = CelShader
	cel.set_shader_parameter("albedo_color", src_mat.albedo_color)
	cel.set_shader_parameter("has_albedo_tex", src_mat.albedo_texture != null)
	if src_mat.albedo_texture != null:
		cel.set_shader_parameter("albedo_tex", src_mat.albedo_texture)
	cel.set_shader_parameter("uv_scale", Vector2(src_mat.uv1_scale.x, src_mat.uv1_scale.y))
	cel.set_shader_parameter("uv_offset", Vector2(src_mat.uv1_offset.x, src_mat.uv1_offset.y))
	var has_norm := src_mat.normal_enabled and src_mat.normal_texture != null
	cel.set_shader_parameter("has_normal_tex", has_norm)
	if has_norm:
		cel.set_shader_parameter("normal_tex", src_mat.normal_texture)
		cel.set_shader_parameter("normal_depth", clampf(src_mat.normal_scale, 0.0, 2.0))
	cel.set_shader_parameter("use_vertex_color", src_mat.vertex_color_use_as_albedo)
	cel.set_shader_parameter("vertex_color_srgb", src_mat.vertex_color_is_srgb)
	cel.set_shader_parameter("metallic_val", src_mat.metallic)
	cel.set_shader_parameter("roughness_val", clampf(src_mat.roughness, 0.04, 1.0))
	cel.set_shader_parameter("emission_color", src_mat.emission if src_mat.emission_enabled else Color.BLACK)
	cel.set_shader_parameter("emission_energy", src_mat.emission_energy_multiplier if src_mat.emission_enabled else 0.0)
	var has_em_tex := src_mat.emission_enabled and src_mat.emission_texture != null
	cel.set_shader_parameter("has_emission_tex", has_em_tex)
	if has_em_tex:
		cel.set_shader_parameter("emission_tex", src_mat.emission_texture)
		cel.set_shader_parameter("emission_op", 1 if src_mat.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY else 0)
	if mode == MODE_TOON_OUTLINE:
		cel.next_pass = _get_outline_mat(is_building)
	else:
		cel.next_pass = null
	_mat_cache[key] = cel
	return cel


static func _snapshot_mesh(mi: MeshInstance3D) -> void:
	if mi.has_meta("_cel_snap"):
		return
	mi.set_meta("_cel_snap", true)
	mi.set_meta("_cel_orig_ovr", mi.material_override)
	var surfs: Array = []
	var sc := mi.mesh.get_surface_count() if mi.mesh != null else 0
	for s in sc:
		surfs.append(mi.get_surface_override_material(s))
	mi.set_meta("_cel_orig_surfs", surfs)


static func _apply_mesh(mi: MeshInstance3D, mode: int, is_building: bool) -> int:
	if mi.mesh == null:
		return 0
	_snapshot_mesh(mi)
	var orig_ovr := mi.get_meta("_cel_orig_ovr", null) as Material
	var orig_surfs: Array = mi.get_meta("_cel_orig_surfs", []) as Array
	var sc := mi.mesh.get_surface_count()

	if mode == MODE_PBR:
		mi.material_override = orig_ovr
		for s in sc:
			var orig_s: Material = orig_surfs[s] if s < orig_surfs.size() else null
			mi.set_surface_override_material(s, orig_s)
		return 1

	var touched := 0
	if orig_ovr != null:
		if _is_cel_candidate(orig_ovr):
			mi.material_override = _to_cel_mat(orig_ovr as StandardMaterial3D, mode, is_building)
			touched = 1
		else:
			mi.material_override = orig_ovr
	else:
		mi.material_override = null
		for s in sc:
			var orig_s: Material = orig_surfs[s] if s < orig_surfs.size() else null
			var src_mat: Material = orig_s if orig_s != null else mi.mesh.surface_get_material(s)
			if _is_cel_candidate(src_mat):
				mi.set_surface_override_material(s, _to_cel_mat(src_mat as StandardMaterial3D, mode, is_building))
				touched = 1
			else:
				mi.set_surface_override_material(s, orig_s)
	return touched


static func _walk_actor_tree(root: Node, mode: int, is_building: bool) -> int:
	var count := 0
	var queue: Array[Node] = [root]
	while not queue.is_empty():
		var cur: Node = queue.pop_back()
		if SKIP_NODES.has(str(cur.name)):
			continue
		if cur is MeshInstance3D:
			count += _apply_mesh(cur as MeshInstance3D, mode, is_building)
		for ch in cur.get_children():
			queue.append(ch)
	return count


## Applies mode (0 = PBR, 1 = Toon, 2 = Toon + Outline) to all units and base buildings in district.
static func apply_to_district(district: Node, mode: int) -> int:
	if not is_instance_valid(district):
		return 0
	var m := clampi(mode, MODE_PBR, MODE_TOON_OUTLINE)
	var total := 0
	var troops := district.get("troops") as Node
	if is_instance_valid(troops):
		for ch in troops.get_children():
			if str(ch.name).begins_with("Unit_"):
				total += _walk_actor_tree(ch, m, false)
	var base_node := district.get("base") as Node
	if is_instance_valid(base_node):
		for ch in base_node.get_children():
			var cname := str(ch.name)
			if cname.begins_with("Building_") or cname.begins_with("Harvester_"):
				total += _walk_actor_tree(ch, m, true)
	return total


## Applies mode (0 = PBR, 1 = Toon, 2 = Toon + Outline) to a single dynamically spawned unit/building subtree.
static func apply_to_node(node: Node, mode: int, is_building: bool) -> int:
	if not is_instance_valid(node):
		return 0
	var m := clampi(mode, MODE_PBR, MODE_TOON_OUTLINE)
	if m == MODE_PBR and not node.has_meta("_cel_touched"):
		return 0
	node.set_meta("_cel_touched", true)
	return _walk_actor_tree(node, m, is_building)
