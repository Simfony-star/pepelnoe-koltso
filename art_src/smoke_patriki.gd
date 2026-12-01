extends SceneTree

const DistrictGrid := preload("res://scripts/district_grid.gd")
const DistrictArt := preload("res://scripts/district_art.gd")
const PatrikiMap := preload("res://scripts/patriki_map.gd")
const CampaignData := preload("res://scripts/campaign_data.gd")
const Commander := preload("res://scripts/enemy_commander.gd")
const SoundBank := preload("res://scripts/sound_bank.gd")
const CampaignRadio := preload("res://scripts/campaign_radio.gd")
const CampaignMap := preload("res://scripts/campaign_map.gd")
const MatchShell := preload("res://scripts/match_shell.gd")
const BaseEconomy := preload("res://scripts/base_economy.gd")
const CombatSim := preload("res://scripts/combat_sim.gd")
const UnitModels := preload("res://scripts/unit_models.gd")


func _init() -> void:
	# 1. Verify CampaignData Z1 & M2 metadata
	var z1: Dictionary = CampaignData.get_mission("z1")
	assert(str(z1.get("map_id", "")) == "patriki", "z1 map_id must be patriki")
	assert(int(z1.get("difficulty", -1)) == 0, "z1 difficulty must be 0")
	assert(not (z1.get("epilogue_win", []) as Array).is_empty(), "z1 epilogue_win missing")
	assert(not (z1.get("radio_script", {}) as Dictionary).is_empty(), "z1 radio_script missing")
	var m2: Dictionary = CampaignData.get_mission("m2")
	assert(str(m2.get("map_id", "")) == "metro_mayakovskaya", "m2 map_id must be metro_mayakovskaya")
	assert(CampaignData.MISSIONS.size() == 13, "campaign must have 6+6+1=13 missions")
	assert(not CampaignData.get_mission("f7").is_empty(), "shared finale f7 missing")
	assert(CampaignData.next_mission_id("z6") == "f7" and CampaignData.next_mission_id("m6") == "f7", "both branches must converge on f7")

	# 2. Verify Patriki grid, pond, landmarks, A* pathing & AI build sites
	var root := Node3D.new()
	get_root().add_child(root)
	var grid := DistrictGrid.new()
	root.add_child(grid)
	grid.setup("patriki")

	assert(not grid.is_underground, "patriki must not be underground")
	assert(grid.landmark_plots.has("pavilion") and grid.landmark_plots.has("krylov") and grid.landmark_plots.has("cafe_row"), "missing patriki landmark plots")
	assert(grid.metro_cells.size() == 2, "patriki must have 2 5G towers")
	assert(grid.ruins.size() >= 15, "patriki must have barricades + townhouses")
	for bc: Vector2i in [Vector2i(0, 12), Vector2i(47, 12), Vector2i(0, 34), Vector2i(47, 34), Vector2i(11, 0), Vector2i(11, 47), Vector2i(35, 0), Vector2i(35, 47)]:
		assert(grid.kind_at(bc) == grid.Tile.ROAD, "Patriki avenue must extend cleanly to border at %s" % str(bc))

	var water_count := 0
	for z in grid.CELLS:
		for x in grid.CELLS:
			if grid.kind_at(Vector2i(x, z)) == grid.Tile.WATER:
				water_count += 1
	assert(water_count >= 80, "patriki pond water count too low: %d" % water_count)

	for jc_check: Dictionary in z1.get("jammers", []):
		var jcell_c: Vector2i = jc_check.cell
		for dz in 2:
			for dx in 2:
				assert(grid.is_walkable(jcell_c + Vector2i(dx, dz)), "Z1 jammer site blocked at %s" % str(jcell_c + Vector2i(dx, dz)))
	assert(not grid.ruins.is_empty(), "Patriki must have townhouses")
	var se_count := 0
	for rp: Rect2i in grid.ruins:
		if rp.intersects(Rect2i(37, 36, 11, 12)):
			se_count += 1
	assert(se_count >= 3, "Patriki SE corner must be populated with >= 3 townhouses, got %d" % se_count)

	var path := grid.find_path(grid.cell_center(Vector2i(5, 5)), grid.cell_center(Vector2i(40, 40)))
	assert(path.size() >= 20, "patriki A* path failed: %d" % path.size())

	# 3. Verify Patriki 3D scene population
	var scenery := Node3D.new()
	scenery.name = "Scenery"
	root.add_child(scenery)
	var lamps: Dictionary = DistrictArt.populate(scenery, grid)
	assert(lamps.size() >= 16, "patriki lithium lamps missing")
	assert(ResourceLoader.exists("res://assets/models/krylov_monument.glb"), "krylov_monument.glb missing")
	var kry_node := scenery.get_node_or_null("KrylovMonument")
	assert(kry_node != null, "KrylovMonument node missing on Patriki")
	assert(kry_node.find_child("GranitePedestal", true, false) is MeshInstance3D and kry_node.find_child("BronzeStatue", true, false) is MeshInstance3D, "KrylovMonument must contain GranitePedestal and BronzeStatue meshes")
	assert(scenery.get_node_or_null("Улицы и площади") != null, "ground node missing")
	assert(scenery.get_node_or_null("Москва-река") != null, "pond water node missing")
	assert(scenery.get_node_or_null("MoscowHumorProps") != null, "patriki humor props missing")
	var humor_cls := preload("res://scripts/moscow_humor_props.gd")
	assert((humor_cls._get_font() as SystemFont).generate_mipmaps, "3D signboard font must enable mipmaps")
	var pav_p: Rect2i = grid.landmark_plots["pavilion"]
	var pav_center: Vector3 = (grid.cell_center(pav_p.position) + grid.cell_center(pav_p.end - Vector2i.ONE)) * 0.5
	var found_5g_sign := false
	for pr_n: Node in scenery.get_node("MoscowHumorProps").get_children():
		if str(pr_n.get_meta("prop_title", "")).find("ВЫШКА 5G") >= 0:
			var sn := pr_n as Node3D
			assert(absf(sn.rotation.y) < 0.01, "Pavilion 5G sign must sit flush parallel to facade")
			assert(sn.position.z > pav_center.z + 1.58, "Pavilion 5G sign must clear green mansard roof overhang")
			var lbl3d: Label3D = null
			for ch3d: Node in sn.get_children():
				if ch3d is Label3D:
					lbl3d = ch3d as Label3D
					break
			assert(lbl3d != null and lbl3d.alpha_cut == Label3D.ALPHA_CUT_DISABLED, "3D signboard Label3D must use smooth alpha blending")
			var max_w3d := 0.0
			for sline: String in lbl3d.text.split("\n"):
				max_w3d = maxf(max_w3d, humor_cls._get_font().get_string_size(sline, HORIZONTAL_ALIGNMENT_CENTER, -1, lbl3d.font_size).x * lbl3d.pixel_size)
			assert(max_w3d < 2.95, "Pavilion 5G text must fit inside 3.20m signboard with margins (got %.2fm)" % max_w3d)
			found_5g_sign = true
			break
	assert(found_5g_sign, "Pavilion 5G signboard not found in MoscowHumorProps")
	var total_signs := 0
	for pr_chk: Node in scenery.get_node("MoscowHumorProps").get_children():
		var t_chk := str(pr_chk.get_meta("prop_title", ""))
		assert(t_chk.find("МАТЧА") < 0 and t_chk.find("АННУШКА") < 0, "Intrusive Patriki signboard must stay removed: " + t_chk)
		if t_chk.begins_with("ЩИТ") or t_chk.find("ВЫШКА 5G") >= 0:
			total_signs += 1
	assert(total_signs <= 2, "Patriki must have <= 2 large signboards (got %d)" % total_signs)
	for crate_glb: String in ["supply_crate_credits", "supply_crate_heal", "supply_crate_rank"]:
		assert(ResourceLoader.exists("res://assets/models/%s.glb" % crate_glb), "Missing crate GLB: " + crate_glb)
	for pbr_tex: String in ["pbr_cobble_normal", "pbr_cobble_orm", "pbr_asphalt_normal", "pbr_asphalt_orm", "pbr_facade_normal", "pbr_facade_orm"]:
		assert(ResourceLoader.exists("res://assets/textures/%s.png" % pbr_tex), "Missing PBR texture: " + pbr_tex)
	assert(scenery.get_node_or_null("VegetationPlots") != null, "patriki vegetation missing")
	assert(DistrictArt.ruin_slices.size() == grid.ruins.size(), "ruin_slices mismatch")
	_verify_tree_clearance(scenery, grid, "patriki")
	_verify_grass_on_lawn(scenery, grid, "patriki")
	_verify_sign_clearance(scenery, "patriki")
	for pave_c: Vector2i in [Vector2i(22, 17), Vector2i(24, 18), Vector2i(17, 23), Vector2i(30, 23), Vector2i(24, 29), Vector2i(8, 22), Vector2i(16, 10)]:
		assert(not grid.is_grass_pos(grid.cell_center(pave_c)), "Cobblestone/promenade cell %s must reject grass" % str(pave_c))
	for lawn_c: Vector2i in [Vector2i(14, 22), Vector2i(32, 22), Vector2i(22, 15), Vector2i(25, 31), Vector2i(38, 42)]:
		assert(grid.is_grass_pos(grid.cell_center(lawn_c)), "Park/courtyard lawn cell %s must allow grass" % str(lawn_c))

	# 4. Verify regression back to surface center map
	var scenery2 := Node3D.new()
	scenery2.name = "Scenery2"
	root.add_child(scenery2)
	grid.setup("center")
	assert(grid.landmark_plots.has("kremlin") and grid.landmark_plots.has("vysotka"), "center landmarks not restored")
	var center_lamps: Dictionary = DistrictArt.populate(scenery2, grid)
	assert(center_lamps.size() >= 16, "center lithium lamps missing")
	_verify_tree_clearance(scenery2, grid, "center")
	_verify_grass_on_lawn(scenery2, grid, "center")
	_verify_sign_clearance(scenery2, "center")

	# 5. Verify UI & Audio classes instantiate cleanly
	var sb := SoundBank.new()
	root.add_child(sb)
	sb.set_music_volume(0.8)
	sb.set_muted(false)
	var cr := CampaignRadio.new()
	root.add_child(cr)
	var cm := CampaignMap.new()
	root.add_child(cm)
	assert(CampaignMap._build_metro_svg_tex(-1) != null, "metro svg tex failed")

	# 6. Verify 13-mission tech progression, 13 unique biomes, 13 playable maps, timers & Uber-Units
	var seen_biomes := {}
	var seen_maps := {}
	for m: Dictionary in CampaignData.MISSIONS:
		assert(bool(m.get("playable", false)), "all 13 missions must be playable: %s" % str(m.id))
		assert(not str(m.get("mission_type", "")).is_empty(), "missing mission_type: %s" % str(m.id))
		assert(not str(m.get("mission_type_label", "")).is_empty(), "missing mission_type_label: %s" % str(m.id))
		assert(not str(m.get("unlock_hint", "")).is_empty(), "missing unlock_hint: %s" % str(m.id))
		assert(m.has("tech"), "missing tech dict: %s" % str(m.id))
		var b_name := str(m.get("biome", ""))
		assert(not seen_biomes.has(b_name), "duplicate biome: %s" % b_name)
		seen_biomes[b_name] = true
		var mp_name := str(m.get("map_id", ""))
		assert(not seen_maps.has(mp_name), "duplicate map_id: %s" % mp_name)
		seen_maps[mp_name] = true

		# Validate grid, AI sites, A* pathing, and 3D scene population for every single mission map!
		grid.setup(mp_name)
		if not bool((m.get("tech", {}) as Dictionary).get("enemy_no_base", false)):
			for site_k: String in Commander.SITES:
				var a: Vector2i = Commander.SITES[site_k]
				var sz_k := Vector2i(3, 3) if site_k.begins_with("factory") else (Vector2i(3, 2) if site_k.begins_with("refinery") else (Vector2i(1, 1) if site_k == "turret" else Vector2i(2, 2)))
				for dz in sz_k.y:
					for dx in sz_k.x:
						assert(grid.is_walkable(a + Vector2i(dx, dz)), "AI site %s blocked in %s" % [site_k, mp_name])
			for tc_k: Vector2i in Commander.TURRET_SITES:
				assert(grid.is_walkable(tc_k), "AI turret site blocked in %s" % mp_name)
		if grid.is_underground:
			for di in grid.blast_doors.size():
				grid.open_blast_door(di)
		var p_m := grid.find_path(grid.cell_center(Vector2i(5, 5)), grid.cell_center(Vector2i(40, 40)))
		assert(p_m.size() >= 20, "A* path failed for %s: %d" % [mp_name, p_m.size()])
		var sc_m := Node3D.new()
		root.add_child(sc_m)
		var lamps_m: Dictionary = DistrictArt.populate(sc_m, grid)
		if mp_name in ["metro_komsomolskaya", "moscow_city", "metro_d6", "metro_mayakovskaya", "metro_gost74"]:
			assert(lamps_m.is_empty(), "%s must have 0 lithium deposits" % mp_name)
		else:
			assert(lamps_m.size() >= 12, "lithium lamps missing in %s" % mp_name)
		sc_m.queue_free()

	# Timer checks on M4/Z4 & M5/Z5 and F7 fortress
	assert(str(CampaignData.get_mission("z4").mission_type) == "timed" and float(CampaignData.get_mission("z4").timer_seconds) == 480.0, "z4 timer check failed")
	assert(str(CampaignData.get_mission("m4").mission_type) == "timed" and float(CampaignData.get_mission("m4").timer_seconds) == 480.0, "m4 timer check failed")
	assert(str(CampaignData.get_mission("z5").mission_type) == "defense" and float(CampaignData.get_mission("z5").timer_seconds) == 330.0, "z5 defense timer check failed")
	assert(str(CampaignData.get_mission("m5").mission_type) == "defense" and float(CampaignData.get_mission("m5").timer_seconds) == 330.0, "m5 defense timer check failed")
	assert(bool(CampaignData.get_mission("f7").get("fortified_enemy", false)), "f7 must be fortified_enemy")

	# Uber-Units checks
	assert(CombatSim.DATA.has("eva_mech") and bool(CombatSim.DATA.eva_mech.get("uber", false)), "eva_mech missing")
	assert(CombatSim.DATA.has("mammoth_zhek") and bool(CombatSim.DATA.mammoth_zhek.get("uber", false)), "mammoth_zhek missing")
	var m_eva := UnitModels.make("eva_mech", 0)
	var m_mam := UnitModels.make("mammoth_zhek", 1)
	assert(m_eva != null and m_mam != null, "uber unit 3D models failed")
	m_eva.queue_free()
	m_mam.queue_free()

	# Z1 test: enemy has no base, 3 guarded jammers, 2 guarded 5G towers, faction-adapted barracks name
	grid.setup("patriki")
	var eco := BaseEconomy.new()
	root.add_child(eco)
	var z1_tech: Dictionary = z1.tech
	eco.restrict_tech = bool(z1_tech.get("restricted", true))
	eco.allowed_buildings = (z1_tech.buildings as Array).duplicate()
	eco.allowed_upgrades = (z1_tech.upgrades as Array).duplicate()
	eco.player_no_base = bool(z1_tech.no_base)
	eco.enemy_no_base = bool(z1_tech.get("enemy_no_base", false))
	eco.setup(grid, 0, 1, 0)
	assert(BaseEconomy.building_title("barracks", 0) == "Хаб курьеров", "syndicate barracks must be Хаб курьеров")
	assert(BaseEconomy.building_title("barracks", 1) == "Штаб дружины", "order barracks must be Штаб дружины")
	var z1_e_bld := 0
	for b_z1: Dictionary in eco.buildings.values():
		if int(b_z1.team) == 1:
			z1_e_bld += 1
	assert(eco.enemy_no_base and z1_e_bld == 0, "z1 must spawn zero enemy base buildings")
	assert(eco.is_building_allowed("barracks") and eco.is_building_allowed("refinery"), "z1 must allow barracks & refinery")
	assert(not eco.is_building_allowed("factory") and not eco.is_building_allowed("turret"), "z1 must block factory & turret")
	assert(not eco.assess("factory", Vector2i(7, 7), 0).ok, "z1 must block factory placement")
	assert(not eco.buy_upgrade("armor", 0), "z1 must block upgrades")
	var m_jammer := preload("res://scripts/base_models.gd").building("jammer", 1, Vector2i(2, 2))
	assert(m_jammer != null, "jammer 3D model must build")
	m_jammer.free()
	var z1_jammers: Array = z1.get("jammers", [])
	assert(z1_jammers.size() == 3, "z1 must define 3 jammers")
	for jc: Dictionary in z1_jammers:
		var jcell: Vector2i = jc.cell
		for dz in 2:
			for dx in 2:
				assert(grid.is_walkable(jcell + Vector2i(dx, dz)), "z1 jammer cell blocked at %s" % str(jcell + Vector2i(dx, dz)))
	var sim := CombatSim.new()
	root.add_child(sim)
	sim.restrict_tech = bool(z1_tech.get("restricted", true))
	sim.allowed_units = (z1_tech.units as Array).duplicate()
	sim.ability_unlocked = bool(z1_tech.ability)
	sim.custom_start_units = (z1_tech.starting_units as Array).duplicate()
	sim.custom_enemy_start_units = (z1_tech.enemy_starting_units as Array).duplicate()
	sim.setup(grid, eco)
	assert(sim.is_unit_allowed("scout") and sim.is_unit_allowed("survivor"), "z1 must allow scout & survivor")
	assert(not sim.is_unit_allowed("buggy") and not sim.is_unit_allowed("streamer"), "z1 must block buggy & streamer")
	assert(not sim.can_use_ability(0), "z1 ability must be locked")
	var z1_p := 0
	var z1_e := 0
	for u: Dictionary in sim.units.values():
		if u.team == 0:
			assert(u.kind == "scout", "z1 player start must be scout")
			z1_p += 1
		else:
			z1_e += 1
	assert(z1_p == 3 and z1_e == 0, "z1 setup alone skips default corner AI units")

	# Z2 test: tactical commando raid without player base
	var z2_tech: Dictionary = CampaignData.get_mission("z2").tech
	eco.allowed_buildings = (z2_tech.buildings as Array).duplicate()
	eco.allowed_upgrades = (z2_tech.upgrades as Array).duplicate()
	eco.player_no_base = bool(z2_tech.no_base)
	eco.enemy_no_base = bool(z2_tech.get("enemy_no_base", false))
	eco.setup(grid, 0, 1, 0)
	var p_bld := 0
	var e_bld := 0
	for b: Dictionary in eco.buildings.values():
		if b.team == 0: p_bld += 1
		else: e_bld += 1
	assert(p_bld == 0 and e_bld == 0, "z2 spec-op must have 0 player buildings and 0 AI buildings")
	sim.allowed_units = (z2_tech.units as Array).duplicate()
	sim.custom_start_units = (z2_tech.starting_units as Array).duplicate()
	sim.custom_enemy_start_units = (z2_tech.get("enemy_starting_units", []) as Array).duplicate()
	sim.setup(grid, eco)
	var z2_p := 0
	for u: Dictionary in sim.units.values():
		if u.team == 0:
			assert(u.kind == "alisa_hero", "z2 solo spec-op player start must be alisa_hero")
			z2_p += 1
	assert(z2_p == 1, "z2 solo spec-op must spawn 1 hero unit (Alisa)")

	root.queue_free()
	await process_frame
	preload("res://scripts/street_decals.gd").clear_cache()
	preload("res://scripts/ambient_life.gd").clear_cache()
	print("SMOKE_PATRIKI_OK")
	quit(0)


func _verify_tree_clearance(sc: Node3D, gr: Node, label_name: String) -> void:
	var vp := sc.get_node_or_null("VegetationPlots")
	assert(vp != null, "Missing VegetationPlots on " + label_name)
	var roots: PackedVector3Array = vp.get_meta("tree_roots", PackedVector3Array())
	assert(roots.size() >= 10, "Too few trees on %s (%d)" % [label_name, roots.size()])
	for tp: Vector3 in roots:
		var tc: Vector2i = gr.world_to_cell(tp)
		assert(gr.kind_at(tc) == gr.Tile.ASH, "Tree on non-ASH tile (%d) at %s on %s" % [gr.kind_at(tc), str(tc), label_name])
		var cc: Vector3 = gr.cell_center(tc)
		var half_step: float = float(gr.STEP) * 0.5
		if gr.is_inside(tc + Vector2i.LEFT) and gr.kind_at(tc + Vector2i.LEFT) == gr.Tile.ROAD:
			assert(tp.x - (cc.x - half_step) >= 1.30, "Tree too close to LEFT road on %s at %s" % [label_name, str(tc)])
		if gr.is_inside(tc + Vector2i.RIGHT) and gr.kind_at(tc + Vector2i.RIGHT) == gr.Tile.ROAD:
			assert((cc.x + half_step) - tp.x >= 1.30, "Tree too close to RIGHT road on %s at %s" % [label_name, str(tc)])
		if gr.is_inside(tc + Vector2i.UP) and gr.kind_at(tc + Vector2i.UP) == gr.Tile.ROAD:
			assert(tp.z - (cc.z - half_step) >= 1.30, "Tree too close to UP road on %s at %s" % [label_name, str(tc)])
		if gr.is_inside(tc + Vector2i.DOWN) and gr.kind_at(tc + Vector2i.DOWN) == gr.Tile.ROAD:
			assert((cc.z + half_step) - tp.z >= 1.30, "Tree too close to DOWN road on %s at %s" % [label_name, str(tc)])


func _verify_sign_clearance(sc: Node3D, label_name: String) -> void:
	var vp := sc.get_node_or_null("VegetationPlots")
	var holder := sc.get_node_or_null("MoscowHumorProps")
	assert(vp != null and holder != null, "Missing VegetationPlots or MoscowHumorProps on " + label_name)
	var roots: PackedVector3Array = vp.get_meta("tree_roots", PackedVector3Array())
	var sign_positions: Array[Dictionary] = []
	for child: Node in holder.get_children():
		if not (child is Node3D):
			continue
		var c3 := child as Node3D
		if str(c3.get_meta("prop_title", "")).begins_with("ЩИТ"):
			sign_positions.append({"pos": c3.position, "title": str(c3.get_meta("prop_title", ""))})
		for sub: Node in c3.get_children():
			if sub is Node3D and str(sub.get_meta("prop_title", "")).begins_with("ЩИТ"):
				var s3 := sub as Node3D
				sign_positions.append({"pos": c3.transform * s3.position, "title": str(s3.get_meta("prop_title", ""))})
	assert(not sign_positions.is_empty(), "No signboards checked on " + label_name)
	var cam_dir := Vector3(0.5812, 0.0, 0.8137)
	for sp: Dictionary in sign_positions:
		var pos: Vector3 = sp.pos
		var sight := pos + cam_dir * 2.2
		for tp: Vector3 in roots:
			var d_sign := Vector2(tp.x - pos.x, tp.z - pos.z).length()
			var d_sight := Vector2(tp.x - sight.x, tp.z - sight.z).length()
			assert(d_sign > 2.85 and d_sight > 2.35, "Tree collides with signboard %s on %s (d=%.2f, ds=%.2f)" % [str(sp.title), label_name, d_sign, d_sight])


func _verify_grass_on_lawn(sc: Node3D, gr: Node, label_name: String) -> void:
	var vp := sc.get_node_or_null("VegetationPlots")
	assert(vp != null, "Missing VegetationPlots on " + label_name)
	var grass_sites: PackedVector3Array = vp.get_meta("grass_sites", PackedVector3Array())
	assert(grass_sites.size() >= 10, "Too few lawn grass sites on %s (%d)" % [label_name, grass_sites.size()])
	for gp: Vector3 in grass_sites:
		assert(gr.is_grass_pos(gp), "Grass spawned on cobblestone/non-lawn at %s on %s" % [str(gp), label_name])
