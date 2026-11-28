extends SceneTree

const CampaignData = preload("res://scripts/campaign_data.gd")
const DistrictScene := preload("res://scenes/district.tscn")

const SYNDICATE_IDS := ["z1", "z2", "z3", "z4", "z5", "z6", "f7"]

const SYNDICATE_GLBS := [
	"krylov_monument.glb", "pond_swan.glb",
	"metro_column_koms.glb", "metro_controller_booth.glb", "metro_escalator.glb",
	"metro_sculpture_art.glb", "metro_stained_glass.glb", "metro_train_car.glb",
	"metro_turnstile_gate.glb", "metro_vent_grille.glb", "scientist_vault.glb", "alisa_hero.glb",
	"city_federation_tower.glb", "city_evolution_tower.glb", "city_mercury_tower.glb",
	"city_bagration_bridge.glb", "city_datacenter_node.glb",
	"mkad_secret_lab.glb", "mkad_ikea_hangar.glb", "mkad_highway_gantry.glb",
	"mkad_semi_truck.glb", "mkad_checkpoint_post.glb",
	"ostankino_tv_tower.glb", "ostankino_studio.glb", "ostankino_relay_dish.glb", "ostankino_rkn_monolith.glb",
	"d6_proxy_core.glb", "d6_bunker_pillar.glb", "d6_server_bank.glb", "d6_laser_turret_gate.glb",
	"kremlin_spasskaya.glb", "kremlin_basil.glb", "kremlin_ai_citadel.glb", "kremlin_banner_node.glb",
	"rkn_boss.glb"
]


func _init() -> void:
	call_deferred("_run_audit")


func _collect_meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append(n)
	for c in n.get_children():
		_collect_meshes(c, out)


func _mesh_tris(m: Mesh) -> int:
	if m == null:
		return 0
	var tris := 0
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null and (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > 0:
			tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		elif arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
			tris += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return tris


func _audit_glbs() -> void:
	print("=== 1. GLB GEOMETRY AUDIT ===")
	for fn: String in SYNDICATE_GLBS:
		var path := "res://assets/models/" + fn
		if not ResourceLoader.exists(path):
			print("  [ERR] MISSING: ", fn)
			continue
		var ps := ResourceLoader.load(path) as PackedScene
		if ps == null:
			print("  [ERR] LOAD FAIL: ", fn)
			continue
		var inst := ps.instantiate()
		var meshes: Array = []
		_collect_meshes(inst, meshes)
		var total_tris := 0
		var aabb := AABB()
		var first := true
		for mi_v in meshes:
			var mi := mi_v as MeshInstance3D
			total_tris += _mesh_tris(mi.mesh)
			var b := mi.mesh.get_aabb()
			if first:
				aabb = b
				first = false
			else:
				aabb = aabb.merge(b)
		var flags := PackedStringArray()
		if meshes.size() != 1:
			flags.append("MULTI_MESH(%d)" % meshes.size())
		if aabb.position.y > 0.15:
			flags.append("FLOATING(minY=%.2f)" % aabb.position.y)
		elif aabb.position.y < -0.55:
			flags.append("SUNK(minY=%.2f)" % aabb.position.y)
		if total_tris > 12000:
			flags.append("HIGH_POLY(%d)" % total_tris)
		var flag_str := "OK" if flags.is_empty() else ", ".join(flags)
		print("  %-28s meshes=%d tris=%5d size=(%.1f,%.1f,%.1f) minY=%+.2f | %s" % [
			fn, meshes.size(), total_tris, aabb.size.x, aabb.size.y, aabb.size.z, aabb.position.y, flag_str
		])
		inst.free()


func _count_scene_stats(n: Node, st: Dictionary) -> void:
	st["nodes"] = int(st["nodes"]) + 1
	if n is MultiMeshInstance3D:
		var mmi := n as MultiMeshInstance3D
		st["mm_nodes"] = int(st["mm_nodes"]) + 1
		if mmi.multimesh != null:
			var cnt := mmi.multimesh.instance_count
			var t_mm := _mesh_tris(mmi.multimesh.mesh) * cnt
			st["mm_inst"] = int(st["mm_inst"]) + cnt
			st["tris"] = int(st["tris"]) + t_mm
			if t_mm > 15000:
				(st["heavy"] as Array).append("%s(%dx=%dk)" % [str(n.name), cnt, t_mm / 1000])
			if mmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				st["shadow_casters"] = int(st["shadow_casters"]) + 1
	elif n is MeshInstance3D:
		var mi := n as MeshInstance3D
		st["mesh_nodes"] = int(st["mesh_nodes"]) + 1
		st["tris"] = int(st["tris"]) + _mesh_tris(mi.mesh)
		if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			st["shadow_casters"] = int(st["shadow_casters"]) + 1
	elif n is OmniLight3D:
		st["omni"] = int(st["omni"]) + 1
	elif n is DirectionalLight3D:
		st["dir"] = int(st["dir"]) + 1
	for c in n.get_children():
		_count_scene_stats(c, st)


func _audit_mission(mid_id: String) -> void:
	var cm: Dictionary = CampaignData.get_mission(mid_id)
	var t0 := Time.get_ticks_usec()
	var d: Node = DistrictScene.instantiate()
	d.faction = 0
	d.campaign_mission_id = mid_id
	d.difficulty = int(cm.get("difficulty", 1))
	d.initial_music_muted = true
	root.add_child(d)
	await process_frame
	var init_ms := float(Time.get_ticks_usec() - t0) / 1000.0

	var ts0 := Time.get_ticks_usec()
	for _i in 30:
		d.advance_match(0.1)
	var sim_ms := float(Time.get_ticks_usec() - ts0) / 1000.0 / 30.0

	var st := {"nodes": 0, "mesh_nodes": 0, "mm_nodes": 0, "mm_inst": 0, "tris": 0, "omni": 0, "dir": 0, "shadow_casters": 0, "heavy": []}
	_count_scene_stats(d, st)

	var issues := PackedStringArray()
	var g: Node = d.grid
	var step: float = float(g.STEP)

	# 1. Landmark plot overlaps & GLB footprint fit check
	var plots: Dictionary = g.landmark_plots
	var plot_keys := plots.keys()
	for i in plot_keys.size():
		var k1: String = str(plot_keys[i])
		var r1: Rect2i = plots[k1]
		for j in range(i + 1, plot_keys.size()):
			var k2: String = str(plot_keys[j])
			var r2: Rect2i = plots[k2]
			if r1.intersects(r2):
				issues.append("PLOT_OVERLAP:%s<->%s" % [k1, k2])
		for ri in g.ruins.size():
			var rr: Rect2i = g.ruins[ri]
			if r1.intersects(rr):
				issues.append("PLOT_VS_RUIN:%s<->ruin#%d(%s)" % [k1, ri, str(rr)])
		for b_v in d.economy.buildings.values():
			var br: Rect2i = b_v.rect
			if r1.intersects(br):
				issues.append("PLOT_VS_BLDG:%s<->%s(team=%d)" % [k1, str(b_v.kind), int(b_v.team)])
		for mi in g.metro_cells.size():
			var mc: Vector2i = g.metro_cells[mi]
			if r1.has_point(mc):
				issues.append("PLOT_VS_METRO:%s<->metro#%d%s" % [k1, mi, str(mc)])

	# 2. Ruins vs buildings / metro_cells / water
	for ri in g.ruins.size():
		var rr: Rect2i = g.ruins[ri]
		for mi in g.metro_cells.size():
			if rr.has_point(g.metro_cells[mi]):
				issues.append("RUIN_VS_METRO:ruin#%d<->metro#%d" % [ri, mi])
		for b_v in d.economy.buildings.values():
			if rr.intersects(b_v.rect):
				issues.append("RUIN_VS_BLDG:ruin#%d<->%s" % [ri, str(b_v.kind)])

	# 3. Metro cells walkability & neighbor accessibility
	for mi in g.metro_cells.size():
		var mc: Vector2i = g.metro_cells[mi]
		var free_nbrs := 0
		for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nc := mc + off
			if g.is_inside(nc) and g.is_walkable(nc):
				free_nbrs += 1
		if free_nbrs < 2:
			issues.append("METRO_TIGHT:metro#%d%s(nbrs=%d,kind=%d)" % [mi, str(mc), free_nbrs, int(g.kind_at(mc))])

	# 4. Crate spots walkability
	for ci in g.crate_spots.size():
		var cc: Vector2i = g.crate_spots[ci]
		if not g.is_walkable(cc):
			issues.append("CRATE_BLOCKED:crate#%d%s(kind=%d)" % [ci, str(cc), int(g.kind_at(cc))])

	# 5. Starting units walkability
	for u_v in d.combat.units.values():
		var uc: Vector2i = g.world_to_cell(Vector3(u_v.pos))
		if not g.is_walkable(uc):
			issues.append("UNIT_STUCK:%s(team=%d)@%s(kind=%d)" % [str(u_v.kind), int(u_v.team), str(uc), int(g.kind_at(uc))])

	# 6. A* reachability from player start to metro_cells & opponent (surface maps)
	if not g.is_underground:
		var p_start := Vector2i(5, 5)
		for u_v in d.combat.units.values():
			if int(u_v.team) == 0:
				p_start = g.world_to_cell(Vector3(u_v.pos))
				break
		for mi in g.metro_cells.size():
			var mc: Vector2i = d.combat._nearest_free_cell(g.metro_cells[mi])
			var path: PackedVector3Array = g.find_path(g.cell_center(p_start), g.cell_center(mc))
			if path.is_empty():
				issues.append("NO_PATH_METRO:%s->metro#%d%s" % [str(p_start), mi, str(mc)])
		var e_goal := Vector2i(40, 40)
		for b_v in d.economy.buildings.values():
			if int(b_v.team) == 1:
				e_goal = d.combat._nearest_free_cell(Vector2i(b_v.rect.position) - Vector2i(1, 1))
				break
		var epath: PackedVector3Array = g.find_path(g.cell_center(p_start), g.cell_center(e_goal))
		if epath.is_empty():
			issues.append("NO_PATH_ENEMY:%s->%s" % [str(p_start), str(e_goal)])

	# 7. Check Scenery GLB instances: bounds, plot fit, and accidental building overlap
	var scenery: Node = d.get_node_or_null("Scenery")
	if is_instance_valid(scenery):
		for child in scenery.get_children():
			if child is MultiMeshInstance3D and str(child.name).begins_with("GLB_"):
				var mmi := child as MultiMeshInstance3D
				var gname := str(child.name).substr(4)
				var aabb := mmi.multimesh.mesh.get_aabb()
				for idx in mmi.multimesh.instance_count:
					var xf := mmi.multimesh.get_instance_transform(idx)
					var wpos := xf.origin
					# Ignore sky monoliths (y > 4) and underground ceiling/wall props
					if wpos.y > 4.0:
						continue
					if absf(wpos.x) > 50.0 or absf(wpos.z) > 50.0:
						issues.append("GLB_OOB:%s@%s" % [gname, str(wpos)])
					# Check if a placed GLB overlaps any building footprint
					if not gname in ["mkad_highway_gantry", "city_bagration_bridge", "d6_proxy_core"]:
						var half_x := aabb.size.x * 0.42
						var half_z := aabb.size.z * 0.42
						for b_v in d.economy.buildings.values():
							var bp := Vector3(b_v.pos)
							var bs := Vector2(b_v.rect.size) * step * 0.45
							if absf(wpos.x - bp.x) < (half_x + bs.x) and absf(wpos.z - bp.z) < (half_z + bs.y):
								issues.append("GLB_HITS_BLDG:%s@(%+.1f,%+.1f)<->%s@(%+.1f,%+.1f)" % [gname, wpos.x, wpos.z, str(b_v.kind), bp.x, bp.z])

	# 8. Compare landmark GLB dimensions against plot Rect2i size
	var plot_glb_map := {
		"city_federation": "city_federation_tower.glb",
		"city_evolution": "city_evolution_tower.glb",
		"city_mercury": "city_mercury_tower.glb",
		"mkad_ikea": "mkad_ikea_hangar.glb",
		"mkad_secret_lab": "mkad_secret_lab.glb",
		"ostankino_tower": "ostankino_tv_tower.glb",
		"ostankino_studio": "ostankino_studio.glb",
		"kremlin_spasskaya": "kremlin_spasskaya.glb",
		"kremlin_basil": "kremlin_basil.glb",
		"ai_citadel": "kremlin_ai_citadel.glb"
	}
	for pk: String in plots.keys():
		if plot_glb_map.has(pk):
			var pr: Rect2i = plots[pk]
			var max_w := float(pr.size.x) * step
			var max_d := float(pr.size.y) * step
			var ps := ResourceLoader.load("res://assets/models/" + str(plot_glb_map[pk])) as PackedScene
			if ps != null:
				var inst := ps.instantiate()
				var ms: Array = []
				_collect_meshes(inst, ms)
				if not ms.is_empty():
					var ab := (ms[0] as MeshInstance3D).mesh.get_aabb()
					if ab.size.x > max_w + 0.6 or ab.size.z > max_d + 0.6:
						issues.append("GLB_OVERFLOW_PLOT:%s mesh(%.1fx%.1f) > plot(%.1fx%.1f)" % [pk, ab.size.x, ab.size.z, max_w, max_d])
				inst.free()

	print("  [%s | %-15s] init=%5.1fms sim=%4.2fms | nodes=%3d mesh=%3d mm=%2d(inst=%4d) tris=%6d lights=%d+%d shad=%2d | issues=%d | heavy=%s" % [
		mid_id.to_upper(), str(g.map_id), init_ms, sim_ms,
		int(st["nodes"]), int(st["mesh_nodes"]), int(st["mm_nodes"]), int(st["mm_inst"]),
		int(st["tris"]), int(st["omni"]), int(st["dir"]), int(st["shadow_casters"]), issues.size(), ", ".join(st["heavy"])
	])
	for iss: String in issues:
		print("      ! ", iss)

	d.sound.silence()
	d.queue_free()
	await process_frame


func _run_audit() -> void:
	_audit_glbs()
	print("\n=== 2. SYNDICATE CAMPAIGN (Z1..F7) PLACEMENT & PERF AUDIT ===")
	for mid_id: String in SYNDICATE_IDS:
		await _audit_mission(mid_id)
	print("AUDIT_COMPLETE")
	quit(0)
