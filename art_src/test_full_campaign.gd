extends SceneTree

# Comprehensive end-to-end headless verification suite covering:
#  1. All 49 GDScripts load cleanly without parse errors
#  2. All 11 COs + 13 missions + briefings + win/lose epilogues + CampaignStore progression
#  3. Full District scene instantiation & live simulation across Z1, Z2, Z4, Z5, F7, and Skirmish
#  4. Tech-tree visibility in ConstructionPanel, commando reinforcements/loss, mission timers,
#     defense spawner, Uber-Units ("ЕВА-015" & "Мамонт-ЖЭК") + HP regen, and MapEvents
#  5. CampaignMap & CampaignBriefing UI stress-pass across all 13 missions

const DistrictScene := preload("res://scenes/district.tscn")
const CampaignData := preload("res://scripts/campaign_data.gd")
const CampaignStore := preload("res://scripts/campaign_store.gd")
const CampaignMap := preload("res://scripts/campaign_map.gd")
const CampaignBriefing := preload("res://scripts/campaign_briefing.gd")

var _last_won := false
var _ended_count := 0


func _init() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	TranslationServer.set_locale("ru")
	# 1. Load-check every .gd script
	var dir := DirAccess.open("res://scripts")
	assert(dir != null, "Cannot open res://scripts")
	dir.list_dir_begin()
	var fn := dir.get_next()
	var script_count := 0
	while fn != "":
		if fn.ends_with(".gd"):
			var res := load("res://scripts/" + fn)
			assert(res != null, "Failed to load script: " + fn)
			script_count += 1
		fn = dir.get_next()
	assert(script_count >= 45, "Expected >=45 scripts, got %d" % script_count)

	# 1b. Verify every string literal across res://scripts and res://scenes uses glyphs supported by fallback_font
	var fb_font: Font = ThemeDB.fallback_font
	for folder: String in ["res://scripts", "res://scenes"]:
		var fdir := DirAccess.open(folder)
		assert(fdir != null, "Cannot open " + folder)
		fdir.list_dir_begin()
		var fname := fdir.get_next()
		while fname != "":
			if fname.ends_with(".gd") or fname.ends_with(".tscn"):
				var fpath := folder + "/" + fname
				var ftxt := FileAccess.get_file_as_string(fpath)
				var in_str := false
				var esc := false
				var line_comment := false
				for i in ftxt.length():
					var ch := ftxt.substr(i, 1)
					if ch == "\n":
						in_str = false
						esc = false
						line_comment = false
						continue
					if line_comment:
						continue
					if not in_str:
						if ch == "#":
							line_comment = true
						elif ch == "\"":
							in_str = true
						continue
					if esc:
						esc = false
						continue
					if ch == "\\":
						esc = true
						continue
					if ch == "\"":
						in_str = false
						continue
					var cp := ch.unicode_at(0)
					if cp >= 0x20:
						assert(fb_font.has_char(cp), "Unsupported glyph U+%04X ('%s') in %s" % [cp, ch, fpath])
			fname = fdir.get_next()

	# 2. Validate 11 CO portraits & 13 mission briefings + epilogues
	assert(CampaignData.CHARACTERS.size() == 11, "Expected 11 COs")
	for ck: String in CampaignData.CHARACTERS:
		var ch: Dictionary = CampaignData.CHARACTERS[ck]
		assert(ResourceLoader.exists(str(ch.portrait)), "Missing CO portrait: " + ck)
	assert(ResourceLoader.exists("res://assets/campaign/portraits/gennady_robot.jpg"), "Missing traitor-robot Gennady portrait")
	assert(ResourceLoader.exists("res://assets/campaign/briefings/briefing_m5_reveal.jpg"), "Missing M5 reveal briefing CG")

	assert(CampaignData.MISSIONS.size() == 13, "Expected 13 missions")
	var seen_ids := {}
	var seen_maps := {}
	var seen_biomes := {}
	for m: Dictionary in CampaignData.MISSIONS:
		var mid := str(m.id)
		assert(not seen_ids.has(mid), "Duplicate mission id: " + mid)
		seen_ids[mid] = true
		assert(bool(m.get("playable", false)), "All 13 campaign missions must be playable: " + mid)
		assert(m.has("difficulty") and int(m.difficulty) >= 0 and int(m.difficulty) <= 2, "Mission %s missing valid difficulty 0..2" % mid)
		assert(float(m.get("star_par_seconds", 0.0)) >= 300.0 and int(m.get("star_max_losses", 0)) >= 2, "Mission %s missing valid star par / losses targets" % mid)
		assert(m.has("balance") and not (m.get("balance", {}) as Dictionary).is_empty(), "Mission %s missing balance table" % mid)
		if str(m.get("mission_type", "")) == "defense":
			assert(float(m.get("star_par_seconds", 0.0)) >= float(m.get("timer_seconds", 360.0)), "Defense mission %s star_par_seconds must be >= timer_seconds" % mid)
		assert(ResourceLoader.exists(str(m.art)), "Missing art for " + mid)
		assert(not seen_maps.has(str(m.map_id)), "Duplicate map_id in " + mid)
		seen_maps[str(m.map_id)] = true
		assert(not seen_biomes.has(str(m.biome)), "Duplicate biome in " + mid)
		seen_biomes[str(m.biome)] = true
		for mode_k: String in ["briefing", "epilogue_win", "epilogue_lose"]:
			var frames: Array = m.get(mode_k, [])
			assert(not frames.is_empty(), "%s missing %s" % [mid, mode_k])
			var seen_bgs := {}
			for fr: Dictionary in frames:
				assert(CampaignData.CHARACTERS.has(str(fr.speaker)), "Invalid speaker in %s.%s" % [mid, mode_k])
				var bgp := str(fr.bg)
				assert(ResourceLoader.exists(bgp), "Invalid bg in %s.%s" % [mid, mode_k])
				var ogv_p := "res://assets/campaign/briefing_videos/%s.ogv" % bgp.get_file().get_basename()
				assert(ResourceLoader.exists(ogv_p), "Missing animated briefing OGV: " + ogv_p)
				seen_bgs[bgp] = true
			if mode_k == "briefing":
				assert(seen_bgs.size() >= 3 and seen_bgs.size() == frames.size(), "Briefing for %s must have >=3 unique CGs with zero repeats (%d/%d)" % [mid, seen_bgs.size(), frames.size()])
			else:
				assert(seen_bgs.size() == frames.size(), "%s.%s must have zero repeated CGs (%d/%d)" % [mid, mode_k, seen_bgs.size(), frames.size()])

	# 3. CampaignStore unlock graph + stars check (1 unlocked per side at start: Z1 & M1, then strictly sequential)
	var mock_prog := {"completed": {}, "stars": {}}
	assert(CampaignStore.is_unlocked("z1", 0, 0, mock_prog) and CampaignStore.is_unlocked("m1", 1, 0, mock_prog), "First mission on each side (Z1, M1) must be unlocked for new users")
	for li in range(1, 6):
		assert(not CampaignStore.is_unlocked("z%d" % (li + 1), 0, li, mock_prog), "z%d must stay locked for new users" % (li + 1))
		assert(not CampaignStore.is_unlocked("m%d" % (li + 1), 1, li, mock_prog), "m%d must stay locked for new users" % (li + 1))
	assert(not CampaignStore.is_unlocked("f7", 2, 6, mock_prog), "f7 should lock when nothing beaten")
	mock_prog.completed["z1"] = true
	assert(CampaignStore.is_unlocked("z2", 0, 1, mock_prog) and not CampaignStore.is_unlocked("z3", 0, 2, mock_prog), "Completing z1 must unlock only z2")
	mock_prog.completed["m1"] = true
	assert(CampaignStore.is_unlocked("m2", 1, 1, mock_prog) and not CampaignStore.is_unlocked("m3", 1, 2, mock_prog), "Completing m1 must unlock only m2")
	mock_prog.completed.clear()
	assert(CampaignStore.get_stars("z1", mock_prog) == 0, "Unbeaten mission must have 0 stars")
	mock_prog.completed["z1"] = true
	assert(CampaignStore.get_stars("z1", mock_prog) == 1, "Legacy completed mission without stars field defaults to 1 star")
	mock_prog.stars["z1"] = 3
	assert(CampaignStore.get_stars("z1", mock_prog) == 3, "Saved stars must be read")
	mock_prog.completed["z6"] = true
	assert(CampaignStore.is_unlocked("f7", 2, 6, mock_prog), "z6 should unlock f7")
	mock_prog.completed.erase("z6")
	mock_prog.completed["m6"] = true
	assert(CampaignStore.is_unlocked("f7", 2, 6, mock_prog), "m6 should unlock f7")

	# 4. CampaignMap & CampaignBriefing UI pass over all 13 missions & epilogues
	var ui_root := Control.new()
	get_root().add_child(ui_root)
	var cmap := CampaignMap.new()
	ui_root.add_child(cmap)
	var cbrief := CampaignBriefing.new()
	ui_root.add_child(cbrief)
	await process_frame
	cmap.progress = {"completed": {"z6": true}}
	for m: Dictionary in CampaignData.MISSIONS:
		cmap.selected_id = str(m.id)
		cmap._rebuild_dossier()
		assert(cmap.preview_mat != null and cmap.preview_rect.scale == Vector2.ONE, "Dossier preview must use smooth GPU ShaderMaterial: " + str(m.id))
		var sum_lbl := cmap.dossier_panel.get_node_or_null("SummaryLabel") as Label
		var tasks_hdr := cmap.dossier_panel.get_node_or_null("TasksHeader") as Label
		var cast_hdr := cmap.dossier_panel.get_node_or_null("CastHeader") as Label
		assert(sum_lbl != null and tasks_hdr != null and cast_hdr != null, "Dossier layout nodes missing for " + str(m.id))
		assert(sum_lbl.position.y + sum_lbl.size.y <= tasks_hdr.position.y, "Summary overlaps TasksHeader on %s (%.1f > %.1f)" % [str(m.id), sum_lbl.position.y + sum_lbl.size.y, tasks_hdr.position.y])
		var last_bottom: float = tasks_hdr.position.y + tasks_hdr.size.y
		for ti in 4:
			var trow := cmap.dossier_panel.get_node_or_null("TaskRow_%d" % ti) as Label
			if trow != null:
				assert(trow.position.y >= last_bottom, "TaskRow_%d overlaps previous element on %s" % [ti, str(m.id)])
				last_bottom = trow.position.y + trow.size.y
		assert(last_bottom < cast_hdr.position.y, "Tasks overflow into CastHeader on %s (%.1f >= %.1f)" % [str(m.id), last_bottom, cast_hdr.position.y])
		var cast_box := cmap.dossier_panel.get_node_or_null("CastBox_0") as Control
		if cast_box != null:
			assert(cast_box.position.y + cast_box.size.y < 518.0, "Cast portraits overflow into buttons on %s (%.1f >= 518)" % [str(m.id), cast_box.position.y + cast_box.size.y])
		cmap._process(0.1)
		cbrief.start_sequence(str(m.id), "briefing", false)
		if str(m.id) in ["z1", "z6", "m2", "m5", "m6", "f7"]:
			assert(is_instance_valid(cbrief.back_btn), "Briefing top bar must include visible BackToMap exit button")
			assert(not ("role_lbl" in cbrief) and cbrief.text_lbl.position.y <= 56.0, "Briefing must not show role subtitle under speaker name")
			var mm := InputEventMouseMotion.new()
			mm.position = Vector2(960, 220)
			cbrief._input(mm)
			for fi in cbrief._frames.size():
				cbrief._load_frame(fi)
				cbrief._process(0.35)
				cbrief._process(0.35)
			assert(is_instance_valid(cbrief.mid_fx_layer) and is_instance_valid(cbrief.fg_sil_layer) and is_instance_valid(cbrief.fg_fx_layer) and is_instance_valid(cbrief.portrait_wave), "All 4 parallax & animated FX layers must exist")
			assert(is_equal_approx(float(cbrief.bg_mat.get_shader_parameter("depth_strength")), 0.0), "Briefing backdrop shader must use clean artifact-free UV transform (depth_strength=0.0)")
			assert(cbrief._parallax_offset.length() > 0.0005, "Multi-layer game parallax must scroll smoothly across camera + mouse")
			if str(m.id) == "z1":
				var was_cancelled := [false]
				var cancel_cb := func() -> void: was_cancelled[0] = true
				cbrief.cancelled.connect(cancel_cb)
				cbrief.start_sequence("z1", "briefing", true)
				cbrief._cancel_now()
				cbrief.cancelled.disconnect(cancel_cb)
				assert(was_cancelled[0] and not cbrief.visible, "Briefing BackToMap button must emit cancelled & hide briefing even when launch_after=true")
		cbrief.start_sequence(str(m.id), "epilogue_win", false)
		cbrief.start_sequence(str(m.id), "epilogue_lose", false)
	# 4b. Verify Red Alert traitor-robot Gennady reveal (M5/M6), meme payoff, and F7 continuity
	for rmid: String in ["m5", "m6"]:
		var rm := CampaignData.get_mission(rmid)
		var found_robot_frame := false
		cbrief.start_sequence(rmid, "briefing", false)
		var rframes: Array = rm.get("briefing", [])
		for rfi in rframes.size():
			var rfr: Dictionary = rframes[rfi]
			if str(rfr.get("speaker", "")) == "gennady" and str(rfr.get("mood", "")) == "mosadmin":
				assert(str(rfr.get("portrait_override", "")) == "res://assets/campaign/portraits/gennady_robot.jpg", "%s robot Gennady frame must use gennady_robot.jpg" % rmid)
				cbrief._load_frame(rfi)
				assert(cbrief._portrait_base_pos.x > 800.0, "%s traitor Gennady must flip to enemy right side (got %.1f)" % [rmid, cbrief._portrait_base_pos.x])
				assert(cbrief.portrait_rect.texture != null, "%s traitor Gennady portrait texture failed to load" % rmid)
				found_robot_frame = true
		assert(found_robot_frame, "%s briefing must include traitor-robot Gennady reveal frame" % rmid)
	var m6_win_txt := ""
	for efr: Dictionary in CampaignData.get_mission("m6").get("epilogue_win", []):
		m6_win_txt += str(efr.get("text", "")) + " "
	assert(m6_win_txt.find("Полезай в робота") >= 0, "M6 epilogue_win must include 'Полезай в робота' payoff")
	var f7_m := CampaignData.get_mission("f7")
	assert(not (f7_m.get("cast", []) as Array).has("gennady"), "F7 cast must not list traitor Gennady as an ally")
	var f7_radio: Dictionary = f7_m.get("radio_script", {})
	var f7_factory_txt := ""
	for rk: String in f7_radio:
		for rline: Dictionary in (f7_radio[rk] as Array):
			assert(str(rline.get("speaker", "")) != "gennady", "F7 radio_script.%s must not use traitor Gennady as ally" % rk)
			if rk == "on_factory":
				f7_factory_txt += str(rline.get("text", "")) + " "
	assert(f7_factory_txt.find("полезай в робота") >= 0, "F7 on_factory radio must include 'полезай в робота' payoff")
	for fm: int in [-1, 0, 1]:
		assert(CampaignMap._build_metro_svg_tex(fm) != null, "Metro SVG failed for filter %d" % fm)
	for ikey: String in ["station_done", "finale_done", "station_halo", "badge_prim_done", "badge_sec_done", "station_unlocked_0", "station_unlocked_1", "station_unlocked_0_sel", "station_unlocked_1_sel", "station_locked"]:
		var itex := CampaignMap._get_svg_icon(ikey)
		assert(itex != null and itex.get_image().has_mipmaps(), "Supersampled SVG icon with mipmaps missing: " + ikey)
	cmap.progress = {"completed": {"z1": true, "m1": true, "f7": true}, "stars": {"z1": 3, "m1": 2, "f7": 3}}
	cmap.selected_id = "z1"
	cmap._rebuild_station_nodes()
	cmap._rebuild_dossier()
	assert(cmap.station_buttons.has("z1") and cmap.station_buttons.has("m1") and cmap.station_buttons.has("f7"), "Completed station nodes must rebuild cleanly")
	assert(ResourceLoader.exists(CampaignMap.MAP_BG_PATH), "Missing tactical map backdrop: " + CampaignMap.MAP_BG_PATH)
	for fac: int in [0, 1]:
		var tr := CampaignMap._get_track_samples(fac)
		assert(float(tr.total_len) > 400.0, "Track too short for faction %d" % fac)
		var tpts: PackedVector2Array = tr.pts
		for m: Dictionary in CampaignData.missions_for_faction(fac):
			if bool(m.get("is_finale", false)):
				continue
			var mp: Vector2 = m.map_pos
			var min_d := 9999.0
			for si in tpts.size() - 1:
				var cp := Geometry2D.get_closest_point_to_segment(mp, tpts[si], tpts[si + 1])
				min_d = minf(min_d, mp.distance_to(cp))
			assert(min_d <= 1.0, "Station %s misaligned from track curve (%.2f px)" % [str(m.id), min_d])
	cmap.progress = {"completed": {}}
	cmap.selected_id = "f7"
	cmap._rebuild_dossier()
	assert(cmap.dossier_panel.get_node_or_null("WatchLocked") == null, "Classified F7 must hide briefing button")
	cmap.progress = {"completed": {"z6": true}}
	cmap._rebuild_dossier()
	assert(cmap.dossier_panel.get_node_or_null("BriefAndPlay") != null, "Unlocked F7 must show full dossier & play button")
	assert(cmap.dossier_panel.get_node_or_null("F7SideSyndicate") != null and cmap.dossier_panel.get_node_or_null("F7SideOrder") != null, "Unlocked F7 must show Syndicate/Order faction selector buttons")
	cmap.progress = {"completed": {}}
	cmap.refresh()
	assert(cmap.count_lbl.text.ends_with("/ 13"), "CampaignMap count must reflect 13 active missions (got %s)" % cmap.count_lbl.text)
	for open_id: String in ["z1", "m1"]:
		cmap.selected_id = open_id
		cmap._rebuild_dossier()
		assert(cmap.dossier_panel.get_node_or_null("BriefAndPlay") != null, "Starter mission %s must show BriefAndPlay button" % open_id)
		assert(cmap.dossier_panel.get_node_or_null("OrderClosedBar") == null and cmap.dossier_panel.get_node_or_null("LockedMissionBar") == null, "Starter mission %s must not show locked bar" % open_id)
	for lock_id: String in ["z2", "z3", "m2", "m3"]:
		cmap.selected_id = lock_id
		cmap._rebuild_dossier()
		assert(cmap.dossier_panel.get_node_or_null("LockedMissionBar") != null, "Locked mission %s must show LockedMissionBar" % lock_id)
		assert(cmap.dossier_panel.get_node_or_null("BriefAndPlay") == null and cmap.dossier_panel.get_node_or_null("QuickStart") == null and cmap.dossier_panel.get_node_or_null("WatchLocked") == null, "Locked mission %s must hide play & spoiler briefing buttons" % lock_id)
	ui_root.queue_free()
	await process_frame

	# 5. Live District scene tests
	# 5a. Z1 (Patriki): No enemy base, Hub, 3 guarded jammers, 2 guarded 5G towers, & star rating
	var d_z1 := _spawn_district(0, 0, "z1")
	await process_frame
	assert(d_z1.mission_sabotage_mode and d_z1.commander.garrison_mode, "Z1 must run in sabotage + garrison mode")
	assert(bool(d_z1.objectives_rows["jammers"].get("primary", false)), "Z1 jammers row must flag primary=true")
	assert(not bool(d_z1.objectives_rows["barracks"].get("primary", true)) and not bool(d_z1.objectives_rows["scouts"].get("primary", true)) and not bool(d_z1.objectives_rows["towers_5g"].get("primary", true)), "Z1 secondary rows (barracks/scouts/5G) must flag primary=false")
	assert(d_z1.panel.cards.slab.button.visible and d_z1.panel.cards.barracks.button.visible, "Z1 basic buildings must show")
	assert((d_z1.panel.cards.barracks.title as Label).text == "Хаб курьеров", "Z1 syndicate barracks must be Хаб курьеров")
	assert(not d_z1.panel.cards.factory.button.visible and not d_z1.panel.cards.turret.button.visible, "Z1 advanced buildings must hide")
	assert(d_z1.panel.unit_cards.scout.button.visible and not d_z1.panel.unit_cards.buggy.button.visible, "Z1 must show only scout")
	assert(d_z1.panel.ability_button.disabled, "Z1 ability must be disabled")
	var z1_yards_e := 0
	var z1_jammers_e := 0
	for b_z1: Dictionary in d_z1.economy.buildings.values():
		if int(b_z1.team) == 1:
			if str(b_z1.kind) == "yard": z1_yards_e += 1
			elif str(b_z1.kind) == "jammer": z1_jammers_e += 1
	assert(z1_yards_e == 0 and z1_jammers_e == 3, "Z1 must have 0 enemy yards and 3 enemy jammers (%d/%d)" % [z1_yards_e, z1_jammers_e])
	assert(d_z1.economy.metro_points.size() == 2, "Z1 must have 2 5G towers")
	assert(d_z1.mission_scouts_target == 5, "Z1 must require 5 trained scouts for optional objective")
	for ore_cell: Vector2i in d_z1.economy.ore_left.keys():
		assert(Vector2(ore_cell).distance_to(Vector2(d_z1.grid.SPAWN_CELLS[0])) >= 10.0, "Z1 lithium pallets must stay outside starting base at %s" % str(ore_cell))
	var se_ruins := 0
	for r_se: Rect2i in d_z1.grid.ruins:
		if r_se.intersects(Rect2i(37, 36, 11, 12)):
			se_ruins += 1
	assert(se_ruins >= 3, "Z1 SE corner must be populated with >= 3 buildings (%d)" % se_ruins)
	var z1_decals := d_z1.get_node_or_null("Scenery/WallArtDecals")
	assert(z1_decals != null, "Z1 must instantiate WallArtDecals")
	var z1_kry := d_z1.get_node_or_null("Scenery/KrylovMonument")
	assert(z1_kry != null and z1_kry.find_child("GranitePedestal", true, false) is MeshInstance3D and z1_kry.find_child("BronzeStatue", true, false) is MeshInstance3D, "Z1 Patriki must instantiate sculpted KrylovMonument with GranitePedestal and BronzeStatue")
	assert(is_instance_valid(d_z1.campaign_radio) and is_instance_valid(d_z1.campaign_radio.sfx), "Z1 CampaignRadio must use clean RadioSfx without stub voice clips")
	assert(d_z1.campaign_radio.portrait_rect.clip_contents and d_z1.campaign_radio.portrait_bg.clip_contents, "Radio portrait container and image must clip_contents")
	assert(not ResourceLoader.exists("res://assets/audio/voices/radio_f_1.ogg"), "Stale radio_f_1.ogg stub must be removed")
	assert(z1_decals.get_node_or_null("GroundDecals") != null and z1_decals.get_node_or_null("LandmarkDecals") != null, "Z1 WallArtDecals must contain GroundDecals and LandmarkDecals")
	var z1_ruin_decals := 0
	for zd_child: Node in z1_decals.get_children():
		if zd_child.name.begins_with("RuinDecal_"):
			z1_ruin_decals += 1
	assert(z1_ruin_decals >= 12, "Z1 must populate >= 12 per-ruin WallArtDecals (%d)" % z1_ruin_decals)
	var z1_vp := d_z1.get_node_or_null("Scenery/VegetationPlots")
	assert(z1_vp != null, "Z1 must have VegetationPlots")
	var z1_grass: PackedVector3Array = z1_vp.get_meta("grass_sites", PackedVector3Array())
	assert(z1_grass.size() >= 15, "Z1 park lawns must spawn grass (%d)" % z1_grass.size())
	for gp: Vector3 in z1_grass:
		assert(d_z1.grid.is_grass_pos(gp), "Z1 grass must never spawn on cobblestone/promenade: " + str(gp))
	assert(not d_z1.grid.is_grass_pos(d_z1.grid.cell_center(Vector2i(22, 17))) and not d_z1.grid.is_grass_pos(d_z1.grid.cell_center(Vector2i(8, 22))), "Z1 promenade & sidewalks must reject grass")
	var swan_sample: Dictionary = {}
	var swan_count := 0
	for ag_sw: Dictionary in d_z1.ambient_life.agents:
		if str(ag_sw.kind) == "pond_swan":
			swan_count += 1
			if swan_sample.is_empty():
				swan_sample = ag_sw
	assert(swan_count >= 4 and not swan_sample.is_empty(), "Z1 Patriki must spawn >= 4 live animated pond swans (%d)" % swan_count)
	d_z1.fog.add_reveal(Vector3(swan_sample.pos), 4, 6.0)
	d_z1.fog.refresh()
	assert(d_z1.ambient_life.try_click(Vector3(swan_sample.pos)), "Clicking revealed Patriki swan must respond")
	assert(str(swan_sample.state) == "flee" and float(swan_sample.get("flap_t", 0.0)) > 0.5, "Clicked swan must honk, flap wings and swim briskly")
	for _i in 30:
		d_z1.advance_match(0.5)
	for u: Dictionary in d_z1.combat.units.values():
		assert(u.kind in ["scout", "survivor"], "Z1 leaked higher tier unit: " + str(u.kind))
	# Check Z1 garrison AI rallies non-anchor guard when jammer is attacked without leaving jammer completely unguarded
	var jam0_id: int = int(d_z1.mission_jammer_ids[0])
	var jam0_pos: Vector3 = Vector3(d_z1.mission_jammer_pos.get(jam0_id, Vector3.ZERO))
	d_z1.commander._on_attacked(1, jam0_pos)
	d_z1.commander.advance(0.2)
	var rally_cnt := 0
	for gu: Dictionary in d_z1.combat.units.values():
		if int(gu.team) == 1 and str(gu.order) == "intercept":
			rally_cnt += 1
	assert(rally_cnt >= 1, "Z1 garrison AI must rally nearby guard when jammer is attacked")
	# Check optional objectives do NOT block victory: finish all optional tasks first, then complete primary jammers, AND verify primary-only win on a clean Z1 instance
	var d_z1_prim := _spawn_district(0, 0, "z1")
	await process_frame
	for jid_p: int in d_z1_prim.mission_jammer_ids:
		d_z1_prim.economy.remove_building(jid_p)
	d_z1_prim._check_outcome()
	assert(d_z1_prim.match_ending and d_z1_prim.match_end_won, "Z1 must immediately win when primary jammers are destroyed even if secondary barracks/scouts/5G are incomplete")
	assert(is_instance_valid(d_z1_prim.match_end_banner) and d_z1_prim.match_end_banner.visible, "Match victory must show MatchEndBanner notification overlay")
	var sum_no_sec: Dictionary = d_z1_prim.build_mission_summary(true)
	assert(int(sum_no_sec.get("stars", 0)) == 2, "Winning Z1 without optional tasks must award 2 stars (primary + mastery), not 3")
	d_z1_prim.sound.silence()
	d_z1_prim.queue_free()
	await process_frame

	_ended_count = 0
	for mp_i in d_z1.economy.metro_points.size():
		d_z1.economy.metro_points[mp_i].owner = 0
		d_z1._on_metro_captured(mp_i, 0, Vector3(d_z1.economy.metro_points[mp_i].pos))
	assert(bool(d_z1.objectives_done.get("towers_5g", false)), "Z1 capturing both 5G towers must complete secondary objective")
	d_z1._on_building_finished(0, "barracks")
	for _si in 5:
		d_z1._on_unit_ready(0, "scout")
	assert(bool(d_z1.objectives_done.get("scouts", false)) and not d_z1.match_ending, "Z1 completing secondary objectives must NOT end match early")
	var z1_rs: Dictionary = CampaignData.get_mission("z1").get("radio_script", {})
	assert(z1_rs.has("on_jammer_1") and z1_rs.has("on_jammer_2") and z1_rs.has("on_jammer_3"), "Z1 must define reactive radio beats for all 3 jammers")
	var first_jid: int = int(d_z1.mission_jammer_ids[0])
	var jm_v: Dictionary = d_z1.base.structures.get(first_jid, {})
	assert(is_instance_valid(jm_v.get("jwave")) and is_instance_valid(jm_v.get("head")) and is_instance_valid(jm_v.get("beacon")), "Z1 3D jammer view must include Head, Beacon, and JammerWave")
	d_z1.economy.remove_building(first_jid)
	assert(d_z1.campaign_director.fired.has("on_jammer_1"), "Destroying 1st jammer must fire on_jammer_1 radio beat")
	assert(d_z1.last_event_pos.distance_to(Vector3(d_z1.mission_jammer_pos[int(d_z1.mission_jammer_ids[1])])) < 0.2, "Destroying 1st jammer must auto-target last_event_pos at remaining jammer")
	for jid: int in d_z1.mission_jammer_ids:
		if d_z1.economy.buildings.has(jid):
			d_z1.economy.remove_building(jid)
	d_z1._check_outcome()
	assert(d_z1.match_ending and d_z1.match_end_won and _ended_count == 0, "Z1 destroying all 3 jammers must start 3s victory banner outro before finishing")
	assert(not d_z1.grid.is_walkable(Vector2i(18, 19)) and not d_z1.ambient_life._is_safe_ground(Vector2i(18, 19)), "Patriki chamfered pond corners must stay unwalkable water")
	assert(d_z1.day_night.CYCLE_SECONDS >= 600.0, "Day/night cycle must be >= 600s")
	assert(d_z1.day_night.env.tonemap_mode == Environment.TONE_MAPPER_FILMIC, "Environment must use Filmic tonemapper")
	assert(d_z1.day_night.hour >= 14.0 and d_z1.day_night.hour <= 16.5, "Z1 patriki must start in bright crisp afternoon")
	var dn_noon: Dictionary = d_z1.day_night._sample(12.0)
	var dn_night: Dictionary = d_z1.day_night._sample(0.0)
	var dn_sunset: Dictionary = d_z1.day_night._sample(18.8)
	assert(float(dn_noon.exp) >= 1.00 and float(dn_noon.exp) <= 1.10 and float(dn_noon.sun_e) >= 1.25 and float(dn_noon.sun_e) <= 1.50, "Noon must preserve bright natural Filmic exposure and RA3 sunlight")
	assert(float(dn_night.exp) >= 1.04 and Color(dn_sunset.sun_col).g >= 0.78, "Night must stay luminous and sunset must avoid orange-red wash")
	assert(d_z1.weather_rain.CYCLE_SECONDS >= 480.0 and d_z1.weather_rain.RAIN_START_S >= 360.0 and d_z1.weather_rain.rain_amount < 0.05, "Dynamic rain must start clear and occur rarely")
	assert(int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d")) == 0 and int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_2d")) == 0, "WebGL2 build must keep MSAA disabled to prevent context loss")
	assert(int(ProjectSettings.get_setting("rendering/textures/default_filters/anisotropic_filtering_level")) >= 3, "Project must enable 8x anisotropic filtering")
	var fxaa_layer := d_z1.get_node_or_null("FXAALayer") as CanvasLayer
	assert(fxaa_layer != null and fxaa_layer.layer == 0, "District must mount FXAALayer at layer 0 below SurveyUI")
	assert(d_z1.day_night.sun.shadow_opacity >= 0.70 and d_z1.day_night.paving_mat != null and d_z1.day_night.weathered_mats.size() >= 1, "DayNight must drive rich shadows, cloud shadows, and building highlight materials")
	assert(d_z1.get_node_or_null("FXAALayer/GodRaysRect") != null and float(d_z1.god_rays_mat.get_shader_parameter("ray_intensity")) >= 0.18, "Daytime Patriki must mount visible soft GodRaysRect above scene and below HUD")
	assert(d_z1.fxaa_mat != null and float(d_z1.fxaa_mat.get_shader_parameter("bloom_intensity")) >= 0.30, "WebGL2 FXAA/Bloom post shader must drive soft bloom")
	var weathered_src := FileAccess.get_file_as_string("res://scripts/weathered.gdshader")
	assert(weathered_src.find("EMISSION += sun_tint * soft_spec") >= 0, "weathered.gdshader must preserve nocturnal streetlamp emission via +=")
	d_z1.apply_graphics_quality(2)
	var z1_env: Environment = d_z1.get_node("Environment").environment
	var ultra_bloom: float = float(d_z1.fxaa_mat.get_shader_parameter("bloom_intensity"))
	assert(z1_env.glow_enabled and z1_env.glow_hdr_threshold >= 1.0, "Ultra preset must keep Environment glow thresholded at >= 1.0 HDR")
	assert(ultra_bloom >= 0.30 and ultra_bloom <= 0.36, "Ultra preset must tame post bloom_intensity when HW glow is enabled (got %.2f)" % ultra_bloom)
	d_z1.apply_graphics_quality(1)
	for ag_z1: Dictionary in d_z1.ambient_life.agents:
		assert(str(ag_z1.kind) != "water_croc", "Surface Z1 Patriki pond must not spawn crocodiles")
	d_z1.advance_match(1.0)
	assert(_ended_count == 0, "Z1 outro delay must hold before ending")
	d_z1.advance_match(2.2)
	assert(_ended_count == 1 and _last_won, "Z1 must emit win after 3s outro delay")
	var sum3: Dictionary = d_z1.build_mission_summary(true)
	assert(int(sum3.get("stars", 0)) == 3 and (sum3.get("star_criteria", []) as Array).size() == 3, "Perfect Z1 clear must award 3 stars")
	d_z1.combat.match_stats["losses_0"] = 10
	var sum2: Dictionary = d_z1.build_mission_summary(true)
	assert(int(sum2.get("stars", 0)) == 2, "Exceeding max losses must drop rating to 2 stars")
	var mmenu := preload("res://scripts/match_menu.gd").new()
	get_root().add_child(mmenu)
	await process_frame
	mmenu.show_campaign_result(sum3)
	await process_frame
	mmenu.show_loading(0, 0, "Z1 · Дедлайн на Патриках")
	mmenu.set_loading_progress(0.78, "Заряжаем самокаты и варим лавандовый раф…")
	await process_frame
	assert(is_instance_valid(mmenu.loading_pct_label) and mmenu.loading_pct_label.text == "78%", "Loading bar must display updated percentage")
	mmenu.queue_free()
	await process_frame
	d_z1.queue_free()
	await process_frame

	# 5b. Z2 (Komsomolskaya): Solo Alisa hero spec-op + smooth fog + terminal hack puzzle + blast doors + POW rescue + Scientist flash-drive vault
	var d_z2 := _spawn_district(0, 1, "z2")
	await process_frame
	assert(d_z2.economy.player_no_base and d_z2.panel.tab_build.disabled and d_z2.panel.tab == "troops", "Z2 must force troops tab & disable build")
	assert(d_z2.mission_spec_op_mode and d_z2.commander.garrison_mode, "Z2 must run in spec-op + garrison mode")
	assert(d_z2.economy.metro_manual_hack_team0 and is_instance_valid(d_z2.terminal_hack_modal), "Z2 must enable manual terminal puzzle hacking")
	assert(d_z2.fog._mask_size == d_z2.grid.CELLS * 2 and d_z2.fog._pixels.size() == d_z2.fog._mask_size * d_z2.fog._mask_size * 2, "Fog must render at 2x sub-cell smooth resolution")
	assert(d_z2.economy.buildings.is_empty(), "Z2 spec-op must have 0 AI base buildings")
	assert(d_z2.economy.ore_left.is_empty(), "Z2 metro must have 0 lithium ore tiles")
	for glb_arch: String in [
		"res://assets/models/metro_escalator.glb",
		"res://assets/models/metro_controller_booth.glb",
		"res://assets/models/metro_turnstile_gate.glb",
		"res://assets/models/metro_stained_glass.glb",
		"res://assets/models/metro_sculpture_art.glb",
		"res://assets/models/metro_column_koms.glb",
		"res://assets/models/metro_vent_grille.glb",
		"res://assets/models/metro_train_car.glb"
	]:
		assert(ResourceLoader.exists(glb_arch), "Missing metro architecture GLB: " + glb_arch)
	for arch_node: String in [
		"District_metro_escalator",
		"District_metro_controller_booth",
		"District_metro_turnstile_gate",
		"District_metro_stained_glass",
		"District_metro_sculpture_art",
		"District_metro_column_koms",
		"District_metro_vent_grille",
		"District_metro_train_car"
	]:
		assert(is_instance_valid(d_z2.get_node_or_null("Scenery/" + arch_node)), "Z2 Scenery missing " + arch_node)
	var scenery_q: Array[Node] = [d_z2.get_node("Scenery")]
	while not scenery_q.is_empty():
		var sn: Node = scenery_q.pop_back()
		var sname := sn.name.to_lower()
		assert(not sname.contains("moscow_electrobus") and not sname.contains("moscow_taxi") and not sname.contains("moscow_metro"), "Underground metro must have no street buses, taxis, or surface subway pavilions: " + sn.name)
		for ch in sn.get_children():
			scenery_q.append(ch)
	assert(is_instance_valid(d_z2.get_node_or_null("Scenery/PowCage")) and is_instance_valid(d_z2.get_node_or_null("Scenery/VaultLaserGate/LaserBeams")) and d_z2.get_node("Scenery/VaultLaserGate/LaserBeams").visible and is_instance_valid(d_z2.get_node_or_null("Scenery/ScientistVault")), "Z2 must instantiate PowCage, VaultLaserGate & ScientistVault set-pieces")
	var train_anim := d_z2.get_node_or_null("Scenery/District_metro_train_car")
	assert(is_instance_valid(train_anim) and str(train_anim.get("state")) == "arrive", "Z2 animated train must initialize in arrive state")
	train_anim.advance_train(3.2)
	assert(str(train_anim.get("state")) == "dwell" and absf(float(train_anim.get("train_z"))) < 0.05, "Train must brake smoothly to platform center stop")
	train_anim.advance_train(6.8)
	assert(str(train_anim.get("state")) == "depart" and float(train_anim.get("train_z")) > 1.5, "Train must depart south into tunnel after dwell")
	train_anim.advance_train(4.2)
	assert(str(train_anim.get("state")) == "tunnel_wait" and not (train_anim.get("_train_root") as Node3D).visible, "Train must hide inside tunnel_wait before cycling")
	train_anim.advance_train(3.5)
	assert(str(train_anim.get("state")) == "arrive" and (train_anim.get("_train_root") as Node3D).visible, "Train must re-emerge from North tunnel on next cycle")
	var train_car := train_anim.get_node_or_null("AnimatedTrain/Car_0") as MeshInstance3D
	assert(train_car != null and train_car.mesh != null, "Z2 train must instantiate AnimatedTrain/Car_0")
	var train_pbr_ok := false
	for ts_i in train_car.mesh.get_surface_count():
		var tmat := train_car.mesh.surface_get_material(ts_i) as ShaderMaterial
		if tmat != null and tmat.get_shader_parameter("albedo_tex") != null and tmat.get_shader_parameter("normal_tex") != null and float(tmat.get_shader_parameter("use_normal_map")) > 0.5:
			train_pbr_ok = true
			break
	assert(train_pbr_ok, "metro_train_car ShaderMaterial must bind PBR albedo_tex & normal_tex")
	assert(is_instance_valid(d_z2.ambient_life), "Z2 must init AmbientLife")
	assert(is_equal_approx(float(d_z2.god_rays_mat.get_shader_parameter("ray_intensity")), 0.0), "Underground metro must keep God Rays off")
	assert(d_z2.day_night.sun.light_energy <= 0.35, "Z2 must use dim artificial underground lighting instead of daylight sun")
	var metro_lights := d_z2.get_node_or_null("Scenery/MetroLights")
	assert(is_instance_valid(metro_lights) and metro_lights.get_child_count() == 5, "Z2 must place 5 WebGL2-budgeted zone-themed MetroLights OmniLight3D nodes")
	var wall_posters := d_z2.get_node_or_null("Scenery/MetroWallPosters")
	assert(is_instance_valid(wall_posters) and wall_posters.get_child_count() >= 7, "Z2 must mount wall posters and track station plaques")
	var floor_marks := d_z2.get_node_or_null("Scenery/MetroFloorMarkings")
	assert(is_instance_valid(floor_marks) and floor_marks.get_child_count() >= 5, "Z2 must paint platform and corridor floor wayfinding stencils")
	var vl_script: GDScript = load("res://scripts/vehicle_lights.gd")
	assert(vl_script.SPECS.has("alisa_hero") and vl_script.SPECS.has("survivor"), "Infantry flashlights must be registered in VehicleLights.SPECS")
	var start_p_cnt := _team_unit_count(d_z2.combat, 0)
	assert(start_p_cnt == 1 and d_z2.spec_op_hero_id >= 0 and str(d_z2.combat.units[d_z2.spec_op_hero_id].kind) == "alisa_hero", "Z2 must start solo with 1 Alisa hero unit")
	# Z2 Narrative Purity + 5G Zombie Skin Verification
	assert(d_z2.troops.zombie_5g_enemy_skin and d_z2.panel.zombie_5g_enemy_skin, "Z2 must enable 5G zombie enemy skinning")
	for zv: Dictionary in d_z2.troops.views.values():
		if int(zv.team) != 0:
			assert(bool(zv.get("is_zombie_5g", false)) and is_instance_valid(zv.get("zombie_halo")), "Every Z2 enemy must have 5G zombie visuals & Zombie5GHalo")
	var m_z2 := CampaignData.get_mission("z2")
	assert(m_z2.cast == ["alisa"], "Z2 cast must contain only Alisa (secret solo descent)")
	for z2_sec: Variant in [m_z2.briefing, m_z2.epilogue_win, m_z2.epilogue_lose]:
		for fr: Dictionary in z2_sec:
			assert(not (str(fr.speaker) in ["max", "serega", "dimon"]), "Z2 briefing/epilogue must exclude HQ/Order leaders")
	for rk: String in m_z2.radio_script:
		for rl: Dictionary in m_z2.radio_script[rk]:
			assert(not (str(rl.speaker) in ["max", "serega", "dimon"]), "Z2 radio_script must exclude HQ/Order leaders")
	# Strict progression, solid prop collision & train pit lock checks
	assert(not d_z2.grid.is_walkable(Vector2i(6, 2)) and not d_z2.grid.is_walkable(Vector2i(13, 5)) and d_z2.grid.is_walkable(Vector2i(13, 6)), "Z2 escalator & turnstile wing must block while open turnstile aisle remains walkable")
	assert(not d_z2.grid.is_walkable(Vector2i(17, 17)) and not d_z2.grid.is_walkable(Vector2i(17, 30)), "Z2 full train track pit must block at portals")
	assert(not d_z2.grid.is_walkable(Vector2i(40, 35)) and not d_z2.grid.is_walkable(Vector2i(42, 42)), "VaultLaserGate & ScientistVault must block initially")
	var pow_captives := d_z2.get_node_or_null("Scenery/PowCage/Captives") as Node3D
	assert(is_instance_valid(pow_captives) and pow_captives.visible and pow_captives.get_child_count() == 3, "PowCage must render 3 captive models inside before rescue")
	assert(not d_z2.grid.find_path(d_z2.grid.cell_center(Vector2i(5, 4)), d_z2.grid.cell_center(Vector2i(11, 9))).is_empty(), "Z2 must path through Vestibule turnstiles to Terminal 0")
	assert(not d_z2.grid.find_path(d_z2.grid.cell_center(Vector2i(5, 4)), d_z2.grid.cell_center(Vector2i(24, 22))).is_empty(), "Z2 must path through open East aisle to Terminal 1")
	assert(d_z2.grid.find_path(d_z2.grid.cell_center(Vector2i(5, 4)), d_z2.grid.cell_center(Vector2i(10, 28))).is_empty(), "POW wing must remain sealed before Door 0 opens")
	assert(d_z2.grid.find_path(d_z2.grid.cell_center(Vector2i(5, 4)), d_z2.grid.cell_center(Vector2i(41, 42))).is_empty(), "Bunker & Vault must remain sealed (zero bypass) at mission start")
	# Move Alisa slightly and verify continuous sub-cell fog smoothing updates cleanly without NaN
	d_z2.combat.units[d_z2.spec_op_hero_id].pos += Vector3(0.9, 0.0, 0.4)
	d_z2.fog._process(0.05)
	d_z2.fog._process(0.05)
	for fi in d_z2.fog._cur_vis.size():
		assert(is_finite(d_z2.fog._cur_vis[fi]) and d_z2.fog._cur_vis[fi] >= 0.0 and d_z2.fog._cur_vis[fi] <= 1.0, "Fog mask value out of range")
	# Clear Terminal 0 guards, move Alisa in range -> puzzle modal opens automatically while door stays locked
	var t0_pos: Vector3 = d_z2.grid.cell_center(d_z2.grid.metro_cells[0])
	for te_id in d_z2.combat.units.keys():
		var tu: Dictionary = d_z2.combat.units[te_id]
		if int(tu.team) == 1 and Vector3(tu.pos).distance_to(t0_pos) <= 7.0:
			d_z2.combat.units.erase(te_id)
	d_z2.combat.units[d_z2.spec_op_hero_id].pos = t0_pos
	d_z2.advance_match(1.0)
	assert(d_z2.hack_modal_open and d_z2.terminal_hack_modal.is_open() and not d_z2.grid.blast_doors[0].open, "Reaching cleared Terminal 0 must open puzzle modal while blast door stays locked")
	d_z2.terminal_hack_modal.close_modal(true)
	assert(not d_z2.hack_modal_open and not d_z2.grid.blast_doors[0].open, "Cancelling puzzle modal must unlock game without opening blast door")
	d_z2._open_terminal_hack(0)
	assert(d_z2.terminal_hack_modal.puzzle_mode == "captcha", "Terminal 0 must use Evil-AI parody CAPTCHA")
	var cb_r: Rect2 = d_z2.terminal_hack_modal._board._checkbox_rect()
	var cb_tw: float = ThemeDB.fallback_font.get_string_size("Я точно человек (и отличаю светофор от котика)", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	assert(cb_r.size.x - 50.0 > cb_tw, "Terminal 0 checkbox width must fit full label without clipping (avail %.1f <= text %.1f)" % [cb_r.size.x - 50.0, cb_tw])
	d_z2.terminal_hack_modal.click_captcha_tile(4) # Cat instead of traffic light!
	assert(not d_z2.terminal_hack_modal.submit_captcha(true) and not d_z2.grid.blast_doors[0].open, "Wrong cat CAPTCHA + unchecked box must stay locked")
	d_z2.terminal_hack_modal.click_captcha_tile(4)
	d_z2.terminal_hack_modal.click_captcha_tile(1)
	d_z2.terminal_hack_modal.click_captcha_tile(3)
	d_z2.terminal_hack_modal.click_captcha_tile(8)
	d_z2.terminal_hack_modal.toggle_human_checkbox()
	assert(d_z2.terminal_hack_modal.submit_captcha(true) and d_z2.terminal_hack_modal.ai_reaction_shown, "Solving traffic-light CAPTCHA must trigger Evil-AI panic reaction")
	assert(not d_z2.hack_modal_open and d_z2.grid.blast_doors[0].open and d_z2.spec_op_terminals_done == 1, "Solving Terminal 0 CAPTCHA must open blast door 0 and increment hacked terminals")
	assert(not d_z2.grid.find_path(d_z2.grid.cell_center(Vector2i(5, 4)), d_z2.grid.cell_center(Vector2i(10, 28))).is_empty(), "Opening Door 0 must unlock path to POW cage")
	assert(d_z2.grid.find_path(d_z2.grid.cell_center(Vector2i(5, 4)), d_z2.grid.cell_center(Vector2i(41, 42))).is_empty(), "Vault must stay sealed before Door 1 & LaserGate open")
	assert(_team_unit_count(d_z2.combat, 0) == 1, "Z2 spec-op terminal hack must NOT spawn generic commando units")
	d_z2._open_terminal_hack(1)
	assert(d_z2.terminal_hack_modal.puzzle_mode == "circuit", "Terminal 1 must use relay circuit puzzle")
	assert(d_z2.terminal_hack_modal.rotate_tile(0, 1, 1), "Rotating circuit tile must update move counter")
	assert(d_z2.terminal_hack_modal.moves == 1, "Move count must increment on rotate_tile")
	d_z2.terminal_hack_modal.solve_for_test(true)
	assert(d_z2.grid.blast_doors[1].open and d_z2.spec_op_terminals_done == 2, "Solving Terminal 1 puzzle must open blast door 1")
	assert(not d_z2.grid.find_path(d_z2.grid.cell_center(Vector2i(5, 4)), d_z2.grid.cell_center(Vector2i(38, 31))).is_empty(), "Opening Door 1 must unlock path to Terminal 2")
	assert(d_z2.grid.find_path(d_z2.grid.cell_center(Vector2i(5, 4)), d_z2.grid.cell_center(Vector2i(41, 42))).is_empty(), "VaultLaserGate must physically block Bunker until Terminal 2 is smashed")
	d_z2._open_terminal_hack(2)
	assert(d_z2.terminal_hack_modal.puzzle_mode == "impossible", "Terminal 2 must use impossible Evil-AI 11D riddle")
	d_z2.terminal_hack_modal.submit_impossible_answer(2, true)
	assert(not d_z2.hack_modal_open and d_z2.terminal_hack_modal.wrench_smashed and d_z2.spec_op_terminals_done == 3 and bool(d_z2.objectives_done.get("terminals", false)), "Picking any answer on Terminal 2 must smash it with Alisa's wrench and complete 3/3 terminals")
	assert(not d_z2.get_node("Scenery/VaultLaserGate/LaserBeams").visible and d_z2.campaign_director.fired.has("on_terminal_2"), "Smashing Terminal 2 must drop VaultLaserGate and fire on_terminal_2 radio beat")
	assert(d_z2.grid.blast_doors[2].open and d_z2.grid.is_walkable(Vector2i(40, 35)) and not d_z2.grid.find_path(d_z2.grid.cell_center(Vector2i(5, 4)), d_z2.grid.cell_center(Vector2i(41, 42))).is_empty(), "Smashing Terminal 2 must unlock VaultLaserGate in AStar and reveal path to Scientist Vault")
	d_z2._on_metro_captured(0, 0, t0_pos)
	assert(d_z2.spec_op_terminals_done == 3, "Z2 recapturing same terminal must not double-count")
	for pe_id in d_z2.combat.units.keys():
		var pu: Dictionary = d_z2.combat.units[pe_id]
		if int(pu.team) == 1 and Vector3(pu.pos).distance_to(d_z2.spec_op_pow_pos) <= 7.0:
			d_z2.combat.units.erase(pe_id)
	d_z2.combat.units[d_z2.spec_op_hero_id].pos = d_z2.spec_op_pow_pos
	d_z2.advance_match(0.2)
	assert(d_z2.spec_op_pow_rescued and bool(d_z2.objectives_done.get("pows", false)), "Reaching cleared POW cage must rescue Syndicate POWs")
	assert(not pow_captives.visible, "PowCage Captives visual models must hide upon rescue")
	assert(_team_unit_count(d_z2.combat, 0) == 4, "Rescuing POWs must join 3 allies alongside Alisa (got %d)" % _team_unit_count(d_z2.combat, 0))
	# Kill Alisa even while rescued POWs remain alive -> mission fails!
	d_z2.combat.units.erase(d_z2.spec_op_hero_id)
	_ended_count = 0
	d_z2.advance_match(0.1)
	assert(d_z2.match_ending and not d_z2.match_end_won and _ended_count == 0, "Z2 defeat must wait 3s outro delay")
	d_z2.advance_match(3.2)
	assert(_ended_count == 1 and not _last_won, "Z2 must end in defeat when hero Alisa dies even if POW allies survive")
	d_z2.sound.silence()
	d_z2.queue_free()
	await process_frame
	var d_z2_win := _spawn_district(0, 1, "z2")
	await process_frame
	d_z2_win.combat.units[d_z2_win.spec_op_hero_id].pos = d_z2_win.spec_op_vault_pos
	_ended_count = 0
	d_z2_win.advance_match(0.1)
	assert(d_z2_win.spec_op_vault_found and d_z2_win.match_ending and d_z2_win.match_end_won, "Alisa reaching fallen scientist Vault must win Z2")
	assert(d_z2_win.campaign_director.fired.has("on_vault_found"), "Finding Vault must fire on_vault_found radio beat")
	d_z2_win.advance_match(3.2)
	assert(_ended_count == 1 and _last_won, "Z2 must emit win after 3s outro delay once Scientist Vault is reached")
	d_z2_win.sound.silence()
	d_z2_win.queue_free()
	await process_frame

	# 5c. Z3 (Moscow-City Data Center Skirmish): 0 lithium, no refinery/harvesters, 3 Data Centers (+12 cr/s), AI works without refinery, 5 City GLBs, no Alisa
	var d_z3 := _spawn_district(0, 1, "z3")
	await process_frame
	assert(d_z3.economy.ore_left.is_empty(), "Z3 Moscow-City must have 0 lithium deposits")
	var sinichka_sl := d_z3.find_child("BowSearchlight", true, false) as Node3D
	assert(sinichka_sl != null, "Z3 Moscow-City river tram must spawn BowSearchlight")
	var sl_beam := sinichka_sl.get_node_or_null("SearchlightBeam") as MeshInstance3D
	var sl_glint := sinichka_sl.get_node_or_null("WaterGlint") as MeshInstance3D
	assert(sl_beam != null and sl_beam.material_override is ShaderMaterial, "River tram SearchlightBeam must use volumetric ShaderMaterial")
	assert(sl_glint != null and sl_glint.material_override is ShaderMaterial, "River tram WaterGlint must use soft elliptical ShaderMaterial")
	assert(d_z3.economy.metro_points.size() == 3 and is_equal_approx(d_z3.economy.metro_income_rate(), 12.0), "Z3 must have 3 Data Centers paying 12 cr/s each")
	for dc_idx in d_z3.economy.metro_points.size():
		var dc_pos := Vector3(d_z3.economy.metro_points[dc_idx].pos)
		var dc_guards := 0
		for uz3: Dictionary in d_z3.combat.units.values():
			if int(uz3.team) == 1 and Vector3(uz3.pos).distance_to(dc_pos) <= 9.0:
				dc_guards += 1
		assert(dc_guards >= 2, "Z3 Data Center #%d must be guarded by Order defenders (found %d)" % [dc_idx, dc_guards])
	assert(not d_z3.economy.is_building_allowed("refinery"), "Z3 must disallow refinery")
	assert(not d_z3.panel.cards.refinery.button.visible, "Z3 must hide refinery card")
	assert(d_z3.panel.order_button.disabled, "Z3 must disable harvester order button")
	assert(not d_z3.economy.order_harvester(0) and d_z3.economy.harvesters.is_empty(), "Z3 must reject harvester orders and spawn 0 harvesters")
	for glb_city: String in [
		"res://assets/models/city_evolution_tower.glb",
		"res://assets/models/city_federation_tower.glb",
		"res://assets/models/city_mercury_tower.glb",
		"res://assets/models/city_bagration_bridge.glb",
		"res://assets/models/city_datacenter_node.glb"
	]:
		assert(ResourceLoader.exists(glb_city), "Missing Moscow-City GLB: " + glb_city)
	for city_node: String in [
		"District_city_evolution_tower",
		"District_city_federation_tower",
		"District_city_mercury_tower",
		"District_city_bagration_bridge",
		"District_city_datacenter_node"
	]:
		assert(d_z3.get_node_or_null("Scenery/" + city_node) is MultiMeshInstance3D, "Z3 Scenery missing MultiMeshInstance3D " + city_node)
	assert(d_z3.get_node_or_null("Scenery/District_moscow_metro") == null, "Z3 Moscow-City must not instantiate street metro pavilions")
	d_z3.economy.metro_points[0].owner = 0
	var z3_c0: int = int(d_z3.economy.balances[0])
	d_z3.advance_match(1.25)
	assert(int(d_z3.economy.balances[0]) >= z3_c0 + 12, "Z3 captured Data Center must deliver +12 passive credits")
	# Verify partial enemy capture on an owned Data Center rolls back both unattended and when defended
	var mp0: Dictionary = d_z3.economy.metro_points[0]
	mp0.owner = 0
	mp0.capturing_team = 1
	mp0.progress = 0.45
	d_z3.economy.advance_metro_capture({}, 2.5)
	assert(int(mp0.owner) == 0 and float(mp0.progress) <= 0.001 and int(mp0.capturing_team) == -1, "Unattended partial enemy capture on owned point must decay to 0 (p=%.2f ct=%d)" % [float(mp0.progress), int(mp0.capturing_team)])
	mp0.capturing_team = 1
	mp0.progress = 0.45
	d_z3.economy.advance_metro_capture({0: {"team": 0, "pos": mp0.pos}}, 1.2)
	assert(int(mp0.owner) == 0 and float(mp0.progress) <= 0.001 and int(mp0.capturing_team) == -1, "Friendly defender on owned point must actively roll back enemy capture progress (p=%.2f ct=%d)" % [float(mp0.progress), int(mp0.capturing_team)])
	for _z3_i in 44:
		d_z3.advance_match(0.5)
	var z3_ai_bld := 0
	var z3_ai_ref := 0
	for b_z3: Dictionary in d_z3.economy.buildings.values():
		if int(b_z3.team) == 1:
			z3_ai_bld += 1
			if str(b_z3.kind) == "refinery":
				z3_ai_ref += 1
	assert(z3_ai_bld >= 2 and z3_ai_ref == 0 and d_z3.economy.harvesters.is_empty(), "Z3 AI must expand without refinery and spawn 0 harvesters (bld=%d ref=%d)" % [z3_ai_bld, z3_ai_ref])
	var m_z3 := CampaignData.get_mission("z3")
	assert(m_z3.cast == ["max", "serega", "lena", "igor"], "Z3 cast must be Max, Serega, Lena, Igor (no Alisa)")
	for z3_sec: Variant in [m_z3.briefing, m_z3.epilogue_win, m_z3.epilogue_lose]:
		for fr: Dictionary in z3_sec:
			assert(str(fr.speaker) != "alisa", "Z3 briefing/epilogue must not feature Alisa")
	for rk_z3: String in ["intro", "act1", "side", "act2", "act3", "on_metro", "on_barracks", "on_attack"]:
		assert(m_z3.radio_script.has(rk_z3) and not (m_z3.radio_script[rk_z3] as Array).is_empty(), "Z3 radio_script missing " + rk_z3)
		for rl: Dictionary in m_z3.radio_script[rk_z3]:
			assert(str(rl.speaker) != "alisa", "Z3 radio_script must not feature Alisa")
	assert(bool(d_z3.objectives_rows["primary_goal"].get("primary", false)), "Z3 primary_goal must be primary=true")
	assert(d_z3.objectives_rows.has("metro") and d_z3.objectives_rows.has("barracks") and d_z3.objectives_rows.has("turret") and not d_z3.objectives_rows.has("ruin"), "Z3 objectives must drop ruin and use metro/barracks/turret")
	d_z3.sound.silence()
	d_z3.queue_free()
	await process_frame

	# 5d. Z4 (MKAD Timed + Secret Lab Dual Victory): Timer expiration ends in defeat, Secret Lab capture OR Enemy Base wipe wins, 5 MKAD GLBs, Alisa return + radio script
	var d_z4 := _spawn_district(0, 1, "z4")
	await process_frame
	assert(d_z4.mission_timer_mode == "timed" and d_z4.mission_timer_left > 475.0 and d_z4.mission_timer_left <= 480.0, "Z4 must init 480s timed clock")
	assert(d_z4.mission_lab_mode and d_z4.tactics.secret_lab_active, "Z4 must enable Secret Lab capture objective")
	for glb_mkad: String in [
		"res://assets/models/mkad_secret_lab.glb",
		"res://assets/models/mkad_ikea_hangar.glb",
		"res://assets/models/mkad_highway_gantry.glb",
		"res://assets/models/mkad_semi_truck.glb",
		"res://assets/models/mkad_checkpoint_post.glb"
	]:
		assert(ResourceLoader.exists(glb_mkad), "Missing MKAD GLB: " + glb_mkad)
	for mkad_node: String in [
		"District_mkad_secret_lab",
		"District_mkad_ikea_hangar",
		"District_mkad_highway_gantry",
		"District_mkad_semi_truck",
		"District_mkad_checkpoint_post"
	]:
		assert(d_z4.get_node_or_null("Scenery/" + mkad_node) is MultiMeshInstance3D, "Z4 Scenery missing MultiMeshInstance3D " + mkad_node)
	assert(d_z4.get_node_or_null("Scenery/District_moscow_metro") == null, "Z4 MKAD must replace metro pavilions with checkpoint posts")
	d_z4.base.sync()
	var z4_wall_models := {}
	for z4_b: Dictionary in d_z4.economy.buildings.values():
		if str(z4_b.kind) == "wall":
			var z4_id: int = int(z4_b.id)
			if d_z4.base.structures.has(z4_id):
				z4_wall_models[(z4_b.rect as Rect2i).position] = d_z4.base.structures[z4_id].model
	assert(z4_wall_models.has(Vector2i(17, 35)) and z4_wall_models.has(Vector2i(17, 36)), "Z4 must spawn vertical west wall column at x=17")
	var w_mid := z4_wall_models[Vector2i(17, 36)] as Node3D
	var w_top := z4_wall_models[Vector2i(17, 35)] as Node3D
	assert(not (w_mid.get_node("Solo") as Node3D).visible and not (w_mid.get_node("Hub") as Node3D).visible and (w_mid.get_node("ArmN") as Node3D).visible and (w_mid.get_node("ArmS") as Node3D).visible and not (w_mid.get_node("ArmE") as Node3D).visible and not (w_mid.get_node("ArmW") as Node3D).visible, "Z4 vertical wall (17,36) must auto-connect straight N-S")
	assert(not (w_top.get_node("Solo") as Node3D).visible and (w_top.get_node("Hub") as Node3D).visible and (w_top.get_node("ArmS") as Node3D).visible and not (w_top.get_node("ArmN") as Node3D).visible, "Z4 vertical wall endcap (17,35) must show Hub + ArmS")
	var m_z4 := CampaignData.get_mission("z4")
	assert("alisa" in m_z4.cast and m_z4.radio_script.has("intro") and m_z4.radio_script.has("act3") and m_z4.radio_script.has("on_factory"), "Z4 must return Alisa to cast and define full radio_script")
	assert(is_instance_valid(d_z4.campaign_radio) and is_equal_approx(d_z4.campaign_radio.top_offset, 64.0), "Timed mission radio must offset below timer panel")
	var ikea_cell: Vector2i = d_z4.grid.landmark_plots["mkad_ikea"].position
	d_z4.fog.add_reveal(d_z4.grid.cell_center(ikea_cell), 3, 5.0)
	d_z4.fog.refresh()
	d_z4.choose_cell(ikea_cell)
	assert(d_z4.status.text.find("Гипермаркет") >= 0, "Biome landmark click must show witty title: " + d_z4.status.text)
	var z4_sign_pos: Vector3 = d_z4.grid.cell_center(Vector2i(18, 11)) + Vector3(0.0, 2.5, 0.0)
	var z4_blasted: Array[Dictionary] = preload("res://scripts/moscow_humor_props.gd").blast_props_near(d_z4.get_node("Scenery"), z4_sign_pos, 4.0, 90.0)
	assert(z4_blasted.size() >= 1, "Biome satire billboards must be destructible")
	d_z4.map_events._trigger_next_event()
	d_z4.map_events._trigger_next_event()
	_ended_count = 0
	d_z4.mission_timer_left = 0.05
	d_z4.advance_match(0.1)
	assert(d_z4.match_ending and not d_z4.match_end_won and _ended_count == 0, "Z4 defeat must wait 3s outro delay")
	d_z4.advance_match(3.2)
	assert(_ended_count == 1 and not _last_won, "Z4 timer expiration must end in defeat")
	d_z4.sound.silence()
	d_z4.queue_free()
	await process_frame

	# Z4 Dual Victory A: Capturing Secret Lab wins before timer expires (after clearing strong garrison + turrets, triggers QRF alert)
	var d_z4_lab := _spawn_district(0, 1, "z4")
	await process_frame
	var lab_guards_cnt := 0
	for eid_z4 in d_z4_lab.combat.units.keys():
		var eu_z4: Dictionary = d_z4_lab.combat.units[eid_z4]
		if int(eu_z4.team) == 1 and Vector3(eu_z4.pos).distance_to(d_z4_lab.secret_lab_pos) <= 15.0:
			lab_guards_cnt += 1
			d_z4_lab.combat.units.erase(eid_z4)
	var lab_turrets_cnt := 0
	for bid_lt in d_z4_lab.economy.buildings.keys():
		var bt_lt: Dictionary = d_z4_lab.economy.buildings[bid_lt]
		if int(bt_lt.team) == 1 and str(bt_lt.kind) == "turret" and d_z4_lab.grid.cell_center(Rect2i(bt_lt.rect).position).distance_to(d_z4_lab.secret_lab_pos) <= 15.0:
			lab_turrets_cnt += 1
			d_z4_lab.economy.remove_building(bid_lt)
	var z4_walls := 0
	for b_z4w: Dictionary in d_z4_lab.economy.buildings.values():
		if int(b_z4w.team) == 1 and str(b_z4w.kind) == "wall":
			z4_walls += 1
	assert(lab_guards_cnt >= 14 and lab_turrets_cnt >= 4 and z4_walls >= 6 and d_z4_lab.economy.mines.size() >= 4, "Z4 Secret Lab must be heavily fortified (>=14 guards, >=4 turrets, >=6 walls, >=4 mines; got %d/%d/%d/%d)" % [lab_guards_cnt, lab_turrets_cnt, z4_walls, d_z4_lab.economy.mines.size()])
	for uid_z4 in d_z4_lab.combat.units.keys():
		var pu_z4: Dictionary = d_z4_lab.combat.units[uid_z4]
		if int(pu_z4.team) == 0:
			pu_z4.pos = d_z4_lab.secret_lab_pos + Vector3(0.0, 0.0, -5.0)
			pu_z4.order = "hold"
			pu_z4.job = "idle"
			break
	_ended_count = 0
	for _lstep in 14:
		d_z4_lab.advance_match(0.5)
	assert(d_z4_lab._secret_lab_alert_cd > 0.0, "Z4 approaching/capturing Secret Lab must trigger Order counter-attack QRF")
	assert(d_z4_lab.secret_lab_captured and d_z4_lab.match_ending and d_z4_lab.match_end_won and _ended_count == 0, "Z4 capturing Secret Lab must start victory outro")
	d_z4_lab.advance_match(3.2)
	assert(_ended_count == 1 and _last_won, "Z4 capturing Secret Lab must win after 3s outro delay")
	d_z4_lab.sound.silence()
	d_z4_lab.queue_free()
	await process_frame

	# Z4 Dual Victory B: Destroying Enemy Base also wins before timer expires
	var d_z4_base := _spawn_district(0, 1, "z4")
	await process_frame
	for bid_z4 in d_z4_base.economy.buildings.keys():
		if int(d_z4_base.economy.buildings[bid_z4].team) == 1:
			d_z4_base.economy.remove_building(bid_z4)
	_ended_count = 0
	d_z4_base._check_outcome()
	assert(d_z4_base.match_ending and d_z4_base.match_end_won, "Z4 destroying enemy base must also trigger victory")
	d_z4_base.sound.silence()
	d_z4_base.queue_free()
	await process_frame

	# 5e. Z5 (Ostankino Defense): Rain storm + defense mode + 4 Ostankino GLBs + Relay Hack Boost + radio + survival victory
	var d_z5 := _spawn_district(0, 1, "z5")
	await process_frame
	assert(d_z5.mission_timer_mode == "defense" and d_z5.commander.defense_mode, "Z5 must init defense mode")
	assert(d_z5.economy.balances[0] == 1750, "Z5 player starting credits must match balance table (got %d)" % d_z5.economy.balances[0])
	assert(d_z5.commander.next_wave_at >= 58.0 and d_z5.commander.next_wave_at <= 66.0, "Z5 first defense wave must launch around 62s")
	var z5_p_gens := 0
	var z5_p_turrets := 0
	for z5_pb: Dictionary in d_z5.economy.buildings.values():
		if int(z5_pb.team) == 0:
			if str(z5_pb.kind) == "generator":
				z5_p_gens += 1
			elif str(z5_pb.kind) == "turret" and bool(z5_pb.powered):
				z5_p_turrets += 1
	assert(z5_p_gens >= 1 and z5_p_turrets >= 2, "Z5 must start with fortified perimeter outpost (>=1 generator, >=2 powered turrets)")
	for glb_ost: String in [
		"res://assets/models/ostankino_tv_tower.glb",
		"res://assets/models/ostankino_studio.glb",
		"res://assets/models/ostankino_relay_dish.glb",
		"res://assets/models/ostankino_rkn_monolith.glb",
		"res://assets/models/ostankino_pond_bridge.glb"
	]:
		assert(ResourceLoader.exists(glb_ost), "Missing Ostankino GLB: " + glb_ost)
	for ost_node: String in [
		"District_ostankino_tv_tower",
		"District_ostankino_studio",
		"District_ostankino_relay_dish",
		"District_ostankino_rkn_monolith",
		"District_ostankino_pond_bridge"
	]:
		assert(d_z5.get_node_or_null("Scenery/" + ost_node) is MultiMeshInstance3D, "Z5 Scenery missing MultiMeshInstance3D " + ost_node)
	assert(d_z5.get_node_or_null("Scenery/District_moscow_metro") == null, "Z5 Ostankino must replace metro pavilions with relay dishes")
	var mon_fx := d_z5.get_node_or_null("Scenery/RknMonolithFX")
	assert(mon_fx != null, "Z5 Ostankino must spawn RknMonolithFX animator & holo rings")
	var mon_flw0 := mon_fx.get_node_or_null("MonolithFollower_0") as Node3D
	assert(mon_flw0 != null, "Z5 RknMonolithFX must create MonolithFollower_0")
	var mon_xf0: Transform3D = mon_flw0.transform
	mon_fx._process(0.5)
	assert(not mon_xf0.is_equal_approx(mon_flw0.transform), "Z5 hovering RKN monoliths must animate position/rotation in real time")
	assert(is_equal_approx(d_z5._ostankino_hack_rate(), 1.0), "Z5 0 relays must run at 1.0x hack speed")
	d_z5.economy.metro_points[0].owner = 0
	assert(is_equal_approx(d_z5._ostankino_hack_rate(), 1.20), "Z5 1 relay must boost hack rate to 1.20x")
	d_z5.economy.metro_points[1].owner = 0
	assert(is_equal_approx(d_z5._ostankino_hack_rate(), 1.45), "Z5 2 relays must boost hack rate to 1.45x")
	d_z5.economy.metro_points[2].owner = 0
	assert(is_equal_approx(d_z5._ostankino_hack_rate(), 1.75), "Z5 3 relays must boost hack rate to 1.75x")
	var t_before_ost: float = float(d_z5.mission_timer_left)
	d_z5.advance_match(1.0)
	assert(absf((t_before_ost - float(d_z5.mission_timer_left)) - 1.75) < 0.05, "Z5 timer must accelerate by 1.75x with all 3 relays held")
	assert(d_z5.mission_timer_label.text.find("1.75") >= 0, "Z5 timer label must show 1.75x hack boost: " + d_z5.mission_timer_label.text)
	var m_z5 := CampaignData.get_mission("z5")
	for rk_z5: String in ["intro", "act1", "side", "act2", "act3", "on_metro", "on_factory", "on_ruin", "on_attack"]:
		assert(m_z5.radio_script.has(rk_z5) and not (m_z5.radio_script[rk_z5] as Array).is_empty(), "Z5 radio_script missing " + rk_z5)
	var z5_pre_eu := _team_unit_count(d_z5.combat, 1)
	d_z5.commander._spawn_defense_wave()
	var z5_w1_eu := _team_unit_count(d_z5.combat, 1)
	assert(z5_w1_eu - z5_pre_eu >= 5, "Z5 wave #1 must spawn >= 5 attackers (got %d)" % (z5_w1_eu - z5_pre_eu))
	for z5_eu: Dictionary in d_z5.combat.units.values():
		if int(z5_eu.team) == 1:
			assert(not (str(z5_eu.kind) in ["neuro", "craft"]), "Z5 wave #1 must not spawn heavy tanks: " + str(z5_eu.kind))
	d_z5.commander._spawn_defense_wave()
	d_z5.commander._spawn_defense_wave()
	var z5_w3_eu := _team_unit_count(d_z5.combat, 1)
	var z5_has_heavy := false
	var z5_has_vet := false
	for z5_eu3: Dictionary in d_z5.combat.units.values():
		if int(z5_eu3.team) == 1:
			assert(not (str(z5_eu3.kind) in ["howitzer", "carrier", "mammoth_zhek", "eva_mech"]), "Z5 defense waves must never spawn out-of-tech units: " + str(z5_eu3.kind))
			if str(z5_eu3.kind) in ["craft", "howitzer", "neuro", "carrier", "rkn_firewall", "rkn_obelisk"]:
				z5_has_heavy = true
			if int(z5_eu3.get("rank", 0)) >= 1:
				z5_has_vet = true
	assert(z5_w3_eu >= 15 and z5_has_heavy and z5_has_vet, "Z5 escalated waves must field >=15 enemies with heavy armor and veterans (cnt=%d heavy=%s vet=%s)" % [z5_w3_eu, str(z5_has_heavy), str(z5_has_vet)])
	assert(d_z5.weather_rain.forced_rain > 0.7, "Z5 Ostankino must force storm rain")
	assert(d_z5.troops.rover_enemy_skin and d_z5.panel.rover_enemy_skin, "Z5 must enable enemy rover skin")
	_ended_count = 0
	d_z5.mission_timer_left = 0.05
	d_z5.advance_match(0.1)
	assert(d_z5.match_ending and d_z5.match_end_won and _ended_count == 0, "Z5 victory must wait 3s outro delay")
	d_z5.advance_match(3.2)
	assert(_ended_count == 1 and _last_won, "Z5 defense timer reaching 0 must win")
	d_z5.sound.silence()
	d_z5.queue_free()
	await process_frame

	# 5f. Z6 (Metro-2 D-6 Raid): No base, 0 lithium, RKN rovers + turrets + Proxy Core, EMP (Q), 4 D-6 GLBs, gate unlock & Proxy Core victory
	var d_z6 := _spawn_district(0, 2, "z6")
	await process_frame
	assert(d_z6.economy.ore_left.is_empty(), "Z6 D-6 must have 0 lithium deposits")
	assert(d_z6.economy.player_no_base and d_z6.economy.enemy_no_base and d_z6.commander.garrison_mode, "Z6 must run in commando + garrison mode without AI yard")
	assert(d_z6.troops.rover_enemy_skin and d_z6.panel.rover_enemy_skin, "Z6 must use RKN robot rover visuals")
	assert(d_z6.combat.can_use_ability(0) and not d_z6.panel.ability_button.disabled, "Z6 must unlock EMP ability (Q)")
	for glb_d6: String in [
		"res://assets/models/d6_proxy_core.glb",
		"res://assets/models/d6_bunker_pillar.glb",
		"res://assets/models/d6_server_bank.glb",
		"res://assets/models/d6_laser_turret_gate.glb"
	]:
		assert(ResourceLoader.exists(glb_d6), "Missing D-6 GLB: " + glb_d6)
	for d6_node: String in ["District_d6_bunker_pillar", "District_d6_server_bank", "District_d6_laser_turret_gate"]:
		assert(d_z6.get_node_or_null("Scenery/" + d6_node) is MultiMeshInstance3D, "Z6 Scenery missing " + d6_node)
	assert(d_z6.get_node_or_null("Scenery/District_metro_column_koms") == null, "Z6 D-6 must not use Komsomolskaya Baroque columns")
	assert(d_z6.mission_d6_core_id >= 0 and d_z6.economy.buildings.has(d_z6.mission_d6_core_id) and str(d_z6.economy.buildings[d_z6.mission_d6_core_id].kind) == "proxy_core", "Z6 must spawn destructible proxy_core objective")
	var z6_turrets := 0
	var z6_first_turret: Dictionary = {}
	for zb: Dictionary in d_z6.economy.buildings.values():
		if int(zb.team) == 1 and str(zb.kind) == "turret":
			assert(bool(zb.powered), "Every Z6 D-6 bunker turret must be powered!")
			z6_turrets += 1
			if z6_first_turret.is_empty():
				z6_first_turret = zb
	assert(z6_turrets >= 6, "Z6 D-6 must deploy >= 6 active powered turrets (got %d)" % z6_turrets)
	assert(_team_unit_count(d_z6.combat, 1) >= 14, "Z6 D-6 must deploy >= 14 bunker defenders")
	# Verify Z6 bunker turret actually rotates, fires, and damages a player unit in range
	var t_probe_cell: Vector2i = d_z6.combat._nearest_free_cell(Rect2i(z6_first_turret.rect).position + Vector2i(0, -3))
	var t_probe: Dictionary = d_z6.combat._spawn("neuro", 0, t_probe_cell)
	t_probe.order = "hold"
	var probe_hp0 := float(t_probe.hp)
	for _ts in 8:
		d_z6.combat.advance(0.25)
	assert(float(t_probe.hp) < probe_hp0, "Z6 D-6 bunker turret must actively fire and damage player units in range (hp %.1f / %.1f)" % [float(t_probe.hp), probe_hp0])
	d_z6.combat.units.erase(int(t_probe.id))
	var start_u_z6 := _team_unit_count(d_z6.combat, 0)
	d_z6.combat.ability_cd[0] = 20.0
	d_z6.economy.metro_points[0].owner = 0
	d_z6._on_metro_captured(0, 0, Vector3(d_z6.economy.metro_points[0].pos))
	assert(d_z6.grid.blast_doors[0].open and _team_unit_count(d_z6.combat, 0) == start_u_z6 + 2 and float(d_z6.combat.ability_cd[0]) <= 0.01, "Z6 Terminal 0 must open Door 0, spawn +2 commando reinforcements, and recharge EMP Q")
	d_z6.economy.metro_points[1].owner = 0
	d_z6._on_metro_captured(1, 0, Vector3(d_z6.economy.metro_points[1].pos))
	d_z6.economy.metro_points[2].owner = 0
	d_z6._on_metro_captured(2, 0, Vector3(d_z6.economy.metro_points[2].pos))
	assert(d_z6.grid.blast_doors[2].open and not d_z6.get_node("Scenery/VaultLaserGate/LaserBeams").visible and bool(d_z6.objectives_done.get("d6_all_terminals", false)), "Z6 capturing all 3 terminals must drop VaultLaserGate and finish d6_all_terminals")
	assert(d_z6.d6_gate_qrf_spawned, "Opening Z6 VaultLaserGate must trigger bunker QRF counter-attack")
	var m_z6 := CampaignData.get_mission("z6")
	for rk_z6: String in ["intro", "act1", "side", "act2", "act3", "on_metro", "on_door", "on_attack"]:
		assert(m_z6.radio_script.has(rk_z6) and not (m_z6.radio_script[rk_z6] as Array).is_empty(), "Z6 radio_script missing " + rk_z6)
	_ended_count = 0
	d_z6.economy.remove_building(d_z6.mission_d6_core_id)
	d_z6._check_outcome()
	assert(d_z6.match_ending and d_z6.match_end_won and _ended_count == 0, "Z6 destroying Proxy Core must trigger victory outro")
	d_z6.advance_match(3.2)
	assert(_ended_count == 1 and _last_won, "Z6 must emit win after 3s outro delay once Proxy Core is destroyed")
	d_z6.sound.silence()
	d_z6.queue_free()
	await process_frame

	# 5f-bis. Automated live-combat Z6 raid playthrough proving Z6 is genuinely beatable with tactics + Q EMP
	var d_z6_play := _spawn_district(0, 1, "z6")
	await process_frame
	var z6_stages: Array = [
		{"cell": Vector2i(11, 10), "mp": 0, "emp": Vector2i(-1, -1), "max_t": 45.0},
		{"cell": Vector2i(20, 17), "mp": -1, "emp": Vector2i(20, 15), "max_t": 40.0},
		{"cell": Vector2i(24, 22), "mp": 1, "emp": Vector2i(29, 25), "max_t": 65.0},
		{"cell": Vector2i(30, 18), "mp": -1, "emp": Vector2i(-1, -1), "max_t": 22.0},
		{"cell": Vector2i(35, 22), "mp": 2, "emp": Vector2i(37, 20), "max_t": 65.0},
		{"cell": Vector2i(39, 33), "mp": -1, "emp": Vector2i(40, 32), "max_t": 55.0},
		{"cell": Vector2i(40, 39), "mp": -2, "emp": Vector2i(40, 39), "max_t": 85.0}
	]
	var z6_sim_t := 0.0
	for st_v: Variant in z6_stages:
		var st: Dictionary = st_v
		if d_z6_play.match_ending or d_z6_play.match_over:
			break
		var st_cell: Vector2i = st.cell
		var st_emp: Vector2i = st.emp
		var st_mp: int = int(st.mp)
		var st_t := 0.0
		var st_max: float = float(st.max_t)
		var re_cmd := 0.0
		var emp_used := false
		while st_t < st_max and not d_z6_play.match_ending and not d_z6_play.match_over:
			var p_ids: Array[int] = []
			var near_goal := 0
			var goal_w: Vector3 = d_z6_play.grid.cell_center(st_cell)
			for u_v: Variant in d_z6_play.combat.units.values():
				var u: Dictionary = u_v
				if int(u.team) == 0:
					p_ids.append(int(u.id))
					if Vector3(u.pos).distance_to(goal_w) <= 7.5:
						near_goal += 1
			if p_ids.is_empty():
				break
			if not emp_used and st_emp.x >= 0 and d_z6_play.combat.can_use_ability(0):
				var emp_w: Vector3 = d_z6_play.grid.cell_center(st_emp)
				for pid: int in p_ids:
					if Vector3(d_z6_play.combat.units[pid].pos).distance_to(emp_w) <= 16.0:
						d_z6_play.combat.use_ability(emp_w, 0)
						emp_used = true
						break
			if re_cmd <= 0.0:
				re_cmd = 3.0
				if st_mp == -2 and near_goal >= 1 and d_z6_play.economy.buildings.has(d_z6_play.mission_d6_core_id):
					var vault_enemies := 0
					for eu_v: Variant in d_z6_play.combat.units.values():
						var eu: Dictionary = eu_v
						if int(eu.team) == 1 and Vector3(eu.pos).distance_to(goal_w) <= 14.0:
							vault_enemies += 1
					if vault_enemies == 0:
						d_z6_play.combat.command_target(p_ids, "building", d_z6_play.mission_d6_core_id, 0)
					else:
						d_z6_play.combat.command_attack_move(p_ids, st_cell, false, 0)
				else:
					d_z6_play.combat.command_attack_move(p_ids, st_cell, false, 0)
			d_z6_play.advance_match(0.25)
			st_t += 0.25
			z6_sim_t += 0.25
			re_cmd -= 0.25
			if st_mp >= 0 and int(d_z6_play.economy.metro_points[st_mp].owner) == 0:
				break
			elif st_mp == -1 and near_goal >= maxi(2, p_ids.size() / 2) and st_t >= 6.0:
				var foe_near := 0
				for eu_v2: Variant in d_z6_play.combat.units.values():
					var eu2: Dictionary = eu_v2
					if int(eu2.team) == 1 and Vector3(eu2.pos).distance_to(goal_w) <= 11.0:
						foe_near += 1
				if foe_near == 0:
					break
	var z6_survivors := _team_unit_count(d_z6_play.combat, 0)
	print("Z6_PLAYTHROUGH won=%s survivors=%d elapsed=%.1fs" % [str(d_z6_play.match_ending and d_z6_play.match_end_won), z6_survivors, z6_sim_t])
	assert(d_z6_play.match_ending and d_z6_play.match_end_won and z6_survivors >= 3, "Z6 automated live-combat raid must be winnable with >=3 survivors (won=%s surv=%d t=%.1fs)" % [str(d_z6_play.match_ending and d_z6_play.match_end_won), z6_survivors, z6_sim_t])
	d_z6_play.sound.silence()
	d_z6_play.queue_free()
	await process_frame

	# 5e. F7 (Kremlin Finale): Fortified AI base + Uber-Units + self-repair
	var d_f7 := _spawn_district(1, 2, "f7")
	await process_frame
	var ai_turrets := 0
	var ai_fac := 0
	for b: Dictionary in d_f7.economy.buildings.values():
		if b.team == 1 and b.kind == "turret": ai_turrets += 1
		if b.team == 1 and b.kind == "factory": ai_fac += 1
	assert(ai_turrets >= 4 and ai_fac >= 1, "F7 must prebuild fortified AI base (%d turrets, %d factory)" % [ai_turrets, ai_fac])
	assert(d_f7.economy.balances[0] == 2200, "F7 player starting credits must be 2200 (got %d)" % d_f7.economy.balances[0])
	assert(d_f7.commander.next_wave_at >= 44.0 and d_f7.commander.next_wave_at <= 52.0, "F7 first wave delay must match balance override (~48s)")
	assert(bool(d_f7.objectives_rows["primary_goal"].get("primary", false)) and not bool(d_f7.objectives_rows["metro"].get("primary", true)), "F7 must classify primary_goal as primary and metro as secondary")
	assert(d_f7.combat.is_unit_allowed("mammoth_zhek") and d_f7.panel.unit_cards.mammoth_zhek.button.visible, "F7 must unlock Mammoth-ZHEK")
	var built_fac := false
	for fy in range(1, 12):
		if built_fac: break
		for fx in range(1, 12):
			var fac_rect := Rect2i(Vector2i(fx, fy), d_f7.economy.DATA.factory.size)
			if d_f7.grid.reserve_footprint(fac_rect, 998):
				d_f7.economy._make_building("factory", fac_rect, 1.0, true, 0)
				built_fac = true
				break
	assert(built_fac, "Must find free site for F7 test factory")
	assert(d_f7.combat.train("mammoth_zhek", 0), "F7 player must be able to train Mammoth-ZHEK: " + d_f7.combat.train_reason("mammoth_zhek", 0))
	var motion_cls := preload("res://scripts/combat_motion.gd")
	assert(motion_cls.radius("eva_mech") > 1.0 and motion_cls.radius("mammoth_zhek") > 1.0, "Uber-units must use heavy collision radius")
	var u_mam: Dictionary = d_f7.combat._spawn("mammoth_zhek", 0, Vector2i(7, 7))
	assert(not u_mam.is_empty(), "Must spawn mammoth_zhek cleanly")
	u_mam.hp = 1000.0
	d_f7.combat.advance(1.0)
	assert(float(u_mam.hp) > 1005.0, "Uber-unit passive HP regen must heal")
	assert(d_f7.economy.faction_for(1) == 2, "F7 enemy must use dedicated 3rd faction RKN (faction=2)")
	assert(d_f7.economy.building_title("yard", 2) == "Цитадель РКН", "RKN faction must have custom building titles")
	d_f7.troops.sync([])
	var found_rkn_unit := false
	var found_ally_unit := false
	for u_f7: Dictionary in d_f7.combat.units.values():
		if int(u_f7.team) == 1 and str(u_f7.kind).begins_with("rkn_"):
			found_rkn_unit = true
		if int(u_f7.team) == 0 and bool(u_f7.get("ally", false)):
			found_ally_unit = true
	assert(found_rkn_unit, "F7 enemy must spawn dedicated RKN faction units")
	assert(found_ally_unit and d_f7.f7_ally_building_ids.size() >= 3, "F7 must spawn active Allied Wing outpost and units")
	# Verify all RKN enemy buildings spawn strictly in the northern sector (z <= 22), never overlapping southern bases
	for eb_chk: Dictionary in d_f7.economy.buildings.values():
		if int(eb_chk.team) == 1:
			assert(int(eb_chk.rect.position.y) <= 22, "F7 RKN building %s must be in northern base/fortifications, got %s" % [str(eb_chk.kind), str(eb_chk.rect.position)])
	# Verify Allied units are NOT controllable by player and allied buildings cannot be sold
	d_f7._handle_army_hotkey(KEY_F2)
	for sid_f7: int in d_f7.selected:
		assert(not bool(d_f7.combat.units[sid_f7].get("ally", false)), "F2 must never select autonomous allied units")
	assert(d_f7.economy.sell_building(int(d_f7.f7_ally_building_ids[0]), 0) == 0, "Player must not be able to sell allied base buildings")
	# Verify losing the entire Allied base causes immediate defeat
	var d_f7_ally_loss := _spawn_district(0, 2, "f7")
	await process_frame
	for abid_loss: int in d_f7_ally_loss.f7_ally_building_ids.duplicate():
		if d_f7_ally_loss.economy.buildings.has(abid_loss):
			d_f7_ally_loss.economy.remove_building(abid_loss)
	d_f7_ally_loss._check_outcome()
	assert(d_f7_ally_loss.match_ending and not d_f7_ally_loss.match_end_won, "Destroying the F7 Allied base must trigger immediate defeat")
	d_f7_ally_loss.sound.silence()
	d_f7_ally_loss.queue_free()
	await process_frame
	for ag_f7: Dictionary in d_f7.ambient_life.agents:
		assert(str(ag_f7.kind) != "peace_rover", "F7 must not mix peaceful rovers with enemy RKN rovers")
	assert(is_instance_valid(d_f7.audio_arena) and d_f7.audio_arena._spec_frames > 1000, "F7 AudioReactiveArena must load baked FFT spectrum cleanly")
	d_f7.audio_arena._process(0.1)
	assert(d_f7.audio_arena._city_lamp_mat != null, "F7 AudioReactiveArena must bind District_city_lamp ShaderMaterial for music-reactive building windows")
	assert(float(d_f7.audio_arena._city_lamp_mat.get_shader_parameter("audio_react")) >= 0.4, "F7 building windows must receive active audio_react level")
	assert(ResourceLoader.exists("res://assets/models/rkn_boss.glb"), "Missing rkn_boss.glb model")
	for kr_glb: String in ["kremlin_spasskaya.glb", "kremlin_basil.glb", "kremlin_ai_citadel.glb", "kremlin_banner_node.glb"]:
		assert(ResourceLoader.exists("res://assets/models/" + kr_glb), "Missing Kremlin finale model: " + kr_glb)
	var m_f7 := CampaignData.get_mission("f7")
	for rk_f7: String in ["intro", "act1", "side", "act2", "act3", "on_metro", "on_factory", "on_attack", "on_ruin"]:
		assert(m_f7.radio_script.has(rk_f7) and not (m_f7.radio_script[rk_f7] as Array).is_empty(), "F7 radio_script missing " + rk_f7)
	# Verify F7 enemy Citadel starts fully powered & all 6 fortification turrets have autonomous power
	assert(int(d_f7.economy.supply_by_team[1]) >= int(d_f7.economy.demand_by_team[1]), "F7 RKN Citadel must start with full power (%d/%d)" % [int(d_f7.economy.supply_by_team[1]), int(d_f7.economy.demand_by_team[1])])
	var f7_turrets := 0
	for eb_t: Dictionary in d_f7.economy.buildings.values():
		if int(eb_t.team) == 1 and str(eb_t.kind) == "turret":
			assert(bool(eb_t.get("autonomous_power", false)), "F7 RKN fortification turrets must have autonomous_power")
			f7_turrets += 1
	assert(f7_turrets >= 4, "F7 must spawn >=4 powered RKN fortification turrets")
	# Verify Allied Truce Beacon reinforcements (1st = Order, 2nd = Syndicate + EMP, 3rd = +500 cr)
	var pre_beacon_u := _team_unit_count(d_f7.combat, 0)
	d_f7.economy.metro_points[0].owner = 0
	d_f7._on_metro_captured(0, 0, Vector3(d_f7.economy.metro_points[0].pos))
	assert(_team_unit_count(d_f7.combat, 0) >= pre_beacon_u + 2, "F7 Beacon 1 must spawn Order allied reinforcements")
	d_f7.combat.ability_cd[0] = 40.0
	d_f7.economy.metro_points[1].owner = 0
	d_f7._on_metro_captured(1, 0, Vector3(d_f7.economy.metro_points[1].pos))
	assert(float(d_f7.combat.ability_cd[0]) <= 0.01, "F7 Beacon 2 must recharge EMP")
	var pre_b3_bal: int = int(d_f7.economy.balances[0])
	d_f7.economy.metro_points[2].owner = 0
	d_f7._on_metro_captured(2, 0, Vector3(d_f7.economy.metro_points[2].pos))
	assert(int(d_f7.economy.balances[0]) >= pre_b3_bal + 500, "F7 Beacon 3 must award +500 credits")
	# Verify touch bar + ability_unlocked sync does not error on F7 or standard missions
	d_f7._build_touch_bar()
	d_f7._enable_touch_mode()
	d_f7._refresh_touch_bar()
	assert(is_instance_valid(d_f7.touch_ability_btn) and d_f7.touch_ability_btn.visible == d_f7.combat.ability_unlocked, "Touch ability button must sync with combat.ability_unlocked")
	_ended_count = 0
	# Removing enemy yard alone keeps Phase 0 and reveals remaining core buildings
	for bid_y in d_f7.economy.buildings.keys():
		var by: Dictionary = d_f7.economy.buildings[bid_y]
		if int(by.team) == 1 and str(by.kind) == "yard":
			d_f7.economy.remove_building(bid_y)
	d_f7._check_outcome()
	assert(d_f7.f7_boss_phase == 0 and d_f7.fog.reveal_enemy_buildings, "Destroying F7 enemy yard while factories/barracks remain must reveal remaining enemy buildings")
	# Removing remaining core structures (leaving turrets/generators) must auto-collapse perimeter and trigger Phase-2 Boss
	for bid_f7 in d_f7.economy.buildings.keys():
		var bf: Dictionary = d_f7.economy.buildings[bid_f7]
		if int(bf.team) == 1 and str(bf.kind) in ["factory", "barracks", "refinery"]:
			d_f7.economy.remove_building(bid_f7)
	d_f7._check_outcome()
	var stray_f7 := 0
	for bf_rem: Dictionary in d_f7.economy.buildings.values():
		if int(bf_rem.team) == 1:
			stray_f7 += 1
	assert(stray_f7 == 0, "F7 core collapse must clear remaining isolated enemy turrets/generators")
	assert(d_f7.f7_boss_phase == 1 and not d_f7.match_ending, "Destroying F7 enemy core structures must trigger Phase-2 Boss instead of ending")
	assert(d_f7.combat.units.has(d_f7.f7_boss_id) and str(d_f7.combat.units[d_f7.f7_boss_id].kind) == "rkn_boss", "Phase 2 must spawn rkn_boss")
	assert(is_equal_approx(float(d_f7.combat.units[d_f7.f7_boss_id].max_hp), 7600.0), "Rebalanced F7 boss on diff=2 must have 7600 HP (got %.1f)" % float(d_f7.combat.units[d_f7.f7_boss_id].max_hp))
	# Verify boss does NOT receive passive uber combat HP regeneration
	d_f7.combat.units[d_f7.f7_boss_id].hp = 7500.0
	d_f7.combat.advance(1.0)
	assert(float(d_f7.combat.units[d_f7.f7_boss_id].hp) <= 7500.01, "F7 boss must not passively regenerate HP in combat")
	d_f7.combat.units[d_f7.f7_boss_id].hp = 7600.0
	assert(bool(d_f7.objectives_rows["boss"].get("primary", false)) and bool(d_f7.objectives_done.get("primary_goal", false)), "F7 Phase 2 must mark Phase-1 primary_goal done and boss row primary=true")
	assert(is_instance_valid(d_f7.boss_hud_panel) and d_f7.boss_hud_panel.visible, "Phase 2 must display Boss HUD bar")
	d_f7.troops.sync([])
	var bv_f7: Dictionary = d_f7.troops.views[d_f7.f7_boss_id]
	assert(not bool(bv_f7.get("is_rover", true)), "Final boss must use giant Roskomnadzor-chan 3D model, not rover skin")
	assert(is_instance_valid(bv_f7.get("leg_l")) and is_instance_valid(bv_f7.get("leg_r")) and is_instance_valid(bv_f7.get("shin_l")) and is_instance_valid(bv_f7.get("shin_r")) and is_instance_valid(bv_f7.get("arm_r")) and is_instance_valid(bv_f7.get("wing_l")) and is_instance_valid(bv_f7.get("wing_r")) and is_instance_valid(bv_f7.get("hair_l")), "Articulated Mecha-Kaiju rkn_boss.glb must expose LegL/R, ShinL/R, ArmR, WingL/R, HairL joints")
	# Verify ArtCraft PBR textures, AniCraft Boss HUD icon, EffectCraft Ban-Hammer VFX, and SoundCraft SFX
	for pbr_k: String in ["pbr_cobble_normal", "pbr_cobble_orm", "pbr_asphalt_normal", "pbr_asphalt_orm", "pbr_facade_normal", "pbr_facade_orm"]:
		var ptex := load("res://assets/textures/%s.png" % pbr_k) as Texture2D
		assert(ptex != null and ptex.get_width() == 512 and ptex.get_height() == 512, "ArtCraft PBR map %s must load as 512x512 Texture2D" % pbr_k)
	var badge_tex := load("res://assets/textures/ui_rkn_boss_anim.png") as Texture2D
	assert(badge_tex != null and badge_tex.get_width() == 512 and badge_tex.get_height() == 64, "AniCraft Boss HUD strip must load as 512x64 Texture2D")
	var ban_fx_tex := load("res://assets/textures/fx_ban_stamp_sheet.png") as Texture2D
	assert(ban_fx_tex != null and ban_fx_tex.get_width() == 1024 and ban_fx_tex.get_height() == 128, "EffectCraft Ban-Hammer sheet must load as 1024x128 Texture2D")
	assert(is_instance_valid(d_f7.boss_hud_icon) and d_f7.boss_hud_atlas != null, "BossHudPanel must mount animated AniCraft BossHudIcon")
	for sfx_k: String in ["ban_hammer", "rkn_siren", "orbital_emp"]:
		assert(d_f7.sound.streams.has(sfx_k) and d_f7.sound.streams[sfx_k] is AudioStream, "SoundCraft stream '%s' must be loaded in SoundBank" % sfx_k)
	assert(not d_f7.troops.effects._ban_frame_mats.is_empty(), "EffectCraft Ban-Hammer shockwave frame materials must be prebuilt")
	d_f7.troops.effects.spawn_ban_shockwave(Vector3.ZERO, 3.5)
	assert(d_f7.combat.has_signal("boss_pulse_warn"), "CombatSim must expose boss_pulse_warn telegraph signal")
	d_f7.tactics.add_boss_telegraph(Vector3.ZERO, 12.5, 0.85)
	assert(d_f7.tactics.boss_telegraphs.size() == 1, "TacticalOverlay must record active boss Ban-Hammer telegraph")
	d_f7.troops.effects.spawn_water_splash(Vector3.ZERO, true)
	d_f7.troops.effects.spawn_water_bubbles(Vector3.ZERO, 3)
	d_f7.tactics.build_range_pos = Vector3(4.0, 0.0, 4.0)
	d_f7.tactics.build_range_rad = 11.0
	d_f7.tactics.queue_redraw()
	d_f7.tactics.build_range_rad = 0.0
	# Verify spherical Moscow HDRI sky panoramas and PanoramaSkyMaterial storm->dawn switching
	for hdri_k: String in ["moscow_sky_day", "moscow_sky_storm"]:
		var htex := load("res://assets/textures/%s.hdr" % hdri_k) as Texture2D
		assert(htex != null and htex.get_width() == 1024 and htex.get_height() == 512, "HDRI sky %s must load as 1024x512 Texture2D" % hdri_k)
	var f7_env_node := d_f7.get_node("Environment") as WorldEnvironment
	assert(f7_env_node != null and f7_env_node.environment.sky.sky_material is PanoramaSkyMaterial, "District WorldEnvironment must use PanoramaSkyMaterial HDRI")
	assert(d_f7.day_night._using_storm_hdri, "F7 Kremlin storm must activate moscow_sky_storm.hdr")
	# Verify Phase 2.5 Overdrive at <= 50% HP + Allied Hero Drop + REAL combat boss kill + Golden Dawn
	d_f7.troops.sync([])
	assert(d_f7.troops.views.has(d_f7.f7_boss_id), "F7 boss view must be spawned before real combat test")
	d_f7.combat.ability_cd[0] = 50.0
	var f7_strike_ids: Array[int] = []
	var f7_strike_spec := [
		["mammoth_zhek", Vector2i(24, 15)],
		["craft", Vector2i(21, 16)], ["craft", Vector2i(23, 16)], ["craft", Vector2i(25, 16)], ["craft", Vector2i(27, 16)],
		["howitzer", Vector2i(21, 18)], ["howitzer", Vector2i(24, 18)], ["howitzer", Vector2i(27, 18)]
	]
	for sp_item: Array in f7_strike_spec:
		var sc_f7: Vector2i = d_f7.combat._nearest_free_cell(Vector2i(sp_item[1]))
		var su_f7: Dictionary = d_f7.combat._spawn(str(sp_item[0]), 0, sc_f7)
		if not su_f7.is_empty():
			f7_strike_ids.append(int(su_f7.id))
	assert(f7_strike_ids.size() == 8, "Must spawn 8-unit late-game strike squad for F7 boss combat test")
	d_f7.combat.command_target(f7_strike_ids, "unit", d_f7.f7_boss_id, 0)
	var od_verified := false
	var pre_od_u := _team_unit_count(d_f7.combat, 0)
	var q_used := false
	var boss_kill_steps := 0
	for _sim_i in 700:
		boss_kill_steps += 1
		if not od_verified and not d_f7.f7_overdrive:
			pre_od_u = _team_unit_count(d_f7.combat, 0)
		d_f7.audio_arena._process(0.1)
		d_f7.advance_match(0.1)
		if not od_verified and d_f7.f7_overdrive:
			od_verified = true
			assert(d_f7.audio_arena.overdrive, "F7 boss <=50% HP must trigger AudioReactiveArena overdrive")
			assert(_team_unit_count(d_f7.combat, 0) >= pre_od_u + 1 and float(d_f7.combat.ability_cd[0]) <= 0.01, "F7 Overdrive must drop EVA-015 + Mammoth-ZHEK and recharge ability")
		if od_verified and not q_used and d_f7.combat.units.has(d_f7.f7_boss_id) and float(d_f7.combat.ability_cd[0]) <= 0.01:
			q_used = true
			d_f7.combat.use_ability(Vector3(d_f7.combat.units[d_f7.f7_boss_id].pos), 0)
		if not d_f7.combat.units.has(d_f7.f7_boss_id):
			break
	assert(od_verified, "Real combat fire must trigger F7 boss Overdrive naturally at <=50% HP")
	assert(not d_f7.combat.units.has(d_f7.f7_boss_id), "Realistic army must kill rebalanced rkn_boss within 70s (survived after %d steps)" % boss_kill_steps)
	assert(d_f7.troops.dying_bosses.size() == 1, "Defeated F7 boss must enter multi-stage dying_bosses collapse animation")
	assert(d_f7.f7_boss_phase == 2 and d_f7.match_ending and d_f7.match_end_won, "Defeating rkn_boss must win F7 finale")
	assert(d_f7.weather_rain.forced_rain == 0.0 and d_f7.day_night.hour >= 6.0 and d_f7.day_night.hour <= 6.5, "Defeating F7 boss must clear rain and trigger golden dawn")
	assert(not d_f7.day_night._using_storm_hdri and d_f7.day_night.pano_sky.panorama == d_f7.day_night._sky_day_tex, "Golden dawn must switch PanoramaSkyMaterial back to moscow_sky_day.hdr")
	d_f7.advance_match(3.2)
	for _bi in 55:
		d_f7.troops._process(0.05)
	assert(d_f7.troops.dying_bosses.is_empty(), "Boss collapse animation must clean up after completion")
	assert(_ended_count == 1 and _last_won, "F7 must emit win after 3s outro delay once boss is defeated")
	d_f7.sound.silence()
	d_f7.queue_free()
	await process_frame

	# Verify F7 on Chill difficulty (diff=0) with Syndicate EMP (Q) stun, windup cancel & overload damage
	var d_f7_syn := _spawn_district(0, 0, "f7")
	await process_frame
	for bid_syn in d_f7_syn.economy.buildings.keys().duplicate():
		var bs: Dictionary = d_f7_syn.economy.buildings[bid_syn]
		if int(bs.team) == 1:
			d_f7_syn.economy.remove_building(bid_syn)
	d_f7_syn._check_outcome()
	assert(d_f7_syn.f7_boss_phase == 1 and d_f7_syn.combat.units.has(d_f7_syn.f7_boss_id), "Syndicate F7 must enter Phase 2 boss fight")
	var syn_boss: Dictionary = d_f7_syn.combat.units[d_f7_syn.f7_boss_id]
	assert(is_equal_approx(float(syn_boss.max_hp), 5000.0), "F7 boss on Chill (diff=0) must have 5000 HP (got %.1f)" % float(syn_boss.max_hp))
	syn_boss["boss_pulse_windup"] = 1.2
	d_f7_syn.combat.ability_cd[0] = 0.0
	assert(d_f7_syn.combat.use_ability(Vector3(syn_boss.pos), 0), "Syndicate EMP (Q) must fire cleanly")
	assert(float(syn_boss.get("emp_timer", 0.0)) >= 3.9, "Syndicate EMP (Q) must stun rkn_boss for 4.0s")
	assert(is_equal_approx(float(syn_boss.get("boss_pulse_windup", -1.0)), 0.0), "Syndicate EMP (Q) must interrupt rkn_boss Ban-Hammer windup")
	assert(float(syn_boss.hp) <= 5000.0 - 350.0, "Syndicate EMP (Q) must deal >=360 overload damage to rkn_boss (hp=%.1f)" % float(syn_boss.hp))
	d_f7_syn.sound.silence()
	d_f7_syn.queue_free()
	await process_frame

	# Verify F7 playable from Order of the Mortgage faction (faction=1) with Syndicate beacons & Artillery recharge
	var d_f7_ord := _spawn_district(1, 2, "f7")
	await process_frame
	var pre_ord_u := _team_unit_count(d_f7_ord.combat, 0)
	d_f7_ord.economy.metro_points[0].owner = 0
	d_f7_ord._on_metro_captured(0, 0, Vector3(d_f7_ord.economy.metro_points[0].pos))
	assert(_team_unit_count(d_f7_ord.combat, 0) >= pre_ord_u + 2, "F7 Order Beacon 1 must spawn Syndicate reinforcements")
	d_f7_ord.combat.ability_cd[0] = 40.0
	d_f7_ord.economy.metro_points[1].owner = 0
	d_f7_ord._on_metro_captured(1, 0, Vector3(d_f7_ord.economy.metro_points[1].pos))
	assert(float(d_f7_ord.combat.ability_cd[0]) <= 0.01, "F7 Order Beacon 2 must recharge Artillery (Q)")
	d_f7_ord.sound.silence()
	d_f7_ord.queue_free()
	await process_frame

	# 5e-bis. Remaining 8 missions live scene + balance curve + M5/M6 signature checks
	for rem_id: String in ["z3", "z6", "m1", "m2", "m3", "m4", "m5", "m6"]:
		var rm: Dictionary = CampaignData.get_mission(rem_id)
		var rm_fac: int = int(rm.faction)
		var rm_foe: int = 2 if rem_id in ["m5", "m6"] else (1 - rm_fac)
		var d_rm := _spawn_district(rm_fac, rm_foe, rem_id)
		await process_frame
		var rm_bal: Dictionary = rm.get("balance", {})
		assert(d_rm.economy.balances[0] == int(rm_bal.get("player_credits", 1100)), "Mission %s starting credits mismatch (%d)" % [rem_id, d_rm.economy.balances[0]])
		assert(_team_unit_count(d_rm.combat, 0) >= 3, "Mission %s must spawn >= 3 starting player units" % rem_id)
		if rem_id == "m1":
			assert(str(rm.get("mission_type", "")) == "sabotage" and d_rm.mission_jammer_ids.size() == 3 and d_rm.economy.enemy_no_base, "M1 must be sabotage with 3 guarded Sound-Stages and enemy_no_base")
			for m1_jid: int in d_rm.mission_jammer_ids:
				assert(str(d_rm.economy.buildings[m1_jid].kind) == "sound_stage", "M1 Arbat targets must spawn as 3D sound_stage buildings")
			d_rm.base.sync()
			var m1_sv: Dictionary = d_rm.base.structures[d_rm.mission_jammer_ids[0]]
			assert(is_instance_valid(m1_sv.get("beacon")) and is_instance_valid(m1_sv.get("jwave")) and not is_instance_valid(m1_sv.get("head")), "M1 sound_stage must mount Neon Beacon + JammerWave and no radar dish Head")
			assert(d_rm.get_node_or_null("Scenery/District_moscow_metro") == null, "M1 Arbat must render dedicated 3D switchboard kiosks instead of subway pavilions")
			d_rm.economy.metro_points[0].owner = 0
			d_rm._on_metro_captured(0, 0, Vector3(d_rm.economy.metro_points[0].pos))
			assert(bool(d_rm.objectives_done.get("metro", false)), "M1 capturing Arbat switchboard must complete 'metro' secondary objective")
			var is_arbat_car_road := func(cx: int, cz: int) -> bool:
				if not d_rm.grid.is_inside(Vector2i(cx, cz)) or int(d_rm.grid.kind_at(Vector2i(cx, cz))) != d_rm.grid.Tile.ROAD:
					return false
				return not ((cx >= 15 and cx <= 30 and cz >= 20 and cz <= 25) or (cx >= 21 and cx <= 24 and cz >= 15 and cz <= 30))
			for ar_r: Rect2i in d_rm.grid.ruins:
				for rz in range(ar_r.position.y, ar_r.end.y):
					for rx in range(ar_r.position.x, ar_r.end.x):
						for d_xy: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
							assert(not is_arbat_car_road.call(rx + d_xy.x, rz + d_xy.y), "M1 Arbat ruin %s must keep >=1 cell sidewalk clearance from car roads" % str(ar_r))
			for ar_lm_k: String in d_rm.grid.landmark_plots:
				var ar_lm: Rect2i = d_rm.grid.landmark_plots[ar_lm_k]
				for rz in range(ar_lm.position.y, ar_lm.end.y):
					for rx in range(ar_lm.position.x, ar_lm.end.x):
						for d_xy: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
							assert(not is_arbat_car_road.call(rx + d_xy.x, rz + d_xy.y), "M1 Arbat landmark %s must keep >=1 cell sidewalk clearance from car roads" % ar_lm_k)
		elif rem_id == "m2":
			assert(d_rm.economy.player_no_base and d_rm.economy.enemy_no_base and d_rm.mission_pow_mode and d_rm.mission_d6_core_id >= 0 and d_rm.d6_no_qrf, "M2 must be no-base POW rescue + Feeder Core raid without heavy QRF")
			assert(d_rm.has_node("Scenery/FloodedCanal") and d_rm.has_node("Scenery/MetroFloorNorth") and d_rm.has_node("Scenery/MetroFloorSouth") and d_rm.has_node("Scenery/PowCage"), "M2 must expose open FloodedCanal with split floor and 3D PowCage")
			assert(d_rm.base.ore_lights.is_empty(), "M2 must have 0 unused lithium deposits in no-base mode")
			assert(d_rm.get_node("Scenery/MetroLights").get_child_count() == 8, "M2 must spawn 8-zone OmniLight3D metro lights")
			assert(bool(d_rm.get_node("Scenery/MetroBlastDoor_0").get_meta("retract_down", false)), "M2 canal-bridge sluice doors must retract vertically")
			for bx_m2 in range(1, 47):
				if int(d_rm.grid.kind_at(Vector2i(bx_m2, 24))) == d_rm.grid.Tile.ROAD:
					assert(d_rm.grid.is_walkable(Vector2i(bx_m2, 23)) and d_rm.grid.is_walkable(Vector2i(bx_m2, 28)), "M2 bridge column x=%d must connect cleanly on both north and south canal banks" % bx_m2)
			for wx_m2 in range(37, 42):
				for wz_m2 in range(24, 28):
					assert(int(d_rm.grid.kind_at(Vector2i(wx_m2, wz_m2))) == d_rm.grid.Tile.WATER, "M2 eastern canal (%d,%d) must remain continuous water" % [wx_m2, wz_m2])
			assert(d_rm.grid.ruins.size() >= 1 and d_rm.grid.ruins[0].size.x == 4, "M2 west corridor barricade must span full 4-cell width")
			assert(d_rm.grid.metro_cells.size() == 3 and d_rm.grid.metro_cells[0] == Vector2i(11, 4) and d_rm.grid.metro_cells[1] == Vector2i(24, 17) and d_rm.grid.metro_cells[2] == Vector2i(11, 30), "M2 pump stations must sit at (11,4), (24,17), (11,30)")
			assert(d_rm.grid.blast_doors.size() == 3 and bool(d_rm.grid.blast_doors[2].get("require_all_terminals", false)) and not bool(d_rm.grid.blast_doors[2].open), "M2 must seal SE Feeder Hall behind Blast Door #2 requiring all 3 pumps")
			assert(int(d_rm.grid.kind_at(Vector2i(36, 35))) == d_rm.grid.Tile.RUBBLE and not d_rm.grid.is_walkable(Vector2i(34, 35)), "M2 SE Feeder Hall entrance must be hermetically sealed at z=35")
			var m2_eng_cnt := 0
			var m2_se_foes := 0
			for m2_u: Dictionary in d_rm.combat.units.values():
				if int(m2_u.team) == 0 and str(m2_u.kind) == "engineer":
					m2_eng_cnt += 1
				elif int(m2_u.team) == 1:
					var m2_uc: Vector2i = d_rm.grid.world_to_cell(Vector3(m2_u.pos))
					if m2_uc.x >= 36 and m2_uc.y >= 33:
						m2_se_foes += 1
			assert(m2_eng_cnt >= 2, "M2 must start with >= 2 player mechanics (got %d)" % m2_eng_cnt)
			assert(m2_se_foes >= 7, "M2 SE Main Feeder Hall must be heavily defended (>= 7 guards, got %d)" % m2_se_foes)
			var m2_da := preload("res://scripts/district_art.gd")
			var m2_ruin_pieces := 0
			if m2_da.ruin_slices.has(0):
				for m2_sk: String in (m2_da.ruin_slices[0] as Dictionary):
					m2_ruin_pieces += ((m2_da.ruin_slices[0] as Dictionary)[m2_sk] as Vector2i).y
			assert(m2_ruin_pieces >= 20, "M2 west tunnel cave-in barricade must use detailed multi-piece debris (got %d)" % m2_ruin_pieces)
		elif rem_id == "m3":
			var pre_m3_u := _team_unit_count(d_rm.combat, 0)
			d_rm._on_metro_captured(0, 0, Vector3.ZERO)
			var m3_unlocked: bool = ("m3_garages_unlocked" in d_rm and (d_rm.get("m3_garages_unlocked") as Dictionary).has(0)) or ("m3_garage_unlocked" in d_rm and bool(d_rm.get("m3_garage_unlocked")))
			assert(m3_unlocked and _team_unit_count(d_rm.combat, 0) >= pre_m3_u + 2, "M3 capturing first Dispatcher must unlock BTI Garage and spawn +2 APCs")
		elif rem_id == "m4":
			assert(d_rm.mission_lab_mode and d_rm.secret_lab_cell == Vector2i(30, 20), "M4 must enable Kosmos-66 secret_lab dual-victory at (30, 20)")
			assert(d_rm.mission_timer_left > 535.0 and d_rm.mission_timer_left <= 540.0, "M4 timer must be 540s (9 min)")
			assert(d_rm.commander.next_wave_at >= 84.0, "M4 first wave delay must stay >= 84s")
			var m4_static_cnt := 0
			for m4_u: Dictionary in d_rm.combat.units.values():
				if int(m4_u.team) == 1 and bool(m4_u.get("static_guard", false)):
					m4_static_cnt += 1
			var m4_turrets := 0
			var m4_walls := 0
			for m4_b: Dictionary in d_rm.economy.buildings.values():
				if int(m4_b.team) == 1:
					if str(m4_b.kind) == "turret" and bool(m4_b.powered) and d_rm.grid.cell_center(Rect2i(m4_b.rect).position).distance_to(d_rm.secret_lab_pos) <= 15.0:
						m4_turrets += 1
					elif str(m4_b.kind) == "wall":
						m4_walls += 1
			assert(m4_static_cnt >= 18 and m4_turrets >= 4 and m4_walls >= 5 and d_rm.economy.mines.size() >= 4, "M4 Kosmos-66 must be heavily fortified (>=18 static guards, >=4 turrets, >=5 walls, >=4 mines; got %d/%d/%d/%d)" % [m4_static_cnt, m4_turrets, m4_walls, d_rm.economy.mines.size()])
			var prev_diff: int = d_rm.commander.difficulty
			d_rm.commander.difficulty = 1
			assert(not d_rm.commander._send_wave(d_rm.commander._active_profile), "M4 static_guard units must not be swept into Wave 1 under mission difficulty=1")
			d_rm.commander._run_map_control()
			d_rm.commander._send_raid()
			d_rm.commander.difficulty = prev_diff
			for m4_u2: Dictionary in d_rm.combat.units.values():
				if bool(m4_u2.get("static_guard", false)):
					assert(str(m4_u2.order) == "guard", "M4 static_guard unit must stay on guard post")
		elif rem_id == "m5":
			d_rm.economy.metro_points[0].owner = 0
			d_rm.economy.metro_points[1].owner = 0
			assert(is_equal_approx(d_rm._ostankino_hack_rate(), 1.45), "M5 MSU holding 2 beacons must boost timer to 1.45x")
			d_rm._update_mission_timer_ui()
			assert("999" in d_rm.mission_timer_label.text, "M5 timer label must show 999 TRLN gag")
		elif rem_id == "m6":
			assert(d_rm.mission_d6_core_id >= 0 and str(d_rm.economy.buildings[d_rm.mission_d6_core_id].kind) == "gost_breaker", "M6 must spawn destructible gost_breaker objective")
			assert(float(d_rm.combat.ability_cd[0]) <= 0.01, "M6 must start with Artillery Strike Q ready")
		d_rm.advance_match(0.5)
		if rem_id == "m2":
			var m2_feeder: Dictionary = d_rm.economy.buildings[d_rm.mission_d6_core_id]
			assert(str(m2_feeder.kind) == "metro_feeder" and int(m2_feeder.team) == 0 and bool(m2_feeder.get("repair_target", false)), "M2 must spawn friendly repair_target metro_feeder")
			assert(float(m2_feeder.hp) < float(m2_feeder.max_hp) * 0.35, "M2 metro_feeder must start critically damaged")
			var hp_before_dmg: float = float(m2_feeder.hp)
			d_rm.combat._damage("building", m2_feeder, 999.0, -1)
			assert(is_equal_approx(float(m2_feeder.hp), hp_before_dmg), "M2 repair_target metro_feeder must be immune to combat damage")
			assert(not d_rm.economy.toggle_repair(d_rm.mission_d6_core_id, 0) and d_rm.economy.sell_building(d_rm.mission_d6_core_id, 0) == 0, "M2 repair_target metro_feeder must reject credit repair and selling")
			assert(not d_rm.fog.entity_visible("building", d_rm.mission_d6_core_id), "M2 damaged metro_feeder must stay hidden under fog until explored")
			var mf_view: Dictionary = d_rm.base.structures[d_rm.mission_d6_core_id]
			assert(is_instance_valid(mf_view.get("beacon")) and is_instance_valid(mf_view.get("jwave")) and not is_instance_valid(mf_view.get("head")), "M2 metro_feeder must have Beacon + JammerWave and zero spinning radio dish Head")
			var steam0 := d_rm.get_node_or_null("Scenery/MayakSteamVents/Steam_0")
			assert(steam0 != null, "M2 must keep MayakSteamVents/Steam_0")
			for st_c: Node in steam0.get_children():
				if st_c is MeshInstance3D and st_c.mesh is SphereMesh:
					assert((st_c.mesh as SphereMesh).radius <= 0.25, "M2 terminal steam wisps must stay compact (radius <= 0.25)")
			var has_rank_corridor := false
			for cr_v: Dictionary in d_rm.economy.crates.values():
				if Vector2i(cr_v.cell) == Vector2i(39, 32):
					has_rank_corridor = true
			assert(has_rank_corridor, "M2 rank crate must sit at (39, 32) clear of terminal bottleneck")
			# Verify engineer-only pump repair & Door #2 opening ONLY after all 3 pumps are repaired
			var p0_pos: Vector3 = Vector3(d_rm.economy.metro_points[0].pos)
			for fu_k: int in d_rm.combat.units.keys():
				var fu_d: Dictionary = d_rm.combat.units[fu_k]
				if int(fu_d.team) == 1 and Vector3(fu_d.pos).distance_to(p0_pos) <= 7.0:
					d_rm.combat.units.erase(fu_k)
			var m2_non_eng_id := -1
			var m2_eng_id := -1
			for pu_k: int in d_rm.combat.units.keys():
				var pu_d: Dictionary = d_rm.combat.units[pu_k]
				if int(pu_d.team) == 0:
					if str(pu_d.kind) == "engineer" and m2_eng_id < 0:
						m2_eng_id = pu_k
					elif str(pu_d.kind) != "engineer" and m2_non_eng_id < 0:
						m2_non_eng_id = pu_k
			assert(m2_non_eng_id >= 0 and m2_eng_id >= 0, "M2 must have both engineer and non-engineer units")
			d_rm.combat.units[m2_non_eng_id].pos = p0_pos + Vector3(1.5, 0.0, 0.0)
			d_rm.economy.advance_metro_capture(d_rm.combat.units, 2.0)
			assert(float(d_rm.economy.metro_points[0].progress) <= 0.001 and bool(d_rm.economy.metro_points[0].get("needs_engineer", false)), "Non-engineer must not repair M2 pump station")
			d_rm.combat.units[m2_eng_id].pos = p0_pos + Vector3(1.2, 0.0, 0.0)
			for _ri in 6:
				d_rm.economy.advance_metro_capture(d_rm.combat.units, 1.0)
			assert(int(d_rm.economy.metro_points[0].owner) == 0 and bool(d_rm.grid.blast_doors[0].open) and not bool(d_rm.grid.blast_doors[2].open), "Repairing Pump #0 must open Door #0 but keep SE Door #2 locked")
			d_rm.economy.complete_metro_hack(1, 0)
			assert(not bool(d_rm.grid.blast_doors[2].open), "SE Door #2 must remain locked after only 2/3 pumps repaired")
			d_rm.economy.complete_metro_hack(2, 0)
			assert(bool(d_rm.grid.blast_doors[2].open) and d_rm.grid.is_walkable(Vector2i(34, 35)), "Repairing all 3/3 pumps must open SE Door #2")
			assert(not steam0.visible, "Repairing M2 pump #0 must hide MayakSteamVents/Steam_0")
			for e_id: Variant in d_rm.combat.units.keys():
				if int(d_rm.combat.units[e_id].team) != 0:
					d_rm.combat.units.erase(e_id)
			var order_ids: Array = []
			for p_id: Variant in d_rm.combat.units.keys():
				if int(d_rm.combat.units[p_id].team) == 0:
					order_ids.append(p_id)
			assert(order_ids.size() == 13, "M2 must have 7 starting + 6 pump-repair reinforcement Order units (%d)" % order_ids.size())
			assert(d_rm.combat.command_move(order_ids, Vector2i(22, 31), false, 0), "M2 Order squad move across West sluice bridge must succeed")
			for _m2_step in 250:
				d_rm.advance_match(0.1)
			var dst_world: Vector3 = d_rm.grid.cell_center(Vector2i(22, 31))
			for p_id: Variant in order_ids:
				var ou: Dictionary = d_rm.combat.units[p_id]
				var ocell: Vector2i = d_rm.grid.world_to_cell(Vector3(ou.pos))
				var odist: float = Vector3(ou.pos).distance_to(dst_world)
				assert(ocell.y >= 28 and odist <= 9.0, "M2 Order unit %s stuck/short across narrow bridge (cell=%s dist=%.2f)" % [str(ou.kind), str(ocell), odist])
			# Verify repairing metro_feeder to 100% triggers victory
			m2_feeder.hp = float(m2_feeder.max_hp)
			d_rm._check_outcome()
			assert(d_rm.match_ending and d_rm.match_end_won, "Repairing M2 metro_feeder to 100% must trigger victory")
			# Verify losing all mechanics triggers immediate defeat in a fresh M2 instance
			var d_m2_loss := _spawn_district(1, 0, "m2")
			await process_frame
			for lk: int in d_m2_loss.combat.units.keys().duplicate():
				var lu: Dictionary = d_m2_loss.combat.units[lk]
				if int(lu.team) == 0 and str(lu.kind) == "engineer":
					d_m2_loss.combat.units.erase(lk)
			d_m2_loss._check_outcome()
			assert(d_m2_loss.match_ending and not d_m2_loss.match_end_won, "Losing all mechanics in M2 must immediately trigger defeat")
			d_m2_loss.queue_free()
			await process_frame
			var min_pair := 999.0
			for oi in order_ids.size():
				for oj in range(oi + 1, order_ids.size()):
					var pa: Vector3 = Vector3(d_rm.combat.units[order_ids[oi]].pos)
					var pb: Vector3 = Vector3(d_rm.combat.units[order_ids[oj]].pos)
					min_pair = minf(min_pair, Vector2(pa.x - pb.x, pa.z - pb.z).length())
			assert(min_pair >= 0.72, "M2 Order squad must not clump onto the same spot (min_pair=%.2f)" % min_pair)
			var m2_crocs: Array[Dictionary] = []
			for ag_cr: Dictionary in d_rm.ambient_life.agents:
				if str(ag_cr.kind) == "water_croc":
					m2_crocs.append(ag_cr)
			assert(m2_crocs.size() >= 2, "M2 flooded metro canal must spawn >= 2 swimming crocodiles (got %d)" % m2_crocs.size())
			d_rm.ambient_life.advance(0.6)
			for ag_cr: Dictionary in m2_crocs:
				var cpos := Vector3(ag_cr.pos)
				assert(absf(cpos.y - (-0.24)) < 0.05, "M2 crocodile must float on flooded canal surface y=-0.24 (got %.2f)" % cpos.y)
				assert(int(d_rm.grid.kind_at(d_rm.grid.world_to_cell(cpos))) == int(d_rm.grid.Tile.WATER), "M2 crocodile must stay inside Tile.WATER canal")
			d_rm.fog.add_reveal(Vector3(m2_crocs[0].pos), 3, 5.0)
			d_rm.fog.refresh()
			assert(d_rm.ambient_life.try_click(Vector3(m2_crocs[0].pos)), "Clicking revealed M2 canal crocodile must trigger response")
			assert(float(m2_crocs[0].chomp_t) > 0.0, "Clicking M2 crocodile must trigger jaw snap animation")
		elif rem_id == "m4":
			d_rm.secret_lab_captured = true
			d_rm._check_outcome()
			assert(d_rm.match_ending and d_rm.match_end_won, "M4 capturing Kosmos-66 substation must trigger dual-victory")
		elif rem_id == "m6":
			assert(d_rm.m6_boss_phase == 0, "M6 must start with m6_boss_phase=0 before vault laser gate opens")
			d_rm.grid.open_blast_door(2)
			assert(d_rm.m6_boss_phase == 1 and d_rm.combat.units.has(d_rm.m6_boss_id), "Opening M6 vault laser gate must spawn Gendo mech boss")
			var gbu: Dictionary = d_rm.combat.units[d_rm.m6_boss_id]
			assert(str(gbu.kind) == "gendo_mech" and float(gbu.hp) >= 1900.0, "M6 boss must be gendo_mech with boss HP")
			assert(d_rm.boss_hud_panel.visible, "M6 Gendo boss HUD panel must appear")
			d_rm.troops.sync(d_rm.selected)
			assert(d_rm.troops.views.has(d_rm.m6_boss_id), "M6 gendo_mech must create 3D CombatWorld view")
			var gbv: Dictionary = d_rm.troops.views[d_rm.m6_boss_id]
			assert(is_instance_valid(gbv.get("pelvis")) and is_instance_valid(gbv.get("leg_l")) and is_instance_valid(gbv.get("leg_r")) and is_instance_valid(gbv.get("shin_l")) and is_instance_valid(gbv.get("shin_r")), "M6 gendo_mech must expose bipedal rig joints")
			d_rm.economy.transfer_building(d_rm.mission_d6_core_id, 0, 1)
			d_rm._check_outcome()
			assert(not d_rm.match_ending, "M6 must NOT end while Gendo mech boss is still alive")
			gbu.hp = float(gbu.max_hp) * 0.45
			d_rm.advance_match(0.1)
			assert(d_rm.m6_overdrive, "M6 Gendo mech below 50% HP must trigger Berserk-GOST overdrive")
			d_rm.combat.units.erase(d_rm.m6_boss_id)
			d_rm._check_outcome()
			assert(d_rm.m6_boss_phase == 2 and not d_rm.boss_hud_panel.visible, "Defeating Gendo mech must transition m6_boss_phase=2 & hide boss HUD")
			assert(d_rm.match_ending and d_rm.match_end_won, "Defeating Gendo mech + securing gost_breaker must win M6")
		d_rm.sound.silence()
		d_rm.queue_free()
		await process_frame

	# 5f. Skirmish default: everything unlocked (including Uber-Units + ability) + combat juice checks
	var d_sk := _spawn_district(0, 1, "")
	await process_frame
	assert(not d_sk.troops.rover_enemy_skin and not d_sk.panel.rover_enemy_skin, "Skirmish must keep normal enemy skins")
	assert(not d_sk.economy.restrict_tech and not d_sk.combat.restrict_tech, "Skirmish must be unrestricted")
	assert(d_sk.panel.unit_cards.size() == 7 and d_sk.panel.unit_cards.eva_mech.button.visible, "Skirmish must show all 7 units")
	assert(not d_sk.panel.cards.factory.button.visible == false, "Skirmish must show factory")

	# Audio streams + adaptive combat bed + battle rhythm + victory/defeat fanfares + honk + GLB checks
	for s_key: String in ["scream_1", "scream_2", "scream_4", "scream_wilhelm", "grunt", "hit_armor", "ruin_collapse", "combat_bed", "battle_rhythm", "metro_bed", "distant_battle", "siren_far", "promotion", "streak", "wood_shatter", "uber_deploy", "victory", "defeat", "honk", "explosion", "water_splash"]:
		assert(d_sk.sound.streams.has(s_key), "Missing sound stream: " + s_key)
	for wav_key: String in [
		"rifle_1", "rifle_2", "rifle_3", "shell_1", "shell_2",
		"burst_small_1", "burst_small_2", "burst_heavy_1", "burst_heavy_2",
		"shock", "beam", "pulse", "flame", "blade",
		"hit_armor_1", "hit_armor_2", "grunt",
		"ruin_collapse", "wood_shatter", "build", "slab", "emp",
		"water_splash_1", "water_splash_2",
		"click", "order", "attack_order", "repair", "alert", "ready", "cash",
		"scream_1", "scream_2", "scream_4", "scream_wilhelm",
		"promotion", "streak", "uber_deploy", "victory", "defeat",
		"thunder", "metal_creak", "distant_battle",
	]:
		assert(ResourceLoader.exists("res://assets/audio/sfx_%s.wav" % wav_key), "Missing mastered WAV asset: sfx_" + wav_key)
		assert(d_sk.sound.streams.has(wav_key) and d_sk.sound.streams[wav_key] is AudioStream, "SoundBank must load sfx_%s.wav" % wav_key)
	for amb_key: String in ["wind", "rain", "metro_bed", "combat_bed", "battle_rhythm"]:
		var amb_p := "res://assets/audio/amb_%s.ogg" % amb_key
		assert(ResourceLoader.exists(amb_p), "Missing ambient loop asset: " + amb_p)
		assert(d_sk.sound.streams.has(amb_key) and d_sk.sound.streams[amb_key] is AudioStreamOggVorbis and (d_sk.sound.streams[amb_key] as AudioStreamOggVorbis).loop, "SoundBank must load looping Ogg ambient bed: " + amb_key)
	for rk_v: String in ["rkn_sel_1", "rkn_sel_2", "rkn_move_1", "rkn_move_2", "rkn_atk_1", "rkn_atk_2", "rkn_ready", "rkn_poke_1", "rkn_poke_2"]:
		assert(d_sk.sound.voice_streams.has(rk_v), "SoundBank must load dedicated RKN voice stream: " + rk_v)
	d_sk.sound.play_weapon("rifle", Vector3.ZERO)
	d_sk.sound.play_weapon("shell", Vector3.ZERO)
	d_sk.sound.play_burst(true, Vector3.ZERO)
	d_sk.sound.play_hit(false, true, Vector3.ZERO)
	d_sk.sound.play_water_splash(true, Vector3.ZERO)
	assert(ResourceLoader.exists("res://assets/models/lithium_node.glb"), "Missing lithium_node.glb pallet model")
	assert(ResourceLoader.exists("res://assets/models/pond_swan.glb"), "Missing pond_swan.glb model")
	assert(ResourceLoader.exists("res://assets/models/water_crocodile.glb"), "Missing water_crocodile.glb model")
	for amb_glb: String in ["delivery_rover", "civ_babushka", "civ_hipster", "civ_janitor", "civ_metro_worker", "supply_crate_credits", "supply_crate_heal", "supply_crate_rank", "eva_mech", "mammoth_zhek", "alisa_hero", "scientist_vault"]:
		assert(ResourceLoader.exists("res://assets/models/%s.glb" % amb_glb) and load("res://assets/models/%s.glb" % amb_glb) is PackedScene, "Missing or invalid ambient/crate/uber GLB: " + amb_glb)
	var alisa_inst := (load("res://assets/models/alisa_hero.glb") as PackedScene).instantiate()
	for pn: String in ["Pelvis", "Torso", "LegL", "ShinL", "LegR", "ShinR", "ArmL", "ArmR", "Head"]:
		assert(alisa_inst.find_child(pn, true, false) != null, "alisa_hero.glb missing bone node: " + pn)
	alisa_inst.free()
	# Verify articulated Uber-Units and rigged vehicle GLBs
	var eva_inst := (load("res://assets/models/eva_mech.glb") as PackedScene).instantiate()
	for pn: String in ["Pelvis", "Torso", "LegL", "ShinL", "LegR", "ShinR", "ArmL", "ArmR", "Head"]:
		assert(eva_inst.find_child(pn, true, false) != null, "eva_mech.glb missing bone node: " + pn)
	eva_inst.free()
	# v1.5.0 Graphics Overhaul verification: micro-PBR, adaptive shadows, presets, WebGL light pools
	var UnitModelsCls := preload("res://scripts/unit_models.gd")
	var BaseModelsCls := preload("res://scripts/base_models.gd")
	var pbr_unit := UnitModelsCls.make("craft", 1)
	var pbr_bldg := BaseModelsCls.building("yard", 0, Vector2i(3, 3))
	var pbr_rkn := UnitModelsCls.make("rkn_obelisk", 2)
	var pbr_boss := UnitModelsCls.make_rkn_boss()
	for pbr_root: Node3D in [pbr_unit, pbr_bldg, pbr_rkn, pbr_boss]:
		var found_nrm := false
		var q_pbr: Array[Node] = [pbr_root]
		while not q_pbr.is_empty():
			var cur_p: Node = q_pbr.pop_back()
			for ch_p in cur_p.get_children():
				q_pbr.append(ch_p)
			if cur_p is MeshInstance3D and (cur_p as MeshInstance3D).mesh != null:
				var m_p: Mesh = (cur_p as MeshInstance3D).mesh
				for si_p in m_p.get_surface_count():
					var sm_p := m_p.surface_get_material(si_p) as StandardMaterial3D
					if sm_p != null and sm_p.normal_enabled and sm_p.normal_texture != null:
						found_nrm = true
						break
		assert(found_nrm, "Polished GLB must expose micro-PBR normal map: " + pbr_root.name)
	var mono_node := pbr_boss.get_node_or_null("BossMonoliths")
	assert(mono_node != null and mono_node.get_child_count() == 4, "rkn_boss must keep 4 BossMonoliths")
	var mono_mat := (mono_node.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
	assert(mono_mat != null and mono_mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, "BossMonoliths must use translucent holographic cyber-glass")
	pbr_unit.free()
	pbr_bldg.free()
	pbr_rkn.free()
	pbr_boss.free()
	var prev_cam_sz: float = d_sk.rig.camera.size
	d_sk.rig.camera.size = 18.0
	d_sk.rig.apply_pose()
	d_sk._update_shadow_frustum(true)
	assert(d_sk.rig.camera.near >= 20.0, "Zoomed-in ortho camera must tighten near plane (got %.2f)" % d_sk.rig.camera.near)
	var near_sh_dist: float = (d_sk.get_node("Sun") as DirectionalLight3D).directional_shadow_max_distance
	assert(near_sh_dist >= 78.0 and near_sh_dist <= 92.0, "Zoomed-in shadow max distance must tighten safely (got %.2f)" % near_sh_dist)
	d_sk.rig.camera.size = 68.0
	d_sk.rig.apply_pose()
	d_sk._update_shadow_frustum(true)
	var far_sh_dist: float = (d_sk.get_node("Sun") as DirectionalLight3D).directional_shadow_max_distance
	assert(far_sh_dist >= 108.0, "Zoomed-out shadow max distance must widen (got %.2f)" % far_sh_dist)
	d_sk.rig.camera.size = prev_cam_sz
	d_sk.rig.apply_pose()
	d_sk.apply_graphics_quality(0)
	assert(not d_sk.fxaa_rect.visible and not d_sk.god_rays_rect.visible and d_sk.weather_rain.active_drops < 80, "Low graphics quality must disable screen post-FX and trim rain drops")
	d_sk.apply_graphics_quality(2)
	assert(d_sk.fxaa_rect.visible and d_sk.weather_rain.active_drops == 150, "Ultra graphics quality must enable FXAA and full rain drops")
	d_sk.apply_graphics_quality(1)
	d_sk.troops.effects._flash_light(Vector3(d_sk.rig.focus.x, 0.5, d_sk.rig.focus.y), 2.2, 6.0, 0.25)
	var found_lp := false
	for fl_it in d_sk.troops.effects.live:
		if str(fl_it.mode) == "light_pool" and fl_it.node.material_override is ShaderMaterial:
			found_lp = true
			break
	assert(found_lp, "BattleFX _flash_light must spawn additive ground light_pool Fleck")
	var mam_inst := (load("res://assets/models/mammoth_zhek.glb") as PackedScene).instantiate()
	for pn: String in ["Hull", "SpiralDrill", "Turret", "BarrelL", "BarrelR"]:
		assert(mam_inst.find_child(pn, true, false) != null, "mammoth_zhek.glb missing node: " + pn)
	mam_inst.free()
	for veh_glb: String in ["craft_tank", "neuro_tank", "office_apc", "cyber_buggy", "siege_howitzer"]:
		var v_sc := load("res://assets/models/%s.glb" % veh_glb) as PackedScene
		assert(v_sc != null, "Missing rigged vehicle GLB: " + veh_glb)
		var vi := v_sc.instantiate()
		assert(vi.find_child("Turret", true, false) != null, veh_glb + ".glb missing Turret pivot")
		vi.free()
	assert(ResourceLoader.exists("res://assets/textures/moscow_wall_art.png") and load("res://assets/textures/moscow_wall_art.png") is Texture2D, "moscow_wall_art.png must load as Texture2D")
	assert(ResourceLoader.exists("res://assets/textures/moscow_ground_decals.png") and load("res://assets/textures/moscow_ground_decals.png") is Texture2D, "moscow_ground_decals.png must load as Texture2D")
	for pbr_k: String in ["pbr_cobble_normal", "pbr_cobble_orm", "pbr_asphalt_normal", "pbr_asphalt_orm", "pbr_facade_normal", "pbr_facade_orm"]:
		var pbr_path := "res://assets/textures/%s.png" % pbr_k
		assert(ResourceLoader.exists(pbr_path) and load(pbr_path) is Texture2D, "PBR map must load as Texture2D: " + pbr_path)
	for pk_k: String in [
		"pk_paint_detail", "pk_paint_normal",
		"pk_metal_detail", "pk_metal_normal",
		"pk_glass_detail", "pk_glass_normal",
	]:
		var pk_path := "res://assets/textures/%s.png" % pk_k
		var pk_tex := load(pk_path) as Texture2D
		assert(pk_tex != null and pk_tex.get_width() == 256 and pk_tex.get_height() == 256, "PK PBR map %s must load as 256x256 Texture2D" % pk_k)
	for lm_glb: String in [
		"kremlin_ai_citadel", "kremlin_spasskaya", "kremlin_basil", "kremlin_banner_node",
		"ostankino_tv_tower", "ostankino_rkn_monolith",
		"city_evolution_tower", "city_federation_tower", "city_mercury_tower", "city_datacenter_node",
		"arbat_mid_tower", "vdnh_fountain", "d6_proxy_core", "moscow_vysotka", "moscow_church",
		"city_bagration_bridge", "ostankino_pond_bridge", "zil_crane", "msu_overlook",
		"krylov_monument", "moscow_kremlin_ruin", "metro_escalator", "moscow_river_tram",
		"d6_laser_turret_gate", "lithium_node", "ostankino_relay_dish", "d6_bunker_pillar",
		"mayak_steel_arch", "metro_column_koms", "metro_controller_booth", "metro_sculpture_art",
		"metro_stained_glass", "metro_turnstile_gate", "metro_vent_grille", "scientist_vault",
		"yard_2", "factory_2", "rkn_obelisk", "eva_mech", "mammoth_zhek", "drone_carrier", "siege_howitzer",
		"generator_2", "barracks_2", "refinery_2", "harvester_2", "turret_base_2", "turret_head_2",
		"rkn_censor", "rkn_enforcer", "rkn_firewall", "rkn_rover", "alisa_hero",
		"turret_base_0", "turret_head_0", "turret_base_1", "turret_head_1",
		"supply_crate_credits", "supply_crate_heal", "supply_crate_rank",
		"water_crocodile", "delivery_rover", "civ_babushka", "civ_hipster", "civ_janitor",
		"civ_metro_worker", "pond_swan", "moscow_pigeon", "supply_crate",
		"yard_0", "yard_1", "generator_0", "generator_1", "barracks_0", "barracks_1",
		"refinery_0", "refinery_1", "factory_0", "factory_1", "harvester_0", "harvester_1",
		"scout", "streamer", "drone", "cyber_buggy", "neuro_tank",
		"survivor", "barista", "engineer", "office_apc", "craft_tank",
		"moscow_metro", "moscow_electrobus", "moscow_taxi", "metro_train_car",
	]:
		var lm_sc := load("res://assets/models/%s.glb" % lm_glb) as PackedScene
		assert(lm_sc != null, "Missing upgraded landmark GLB: " + lm_glb)
		var lm_inst := lm_sc.instantiate()
		var lm_meshes := lm_inst.find_children("*", "MeshInstance3D", true, false)
		assert(not lm_meshes.is_empty(), "Landmark GLB has no MeshInstance3D: " + lm_glb)
		var has_pbr_tex := false
		for lm_mn: Node in lm_meshes:
			var lm_m := (lm_mn as MeshInstance3D).mesh
			if lm_m == null:
				continue
			for si in lm_m.get_surface_count():
				var smat := lm_m.surface_get_material(si) as StandardMaterial3D
				if smat != null and smat.albedo_texture != null:
					has_pbr_tex = true
					break
			if has_pbr_tex:
				break
		lm_inst.free()
		assert(has_pbr_tex, "Landmark GLB must carry parsed PBR albedo_texture: " + lm_glb)
	var pbr_um := preload("res://scripts/unit_models.gd")
	for rec_pair: Array in [["eva_mech", 0], ["mammoth_zhek", 1]]:
		var rec_node: Node3D = pbr_um.make(str(rec_pair[0]), int(rec_pair[1]), 0)
		assert(rec_node != null, "PBR unit make failed: " + str(rec_pair[0]))
		var rec_blue_tex := false
		for rm: Node in rec_node.find_children("*", "MeshInstance3D", true, false):
			var rm_mesh := (rm as MeshInstance3D).mesh
			if rm_mesh == null:
				continue
			for rsi in rm_mesh.get_surface_count():
				var rsmat := rm_mesh.surface_get_material(rsi) as StandardMaterial3D
				if rsmat != null and rsmat.albedo_texture != null and rsmat.albedo_color.b > rsmat.albedo_color.r * 1.25 and rsmat.albedo_color.b > 0.25:
					rec_blue_tex = true
					break
			if rec_blue_tex:
				break
		rec_node.free()
		assert(rec_blue_tex, "PBR unit must retain albedo_texture after Syndicate blue recolor: " + str(rec_pair[0]))
	var pbr_bm := preload("res://scripts/base_models.gd")
	var vc_recolor_cases: Array = [
		[pbr_um.make("craft", 1, 0), "craft"],
		[pbr_um.make("scout", 0, 0), "scout"],
		[pbr_bm._load_glb("res://assets/models/yard_0.glb", 0, 0), "yard_0"],
	]
	for vc_pair: Array in vc_recolor_cases:
		var vc_node := vc_pair[0] as Node3D
		var vc_tag := str(vc_pair[1])
		assert(vc_node != null, "VC PBR recolor spawn failed: " + vc_tag)
		var vc_ok := false
		for rm: Node in vc_node.find_children("*", "MeshInstance3D", true, false):
			var am := (rm as MeshInstance3D).mesh as ArrayMesh
			if am == null:
				continue
			for rsi in am.get_surface_count():
				var rsmat := am.surface_get_material(rsi) as StandardMaterial3D
				if rsmat == null or not rsmat.vertex_color_use_as_albedo:
					continue
				if rsmat.albedo_texture == null or not rsmat.normal_enabled or rsmat.normal_texture == null:
					continue
				var arrs := am.surface_get_arrays(rsi)
				if arrs.size() <= Mesh.ARRAY_COLOR or arrs[Mesh.ARRAY_COLOR] == null:
					continue
				if arrs.size() <= Mesh.ARRAY_TEX_UV or arrs[Mesh.ARRAY_TEX_UV] == null:
					continue
				var cols := arrs[Mesh.ARRAY_COLOR] as PackedColorArray
				for ci in cols.size():
					var sc := cols[ci].linear_to_srgb()
					if sc.b > sc.r * 1.25 and sc.b > 0.25:
						vc_ok = true
						break
				if vc_ok:
					break
			if vc_ok:
				break
		vc_node.free()
		assert(vc_ok, "VC PBR asset must retain textures, UVs & blue-remapped COLOR_0: " + vc_tag)
	assert(not FileAccess.get_file_as_string("res://scripts/street_decals.gd").contains('GROUND_UVS["road_bus_a"]'), "road_bus_a decal placement must stay removed")
	# Crate economy cap, visual differentiation & HUD badges
	d_sk.economy.crates.clear()
	d_sk.base._process(0.05)
	assert(d_sk.economy.MAX_CRATES == 2, "MAX_CRATES must be capped at 2")
	assert(d_sk.economy.spawn_crate_at(Vector2i(14, 14), "heal") and d_sk.economy.spawn_crate_at(Vector2i(16, 14), "rank"), "Distinct crate spawns must succeed up to MAX_CRATES")
	assert(not d_sk.economy.spawn_crate_at(Vector2i(18, 14), "cash"), "3rd unforced crate spawn must respect MAX_CRATES=2 cap")
	d_sk.base._process(0.05)
	assert(d_sk.base.crate_nodes.size() == 2 and d_sk.base.crate_scenes.size() == 3, "BaseWorld must instantiate distinct crate GLBs")
	var badge_heal: Dictionary = d_sk.tactics.crate_badge_info("heal")
	var badge_rank: Dictionary = d_sk.tactics.crate_badge_info("rank")
	var badge_cash: Dictionary = d_sk.tactics.crate_badge_info("credits")
	assert(str(badge_heal.label) == "ЛЕЧЕНИЕ" and str(badge_rank.label) == "РАНГ +1" and str(badge_cash.label) == "+160", "Crate badge labels must match crate effects")
	d_sk.economy.crates.clear()
	d_sk.base._process(0.05)
	# Russian radio voices (33 Edge Neural + character EQ Vorbis .ogg files + SoundBank integration)
	assert(d_sk.sound.voice_streams.size() == 33, "SoundBank must load all 33 Russian neural character voice lines (got %d)" % d_sk.sound.voice_streams.size())
	assert(is_instance_valid(d_sk.sound.voice_player), "SoundBank voice_player must be valid")
	d_sk.sound.muted = false
	d_sk.sound.play_unit_voice("select", 0)
	d_sk.sound.play_unit_voice("poke", 0)
	d_sk.sound.play_unit_voice("poke", 1)
	d_sk.sound.play_unit_voice("select", 2)
	d_sk.sound.play_unit_voice("poke", 2)
	d_sk.sound.play_alert_voice("crate")
	d_sk.sound.set_muted(true)
	assert(d_sk.day_night.decal_mats.size() >= 2, "DayNight must track both wall and ground decal materials")
	var sw_sc := load("res://assets/models/pond_swan.glb") as PackedScene
	assert(sw_sc != null, "pond_swan.glb must load cleanly")
	var sw_inst := sw_sc.instantiate()
	assert(sw_inst.find_child("NeckPivot", true, false) != null and sw_inst.find_child("WingL", true, false) != null and sw_inst.find_child("WingR", true, false) != null, "pond_swan.glb must expose NeckPivot, WingL and WingR")
	sw_inst.free()
	var cr_sc := load("res://assets/models/water_crocodile.glb") as PackedScene
	assert(cr_sc != null, "water_crocodile.glb must load cleanly")
	var cr_inst := cr_sc.instantiate()
	assert(cr_inst.find_child("HeadPivot", true, false) != null and cr_inst.find_child("JawPivot", true, false) != null and cr_inst.find_child("TailMid", true, false) != null and cr_inst.find_child("TailTip", true, false) != null, "water_crocodile.glb must expose HeadPivot, JawPivot, TailMid and TailTip")
	cr_inst.free()
	assert(d_sk.sound.atten_for(Vector3(d_sk.rig.focus.x + 48.0, 0.0, d_sk.rig.focus.y)) < -4.0, "Distance attenuation must drop far sounds")
	assert(is_instance_valid(d_sk.sound.ambient_combat) and is_instance_valid(d_sk.sound.ambient_rhythm), "Missing adaptive ambient players")
	d_sk.sound.muted = false
	d_sk.sound._apply_volumes()
	assert(d_sk.sound.ambient.volume_db <= -24.0, "Surface wind ambient must stay soft and quiet (got %.1f dB)" % d_sk.sound.ambient.volume_db)
	d_sk.sound.cooldowns.erase("cash")
	d_sk.economy.deliver(0, 10, Vector3(d_sk.economy.metro_points[0].pos))
	assert(not d_sk.sound.cooldowns.has("cash"), "Passive +10 metro/5G income tick must not play cash beep")
	d_sk.economy.deliver(0, 80, Vector3.ZERO)
	assert(d_sk.sound.cooldowns.has("cash"), "Real credit deliveries must still play soft cash chime")
	d_sk.sound.notify_combat(0.95)
	d_sk.sound._process(0.6)
	assert(d_sk.sound._smooth_heat > 0.39 and d_sk.sound.ambient_combat.volume_db > -60.0 and d_sk.sound.ambient_rhythm.volume_db > -60.0, "Adaptive combat bed & rhythm must ramp up")
	d_sk.sound.set_muted(true)

	# Tactical HUD + Kill Feed + Toast + Edge Alerts + Camera Glide + Building & Harvester Hit Shake
	assert(is_instance_valid(d_sk.hud), "TacticalHud must be instantiated")
	d_sk.hud.set_feed_top(140.0)
	d_sk.hud.show_toast("Тестовый статус", Color("#88f5c8"), true)
	d_sk.hud.clear_sticky_toast()
	d_sk.hud.add_feed("Тестовый лог боя", Color("#88f5c8"))
	d_sk.hud.add_feed("Тест уничтожения", Color("#ff8765"), "kill")
	d_sk.hud.add_feed("Тест тревоги", Color("#ff7c68"), "alert")
	d_sk.hud._process(0.1)
	d_sk.hud.sync_state([], d_sk.groups, "", false)
	var hud_vp_x: float = d_sk.hud.get_viewport_rect().size.x
	if hud_vp_x <= 10.0:
		hud_vp_x = 1280.0
	assert(d_sk.hud._dock.size.y <= 46.0 and d_sk.hud._dock.size.x <= 500.0, "Compact unselected CommandDock size invalid: %s" % str(d_sk.hud._dock.size))
	assert(d_sk.hud._dock.position.x + d_sk.hud._dock.size.x <= hud_vp_x - 356.0, "Unselected dock overlaps right panel")
	d_sk.hud.sync_state(d_sk.combat.units.keys(), d_sk.groups, "attack_move", true)
	assert(d_sk.hud._dock.position.x + d_sk.hud._dock.size.x <= hud_vp_x - 356.0, "Selected dock must leave clear gap before right Construction panel")
	assert(d_sk.panel.hint_button.position.y + d_sk.panel.hint_button.size.y <= 676.0 and d_sk.panel.hint.size.y >= 36.0, "Right panel bottom hint must fit inside 720p panel without clipping")
	d_sk.tactics.add_edge_alert(Vector3(38.0, 0.0, 38.0), Color("#ff5a45"), "!")
	assert(d_sk.tactics.edge_alerts.size() >= 1, "Edge alert must register")
	d_sk.rig.glide_to(Vector3(12.0, 0.0, 12.0))
	d_sk.rig._process(0.1)
	var first_bid: int = int(d_sk.economy.buildings.keys()[0])
	d_sk.base.trigger_building_hit(first_bid, 0.8)
	if not d_sk.economy.harvesters.is_empty():
		var first_hid: int = int(d_sk.economy.harvesters.keys()[0])
		d_sk.base.trigger_harvester_hit(first_hid, 0.8)

	# Destructible humor props check
	var shelter_pos: Vector3 = d_sk.grid.cell_center(d_sk.grid.TRANSIT_STOPS[0].shelter)
	var blasted_props: Array[Dictionary] = preload("res://scripts/moscow_humor_props.gd").blast_props_near(d_sk.get_node("Scenery"), shelter_pos, 4.5, 120.0)
	assert(blasted_props.size() >= 1, "Explosions must destroy nearby tagged street props")

	# Ambient life check (peaceful rovers, civilians, 5-click Easter egg, explosion reaction)
	assert(is_instance_valid(d_sk.ambient_life) and d_sk.ambient_life.agents.size() >= 6, "Skirmish must spawn >=6 ambient life agents")
	d_sk.ambient_life.advance(0.4)
	var test_civ: Dictionary = {}
	var test_rover: Dictionary = {}
	var has_sk_croc := false
	for ag: Dictionary in d_sk.ambient_life.agents:
		if str(ag.kind) in ["babushka", "hipster", "janitor"] and test_civ.is_empty():
			test_civ = ag
		elif str(ag.kind) == "peace_rover" and test_rover.is_empty():
			test_rover = ag
		elif str(ag.kind) == "water_croc":
			has_sk_croc = true
	assert(not test_civ.is_empty() and not test_rover.is_empty() and not has_sk_croc, "Surface skirmish must have peaceful civilians and rovers, with zero crocodiles outside metro")
	assert(test_rover.get("lidar") != null and test_rover.get("flag") != null and test_rover.get("hazard") != null and (test_rover.get("wheels", []) as Array).size() == 6, "delivery_rover.glb must expose lidar, flag, hazard and 6 wheels")
	assert(test_civ.get("leg_l") != null and test_civ.get("leg_r") != null and test_civ.get("head") != null, "Sculpted civilian GLB must expose LegL, LegR and Head pivots")
	d_sk.fog.add_reveal(Vector3(test_civ.pos), 3, 5.0)
	d_sk.fog.refresh()
	for _ci in 5:
		assert(d_sk.ambient_life.try_click(Vector3(test_civ.pos)), "Clicking revealed civilian must trigger reaction")
	assert(str(test_civ.state) == "flee", "5th click Easter egg must make civilian flee")
	var rover_start := Vector3(test_rover.pos)
	var threat_cell: Vector2i = d_sk.combat._nearest_free_cell(d_sk.grid.world_to_cell(rover_start) + Vector2i(1, 0))
	var threat_sc: Dictionary = d_sk.combat._spawn("scout", 0, threat_cell)
	assert(not threat_sc.is_empty(), "Must spawn nearby threat scout for rover flee test")
	var max_yaw_step := 0.0
	var had_flee_path := false
	for _ri in 40:
		var prev_y := float(test_rover.yaw)
		d_sk.ambient_life.advance(0.1)
		max_yaw_step = maxf(max_yaw_step, absf(angle_difference(prev_y, float(test_rover.yaw))))
		if not (test_rover.get("path", PackedVector3Array()) as PackedVector3Array).is_empty():
			had_flee_path = true
	d_sk.combat.units.erase(int(threat_sc.id))
	assert(str(test_rover.state) == "flee" and had_flee_path, "Rover threatened by nearby unit must plan an A* flee path")
	assert(max_yaw_step <= 0.65, "Rover flee steering must turn smoothly without spin snaps (got %.2f rad/tick)" % max_yaw_step)
	assert(d_sk.grid.is_walkable(d_sk.grid.world_to_cell(Vector3(test_rover.pos))), "Fleeing rover must stay on walkable cells")
	assert(Vector3(test_rover.pos).distance_to(rover_start) >= 2.0, "Fleeing rover must travel cleanly away (moved %.2fm)" % Vector3(test_rover.pos).distance_to(rover_start))
	d_sk.fog.add_reveal(Vector3(test_rover.pos), 3, 5.0)
	d_sk.fog.refresh()
	d_sk.ambient_life.on_explosion(Vector3(test_rover.pos), true)
	assert(float(test_rover.respawn_cd) > 10.0, "Heavy explosion must destroy nearby peaceful rover with respawn timer")

	# Blastable vegetation + Blood spray & decal FX + Armor sparks + Tread marks + Promotion FX (in active camera frustum)
	var veg_plots := d_sk.get_node_or_null("Scenery/VegetationPlots")
	assert(veg_plots != null and not veg_plots.cells.is_empty(), "VegetationPlots must track plants")
	var sample_veg_cell: Vector2i = veg_plots.cells.keys()[0]
	var veg_cleared: int = veg_plots.blast_radius(d_sk.grid.cell_center(sample_veg_cell), 3.0)
	assert(veg_cleared >= 1, "Explosions must blast tracked vegetation")
	var cam_center := Vector3(d_sk.rig.focus.x, 0.0, d_sk.rig.focus.y)
	d_sk.troops.effects.spawn_blood(cam_center, Vector3.RIGHT, true)
	assert(d_sk.troops.effects.blood_decals.size() >= 1, "spawn_blood(heavy) must emit blood decal")
	assert(d_sk.troops.effects.blood_decals[0].scale.x <= 0.65, "Infantry KO ground mark must remain discreet (<= 0.65m)")
	var decals_before: int = d_sk.troops.effects.blood_decals.size()
	d_sk.troops.effects.spawn_blood(cam_center, Vector3.RIGHT, false)
	assert(d_sk.troops.effects.blood_decals.size() == decals_before, "Non-lethal hit must not add extra blood decals")
	d_sk.troops.effects.spawn_tread_mark(cam_center, 0.5, true)
	assert(d_sk.troops.effects.tread_marks.size() >= 1, "spawn_tread_mark must emit tread mark decal")
	d_sk.troops.effects.spawn_armor_hit(cam_center + Vector3.UP * 0.7, Vector3.LEFT, true)
	d_sk.troops.effects.spawn_foliage_blast(cam_center, 2)
	d_sk.troops.effects.spawn_promotion(cam_center)

	# Destructible environment + road-clearance + balanced TRANSIT_STOPS check
	assert(d_sk.grid.ruins.size() > 0, "Skirmish map must have ruins")
	for c_ruin: Rect2i in d_sk.grid.ruins:
		assert(not d_sk.grid.plan.rect_near_street(c_ruin, 0.22, 0.04), "Center ruin %s must stay completely off streets and curbs" % str(c_ruin))
	assert(d_sk.grid.TRANSIT_STOPS.size() == 3, "Center must define 3 TRANSIT_STOPS")
	for ts_chk: Dictionary in d_sk.grid.TRANSIT_STOPS:
		var st_c: Vector2i = ts_chk.station
		assert(not d_sk.grid.plan.near_street(Vector2(st_c) + Vector2(0.5, 0.5), 0.15), "Center stop %s must stay off streets" % str(st_c))
	var center_st_mid: Vector2 = Vector2(d_sk.grid.TRANSIT_STOPS[1].station)
	assert(absf(center_st_mid.distance_to(Vector2(3, 3)) - center_st_mid.distance_to(Vector2(44, 44))) <= 4.0, "Center middle capture stop must be equidistant between Blue and Red")
	assert(Vector2(d_sk.grid.TRANSIT_STOPS[2].station).distance_to(Vector2(44, 44)) <= 12.0, "Center SE capture stop must sit near Red base for symmetric early economy")
	var sk_decals := d_sk.get_node_or_null("Scenery/WallArtDecals")
	assert(sk_decals != null and sk_decals.get_node_or_null("GroundDecals") != null, "Skirmish must instantiate WallArtDecals/GroundDecals")
	var r0_decal := sk_decals.get_node_or_null("RuinDecal_0") as MeshInstance3D
	var r0_cell: Vector2i = d_sk.grid.ruins[0].position
	var r0_center: Vector3 = d_sk.grid.ruin_center(0)
	d_sk.grid.damage_ruins_near(r0_center, 6.0, 90.0)
	assert(d_sk.grid.ruin_hp.has(0) and not d_sk.grid.demolished_ruins.has(0), "Partial ruin damage must track HP")
	d_sk.combat._blast_environment(r0_center, 6.0, 150.0)
	assert(d_sk.grid.demolished_ruins.has(0) and d_sk.grid.is_walkable(r0_cell), "Destroyed ruin must clear & become walkable")
	assert(not d_sk.DistrictArt.ruin_decal_nodes.has(0), "Destroyed ruin must erase its ruin_decal_nodes entry")
	if r0_decal != null:
		assert(not r0_decal.visible, "Destroyed ruin must hide its RuinDecal_0 mesh")

	# Lithium pallet glowing indicator lights, additive halos, low-charge amber & depletion shutoff + stock cluster badges
	var halo_mi := d_sk.get_node_or_null("Scenery/District_ore_halo") as MultiMeshInstance3D
	var lamp_mi_sk := d_sk.get_node_or_null("Scenery/District_lamp") as MultiMeshInstance3D
	assert(halo_mi != null and halo_mi.multimesh != null, "District_ore_halo MultiMeshInstance3D must exist")
	assert(lamp_mi_sk != null and lamp_mi_sk.multimesh != null, "District_lamp MultiMeshInstance3D must exist")
	assert(halo_mi.multimesh.instance_count == d_sk.base.ore_lights.size() * 3, "Every lithium pallet must emit 3 additive halo sprites (%d vs %d)" % [halo_mi.multimesh.instance_count, d_sk.base.ore_lights.size() * 3])
	var clusters: Array[Dictionary] = d_sk.tactics.get_ore_clusters()
	assert(not clusters.is_empty(), "TacticalOverlay must detect resource clusters")
	var sample_cl: Dictionary = clusters[0]
	var cl_cells: Array = sample_cl.cells
	assert(cl_cells.size() >= 1, "Resource cluster must contain cells")
	var sample_cell := Vector2i(cl_cells[0])
	assert(int((d_sk.base.ore_lights[sample_cell] as Vector2i).y) >= 10, "Each lithium pallet must register >= 10 lamp segments")
	assert((d_sk.base.ore_halo_indices.get(sample_cell, []) as Array).size() == 3, "Each lithium pallet must map 3 ore halo instances")
	d_sk.fog.add_reveal(Vector3(sample_cl.center), 4, 12.0)
	d_sk.fog.refresh()
	var st_full: Dictionary = d_sk.tactics.cluster_stock(sample_cl)
	assert(bool(st_full.explored) and int(st_full.remaining) > 0, "Explored cluster must report positive remaining stock")
	d_sk.economy.ore_left[sample_cell] = roundi(float(d_sk.base.ore_initial[sample_cell]) * 0.20)
	d_sk.base.sync()
	assert(d_sk.base.low_cells.has(sample_cell), "Cell at 20%% must transition into low_cells amber state")
	var st_mid: Dictionary = d_sk.tactics.cluster_stock(sample_cl)
	assert(int(st_mid.remaining) < int(st_full.remaining), "Cluster remaining stock must decrease when mined")
	d_sk.economy.ore_left[sample_cell] = 0
	d_sk.base.sync()
	assert(d_sk.base.spent_cells.has(sample_cell), "Depleted cell must be marked spent")
	assert(d_sk.base.lamps == lamp_mi_sk.multimesh and d_sk.base.ore_halos == halo_mi.multimesh, "BaseWorld must hold live references to District_lamp and District_ore_halo MultiMeshes")
	var cell_span: Vector2i = d_sk.base.ore_lights[sample_cell]
	assert(cell_span.x >= 0 and cell_span.x + cell_span.y <= lamp_mi_sk.multimesh.instance_count, "Lamp span must lie within District_lamp MultiMesh bounds")
	var h_arr_chk: Array = d_sk.base.ore_halo_indices[sample_cell]
	for h_i: Variant in h_arr_chk:
		assert(int(h_i) >= 0 and int(h_i) < halo_mi.multimesh.instance_count, "Halo index must lie within District_ore_halo MultiMesh bounds")
	for rem_raw: Variant in cl_cells:
		d_sk.economy.ore_left[Vector2i(rem_raw)] = 0
	d_sk.base.sync()
	assert(int(d_sk.tactics.cluster_stock(sample_cl).remaining) == 0, "Fully mined cluster must report 0 remaining stock")

	# Articulated biped walk cycle check (infantry + drone + eva_mech): grounded feet, opposite hips, backward knees
	var um_cls := preload("res://scripts/unit_models.gd")
	for b_kind: String in ["streamer", "survivor", "barista", "engineer", "drone", "eva_mech"]:
		var b_mdl: Node3D = um_cls.make(b_kind, 0, 0)
		for req_part: String in ["Pelvis", "Torso", "LegL", "ShinL", "LegR", "ShinR"]:
			assert(b_mdl.find_child(req_part, true, false) != null, "Articulated %s must expose %s" % [b_kind, req_part])
		if b_kind == "drone":
			assert(b_mdl.find_child("Quadrotor", true, false) != null, "Drone unit must expose Quadrotor pivot")
		b_mdl.free()
	var walk_surv: Dictionary = d_sk.combat._spawn("survivor", 1, d_sk.combat._nearest_free_cell(Vector2i(11, 10)))
	var walk_drone: Dictionary = d_sk.combat._spawn("drone", 0, d_sk.combat._nearest_free_cell(Vector2i(12, 10)))
	var walk_mech: Dictionary = d_sk.combat._spawn("eva_mech", 0, d_sk.combat._nearest_free_cell(Vector2i(13, 10)))
	assert(not walk_surv.is_empty() and not walk_drone.is_empty() and not walk_mech.is_empty(), "Must spawn biped walk test units")
	d_sk.troops.sync([])
	var opp_hip := false
	for _wi in 10:
		walk_surv.pos = Vector3(walk_surv.pos) + Vector3(0.0, 0.0, 0.24)
		walk_drone.pos = Vector3(walk_drone.pos) + Vector3(0.0, 0.0, 0.24)
		walk_mech.pos = Vector3(walk_mech.pos) + Vector3(0.0, 0.0, 0.22)
		d_sk.troops.sync([])
		d_sk.troops._process(0.06)
		var vw_s: Dictionary = d_sk.troops.views[int(walk_surv.id)]
		var vw_d: Dictionary = d_sk.troops.views[int(walk_drone.id)]
		var vw_m: Dictionary = d_sk.troops.views[int(walk_mech.id)]
		assert(vw_s.model.position.y <= 0.01 and vw_s.model.scale.is_equal_approx(Vector3.ONE), "Walking survivor must stay grounded with scale=(1,1,1)")
		assert(vw_d.model.position.y <= 0.01 and vw_m.model.position.y <= 0.01, "Drone operator and eva_mech must stay grounded while walking")
		var hl: float = (vw_s.leg_l as Node3D).rotation.x
		var hr: float = (vw_s.leg_r as Node3D).rotation.x
		var kl: float = (vw_s.shin_l as Node3D).rotation.x
		var kr: float = (vw_s.shin_r as Node3D).rotation.x
		assert(kl >= -0.001 and kr >= -0.001, "Knee joints must only flex anatomically backward (got %.3f, %.3f)" % [kl, kr])
		if hl * hr < -0.01:
			opp_hip = true
	assert(opp_hip, "Walking infantry hips must swing in opposite phases")

	# Articulated vehicle turrets, alternate barrels, mammoth spiral drill, carrier deck & scooter wheels
	var craft_u: Dictionary = d_sk.combat._spawn("craft", 1, d_sk.combat._nearest_free_cell(Vector2i(14, 14)))
	var mam_u: Dictionary = d_sk.combat._spawn("mammoth_zhek", 1, d_sk.combat._nearest_free_cell(Vector2i(16, 14)))
	var car_u: Dictionary = d_sk.combat._spawn("carrier", 0, d_sk.combat._nearest_free_cell(Vector2i(12, 14)))
	assert(not craft_u.is_empty() and not mam_u.is_empty() and not car_u.is_empty(), "Must spawn craft, mammoth_zhek, and carrier")
	d_sk.fog.add_reveal(Vector3(craft_u.pos), 8, 10.0)
	d_sk.fog.refresh()
	d_sk.troops.sync([])
	var vw_craft: Dictionary = d_sk.troops.views[int(craft_u.id)]
	var vw_mam: Dictionary = d_sk.troops.views[int(mam_u.id)]
	var vw_car: Dictionary = d_sk.troops.views[int(car_u.id)]
	assert(is_instance_valid(vw_craft.get("turret")) and (vw_craft.get("barrels", []) as Array).size() == 1, "Craft tank view must expose Turret & Barrel")
	assert(is_instance_valid(vw_mam.get("turret")) and is_instance_valid(vw_mam.get("drill")) and (vw_mam.get("barrels", []) as Array).size() == 2, "Mammoth-ZHEK view must expose Turret, SpiralDrill, and twin barrels")
	assert(is_instance_valid(vw_car.get("radar")) and (vw_car.get("rotors", []) as Array).size() >= 4 and (vw_car.get("wheels", []) as Array).size() == 8, "Carrier view must expose RadarDish, rotors, and 8 wheels")
	var drill_z0: float = (vw_mam.drill as Node3D).rotation.z
	var radar_y0: float = (vw_car.radar as Node3D).rotation.y
	d_sk.troops._fire(Vector3(craft_u.pos) + Vector3.UP * 0.9, Vector3(craft_u.pos) + Vector3(5.0, 0.9, 0.0), "shell", 1)
	d_sk.troops._fire(Vector3(mam_u.pos) + Vector3.UP * 1.1, Vector3(mam_u.pos) + Vector3(5.0, 1.1, 0.0), "shell", 1)
	d_sk.troops._process(0.08)
	d_sk.troops._process(0.08)
	assert(absf((vw_craft.turret as Node3D).rotation.y) > 0.02, "Craft tank turret must track fired target yaw")
	assert(absf((vw_mam.drill as Node3D).rotation.z - drill_z0) > 0.1, "Mammoth-ZHEK SpiralDrill must spin")
	assert(absf((vw_car.radar as Node3D).rotation.y - radar_y0) > 0.1, "Carrier RadarDish must spin")
	var mam_b0 := (vw_mam.barrels as Array)[0]["node"] as Node3D
	var mam_b0_pos0 := Vector3((vw_mam.barrels as Array)[0]["pos0"])
	assert(mam_b0.position.distance_to(mam_b0_pos0) > 0.01, "Mammoth-ZHEK fired barrel must recoil along Z")

	# Step 3: Grooved tread mark shader, time-based fade, and colored pickup/VFX lights
	var tread_sh := load("res://scripts/tread_mark.gdshader") as Shader
	assert(tread_sh != null, "tread_mark.gdshader must load cleanly")
	var cam := d_sk.get_viewport().get_camera_3d()
	var fx_pos := Vector3(craft_u.pos)
	if is_instance_valid(cam):
		fx_pos = cam.global_position + (-cam.global_transform.basis.z) * 14.0
		fx_pos.y = 0.0
	d_sk.troops.effects.spawn_tread_mark(fx_pos, 0.4, false)
	assert(d_sk.troops.effects.tread_marks.size() >= 1, "spawn_tread_mark must add track decal")
	var tm: MeshInstance3D = d_sk.troops.effects.tread_marks[d_sk.troops.effects.tread_marks.size() - 1]
	assert(tm.material_override is ShaderMaterial, "TreadMark must use ShaderMaterial tread shader")
	d_sk.troops.effects.spawn_crate_pickup(fx_pos, "heal")
	assert(d_sk.troops.effects.blast_lights.size() >= 1, "spawn_crate_pickup must allocate blast light")
	var bl_has_green := false
	for bl_entry in d_sk.troops.effects.blast_lights:
		var bl_l := bl_entry["light"] as OmniLight3D
		if is_instance_valid(bl_l) and bl_l.light_color.g > 0.75:
			bl_has_green = true
	assert(bl_has_green, "heal pickup flash light must tint bright green")
	for _ft in 24:
		d_sk.troops.effects._process(0.5)
	assert(not tm.visible, "TreadMark must fade and hide after 10s")

	# Combat damage signal + hit-flash + floating damage popup check
	var test_u: Dictionary = d_sk.combat._spawn("survivor", 1, Vector2i(10, 10))
	if test_u.is_empty():
		test_u = d_sk.combat._spawn("survivor", 1, d_sk.combat._nearest_free_cell(Vector2i(10, 10)))
	assert(not test_u.is_empty(), "Must spawn enemy target for damage check")
	d_sk.fog.add_reveal(Vector3(test_u.pos), 4, 5.0)
	var pops_before: int = d_sk.tactics.popups.size()
	d_sk.combat._damage("unit", test_u, 25.0)
	assert(test_u.has("hit_flash_ms") and d_sk.tactics.popups.size() > pops_before, "Damage must set hit_flash_ms & spawn popup")
	var pops_after_first: int = d_sk.tactics.popups.size()
	d_sk.combat._damage("unit", test_u, 15.0)
	assert(d_sk.tactics.popups.size() == pops_after_first, "Rapid small hits on same spot must coalesce into single popup")
	var last_pop: Dictionary = d_sk.tactics.popups[d_sk.tactics.popups.size() - 1]
	assert(int(last_pop.get("dmg_val", 0)) == 40 and str(last_pop.text) == "-40", "Coalesced damage popup must sum damage cleanly")
	assert(d_sk.tactics._deoverlap_popup_y(Vector2(200.0, 200.0), 40.0, 16.0, [[200.0, 200.0, 40.0, 16.0]]) <= 184.0, "Overlapping popups must stack cleanly")
	d_sk.tactics.track_hp_trail("u_test_trail", 1.0)
	d_sk.tactics.track_hp_trail("u_test_trail", 0.45)
	assert(float(d_sk.tactics.hp_trails["u_test_trail"].ratio) > 0.99, "HP trail must hold initially at pre-damage ratio")
	d_sk.tactics._process(0.5)
	var mid_trail: float = float(d_sk.tactics.hp_trails["u_test_trail"].ratio)
	assert(mid_trail < 0.95 and mid_trail > 0.45, "HP trail must decay smoothly after hold")
	d_sk.tactics._process(2.0)
	assert(absf(float(d_sk.tactics.hp_trails["u_test_trail"].ratio) - 0.45) < 0.01, "HP trail must settle to current ratio")
	d_sk.tactics.hp_trails.erase("u_test_trail")
	assert(d_sk.tactics._actor_bar_color({"team": 0, "ally": true}) == d_sk.tactics.ALLY_AI and d_sk.tactics._actor_bar_color({"team": 0}) == d_sk.tactics.ALLY and d_sk.tactics.ALLY_AI != d_sk.tactics.ALLY, "F7 ally units must use distinct mint HP color")
	assert(d_sk.tactics._ability_accent_color(2) == d_sk.tactics.RKN_PINK and d_sk.tactics._ability_accent_color(2) != d_sk.tactics._ability_accent_color(0) and d_sk.tactics._ability_accent_color(2) != d_sk.tactics._ability_accent_color(1), "RKN ability must use dedicated pink accent")
	d_sk.troops.effects.spawn_emp_dome(Vector3(10.0, 0.0, 10.0), 11.0, Color("#ff3d8b"))
	d_sk.troops.effects.spawn_armor_hit(Vector3(10.0, 1.0, 10.0), Vector3.FORWARD, true)
	d_sk.tactics.damage_vignette = 0.75
	await process_frame
	assert(d_sk.tactics.damage_vignette < 0.75, "Damage vignette must decay cleanly across frames")

	# Scout vs Survivor balance, crowded-melee approach, fog-flicker attack order persistence, RMB snap, lunge FX, and AI tactics
	var sd: Dictionary = d_sk.combat.DATA.scout
	var svd: Dictionary = d_sk.combat.DATA.survivor
	var scout_dps: float = float(sd.damage) / float(sd.cooldown)
	var surv_dps: float = float(svd.damage) / float(svd.cooldown)
	assert(float(sd.hp) < float(svd.hp) and scout_dps < surv_dps, "Scout must be lighter/lower-DPS than Order survivor")
	assert(float(d_sk.economy.DATA.jammer.hp) >= 320.0, "Jammer HP must be buffed to >= 320")
	d_sk.combat.units.clear()
	d_sk.troops.sync([])
	var c_arena: Vector2i = d_sk.combat._nearest_free_cell(Vector2i(20, 22))
	d_sk.fog.add_reveal(d_sk.grid.cell_center(c_arena), 9, 25.0)
	d_sk.fog.refresh()
	var s1: Dictionary = d_sk.combat._spawn("scout", 0, c_arena)
	var surv1_cell: Vector2i = d_sk.combat._nearest_free_cell(c_arena + Vector2i(3, 0))
	var surv1: Dictionary = d_sk.combat._spawn("survivor", 1, surv1_cell)
	assert(not s1.is_empty() and not surv1.is_empty(), "Must spawn 1v1 duel units")
	assert(d_sk.combat.command_target([int(s1.id)], "unit", int(surv1.id), 0), "command_target must engage enemy")
	assert(str(s1.order) == "target" and (not (s1.path as Array).is_empty() or d_sk.combat._motion.separation(s1.pos, surv1) <= float(sd.range)), "Scout must begin approaching immediately on command_target")
	# Simulate brief fog-of-war flicker during direct target attack: unit must keep chasing instead of dropping order
	d_sk.combat.player_can_see = func(_t: String, _id: int) -> bool: return false
	d_sk.combat.advance(0.4)
	assert(str(s1.order) == "target" and int(s1.target_id) == int(surv1.id), "Direct target order must NOT drop on fog-of-war flicker")
	d_sk.combat.player_can_see = d_sk.fog.entity_visible
	for _duel_i in 90:
		if not d_sk.combat.units.has(int(surv1.id)) or not d_sk.combat.units.has(int(s1.id)):
			break
		d_sk.combat.advance(0.1)
	assert(not d_sk.combat.units.has(int(s1.id)) and d_sk.combat.units.has(int(surv1.id)), "Order survivor must win 1v1 against single scout so player must build Hub")

	# Crowded melee (6 scouts vs 1 survivor) + RMB proximity snap + blade lunge FX
	d_sk.combat.units.clear()
	d_sk.troops.sync([])
	var c_crowd: Vector2i = d_sk.combat._nearest_free_cell(c_arena)
	var surv2: Dictionary = d_sk.combat._spawn("survivor", 1, c_crowd)
	var crowd_ids: Array = []
	for off_c: Vector2i in [Vector2i(-3, 0), Vector2i(-3, 1), Vector2i(-2, -2), Vector2i(-2, 2), Vector2i(3, 0), Vector2i(0, -3)]:
		var sc_u: Dictionary = d_sk.combat._spawn("scout", 0, d_sk.combat._nearest_free_cell(c_crowd + off_c))
		assert(not sc_u.is_empty(), "Must spawn squad scout")
		crowd_ids.append(int(sc_u.id))
	assert(d_sk.combat.command_target(crowd_ids, "unit", int(surv2.id), 0), "Squad command_target must succeed")
	d_sk.combat.advance(0.25)
	for cid in crowd_ids:
		var cu: Dictionary = d_sk.combat.units.get(cid, {})
		assert(not cu.is_empty() and str(cu.order) == "target", "Every crowded scout must retain target order")
		var in_melee: bool = d_sk.combat._motion.separation(cu.pos, surv2) <= float(sd.range) + 0.35
		assert(in_melee or not (cu.path as Array).is_empty(), "No crowded scout may stall without path or range")
	var snapped: Dictionary = d_sk._find_enemy_near(Vector3(surv2.pos) + Vector3(1.1, 0.0, 0.0), 1.65)
	assert(not snapped.is_empty() and int(snapped.get("id", -1)) == int(surv2.id), "RMB near enemy must snap to enemy target")
	d_sk.troops.sync(crowd_ids)
	var lead_sc: Dictionary = d_sk.combat.units[crowd_ids[0]]
	d_sk.troops._fire(Vector3(lead_sc.pos) + Vector3.UP * 0.87, Vector3(surv2.pos) + Vector3.UP * 0.8, "blade", 0)
	d_sk.troops.order_marker(Vector3(surv2.pos), true)
	assert(float(d_sk.troops.views[int(lead_sc.id)].get("lunge", 0.0)) > 0.5, "Scout blade attack must trigger forward lunge animation")
	# AI tactical checks: ability usage + crate capture dispatch
	d_sk.combat.ability_cd[1] = 0.0
	d_sk.commander.elapsed = 90.0
	d_sk.combat._spawn("buggy", 0, d_sk.combat._nearest_free_cell(c_arena + Vector2i(-1, 0)))
	d_sk.combat._spawn("buggy", 0, d_sk.combat._nearest_free_cell(c_arena + Vector2i(0, 1)))
	d_sk.commander._try_use_ability()
	assert(d_sk.combat.ability_cd[1] > 10.0, "AI commander must fire super-ability on player cluster when off cooldown")
	var ai_c_cell: Vector2i = d_sk.combat._nearest_free_cell(Vector2i(36, 36))
	var ai_crate_u: Dictionary = d_sk.combat._spawn("buggy", 1, ai_c_cell)
	var ai_crate_cell: Vector2i = d_sk.combat._nearest_free_cell(ai_c_cell + Vector2i(4, 0))
	d_sk.economy.crates[999] = {"id": 999, "kind": "cash", "cell": ai_crate_cell, "pos": d_sk.grid.cell_center(ai_crate_cell)}
	d_sk.commander._run_map_control()
	assert(str(ai_crate_u.order) == "intercept", "AI commander must dispatch idle unit toward nearby unguarded supply crate")

	d_sk.sound.set_muted(true)
	for sp: Node in d_sk.sound.get_children():
		if sp is AudioStreamPlayer:
			sp.stop()
			sp.stream = null
	d_sk.sound.streams.clear()
	d_sk.sound.voice_streams.clear()
	d_sk.queue_free()
	await process_frame
	await process_frame
	await process_frame

	# 6. Campaign, briefing & Syndicate battle music verification on Command shell
	assert(ResourceLoader.exists("res://assets/campaign_theme.mp3"), "Missing campaign_theme.mp3")
	var camp_stream: Resource = load("res://assets/campaign_theme.mp3")
	assert(camp_stream is AudioStreamMP3, "campaign_theme.mp3 must load as AudioStreamMP3")
	for track_path: String in [
		"res://assets/music/syndicate_stealth_1.mp3",
		"res://assets/music/syndicate_stealth_2.mp3",
		"res://assets/music/syndicate_main_1.mp3",
		"res://assets/music/syndicate_main_2.mp3",
		"res://assets/music/syndicate_combat_1.mp3",
		"res://assets/music/syndicate_combat_2.mp3",
		"res://assets/music/rkn_main_1.mp3",
		"res://assets/music/rkn_main_2.mp3",
		"res://assets/music/rkn_combat_1.mp3",
		"res://assets/music/rkn_combat_2.mp3",
		"res://assets/music/f7_boss_theme.mp3",
	]:
		assert(ResourceLoader.exists(track_path), "Missing battle track: " + track_path)
		assert(load(track_path) is AudioStreamMP3, "Battle track must load as AudioStreamMP3: " + track_path)
	var shell := preload("res://scenes/command.tscn").instantiate()
	get_root().add_child(shell)
	await process_frame
	assert(is_instance_valid(shell.campaign_music_player), "MatchShell must create CampaignMusic player")
	assert(is_instance_valid(shell.battle_music_player), "MatchShell must create BattleMusic player")
	assert(AudioServer.bus_count == 1 and shell.music_player.bus == &"Master" and shell.campaign_music_player.bus == &"Master" and shell.battle_music_player.bus == &"Master", "WebGL2 build must route all music through single Master bus")
	assert((shell.campaign_music_player.stream as AudioStreamMP3).loop, "CampaignMusic stream must loop")
	assert(shell._build_battle_playlist(0, "z1", false)[0].ends_with("syndicate_stealth_1.mp3"), "Z1 must start with Syndicate stealth track")
	assert(shell._build_battle_playlist(0, "z3", false)[0].ends_with("syndicate_main_1.mp3"), "Z3 must start with Syndicate main track")
	assert(shell._build_battle_playlist(0, "z5", false)[0].ends_with("syndicate_combat_1.mp3"), "Z5 must start with Syndicate combat track")
	assert(shell._build_battle_playlist(0, "", false).size() == 6, "Syndicate skirmish must rotate all 6 tracks")
	assert(shell._build_battle_playlist(1, "m1", false)[0].ends_with("order_main_1.mp3"), "M1 must start with Order main track")
	assert(shell._build_battle_playlist(1, "m2", false)[0].ends_with("order_stealth_1.mp3"), "M2 must start with Order stealth track")
	assert(shell._build_battle_playlist(1, "m5", false)[0].ends_with("order_combat_1.mp3"), "M5 must start with Order combat track")
	assert(shell._build_battle_playlist(1, "m6", false)[0].ends_with("order_stealth_1.mp3"), "M6 must start with Order stealth track")
	assert(shell._build_battle_playlist(1, "f7", false)[0].ends_with("order_combat_1.mp3"), "Order F7 Phase 1 must start with Order combat track")
	assert(shell._build_battle_playlist(1, "", false).size() == 6, "Order skirmish must rotate all 6 Order tracks")
	shell._battle_playlist = shell._build_battle_playlist(1, "m1", false)
	assert(shell._load_battle_track(0), "Order battle track 0 must load cleanly")
	var rkn_skirmish: Array[String] = shell._build_battle_playlist(2, "", false)
	assert(rkn_skirmish.size() == 4 and rkn_skirmish[0].ends_with("rkn_main_1.mp3"), "RKN skirmish must start with rkn_main_1.mp3 and rotate 4 RKN tracks")
	assert(not rkn_skirmish.has(shell.F7_BOSS_TRACK), "RKN skirmish must not play F7 boss song")
	var rkn_surv: Array[String] = shell._build_battle_playlist(2, "", true)
	assert(rkn_surv.size() == 4 and rkn_surv[0].ends_with("rkn_combat_1.mp3") and not rkn_surv.has(shell.F7_BOSS_TRACK), "RKN survival must start with rkn_combat_1.mp3 without F7 boss song")
	shell._battle_playlist = rkn_skirmish
	assert(shell._load_battle_track(0), "RKN battle track 0 must load cleanly")
	shell._toggle_music()
	shell._battle_playlist = shell._build_battle_playlist(0, "z1", false)
	assert(shell._load_battle_track(0), "Battle track 0 must load cleanly")
	shell._open_campaign_map()
	assert(shell.music_context == "campaign_map", "Campaign map must set music_context=campaign_map")
	shell.campaign_map.briefing_requested.emit("z1", false)
	assert(shell.music_context == "briefing", "Briefing must set music_context=briefing")
	assert(shell.campaign_briefing.portrait_rect.clip_contents and shell.campaign_briefing.portrait_card.clip_contents, "Briefing portrait container and image must clip_contents")
	shell.campaign_briefing.cancelled.emit()
	assert(shell.music_context == "campaign_map", "Cancelling briefing back to map must keep campaign_map context")
	var shell_f7 := _spawn_district(0, 2, "f7")
	await process_frame
	shell.game = shell_f7
	shell._on_boss_phase_started()
	assert(shell._battle_playlist.size() == 1 and shell._battle_playlist[0] == shell.F7_BOSS_TRACK, "MatchShell._on_boss_phase_started must switch playlist cleanly to F7 boss track")
	shell.game = null
	shell_f7.sound.silence()
	shell_f7.queue_free()
	await process_frame
	# Verify mid-battle PauseMenu "Начать заново" (_restart) cleanly tears down active game & launches a fresh match
	shell.campaign_mission_id = "z5"
	shell.faction = 0
	shell.difficulty = 2
	shell.survival_mode = false
	var old_z5 := DistrictScene.instantiate()
	old_z5.faction = 0
	old_z5.difficulty = 2
	old_z5.campaign_mission_id = "z5"
	old_z5.initial_music_muted = true
	shell.battlefield.add_child(old_z5)
	await process_frame
	shell.game = old_z5
	old_z5.commander.elapsed = 42.0
	assert(not old_z5.match_over, "Active match before restart must have match_over=false")
	shell._restart()
	for _rw in 60:
		await process_frame
		if not shell.loading and is_instance_valid(shell.game) and shell.game != old_z5:
			break
	assert(not shell.loading, "Restart must complete loading")
	assert(is_instance_valid(shell.game) and shell.game != old_z5 and shell.game.campaign_mission_id == "z5", "Mid-battle _restart() must replace active match with a fresh Z5 instance")
	assert(shell.game.commander.elapsed < 1.0, "Restarted match must reset commander.elapsed near 0")
	shell.open_menu()
	assert(shell.music_context == "menu", "Returning to main menu must restore music_context=menu")
	shell.menu.show_loading(0, 1, "Z1")
	for lb_btn: Control in [shell.menu.codex_button, shell.menu.records_button, shell.menu.gfx_button, shell.menu.fs_button, shell.menu.lang_button, shell.menu.music_button]:
		assert(is_instance_valid(lb_btn) and not lb_btn.visible, "Loading screen must hide all bottom-bar buttons")
	shell.menu.show_start()
	var pm_chk := preload("res://scripts/pause_menu.gd").new()
	shell.add_child(pm_chk)
	await process_frame
	var pm_ctrls: Array = [pm_chk.resume_btn, pm_chk.restart_btn, pm_chk.campaign_btn, pm_chk.menu_btn, pm_chk.music_slider, pm_chk.sfx_slider]
	pm_ctrls.append_array(pm_chk.speed_buttons)
	assert(pm_chk.gfx_buttons.size() == 3, "PauseMenu must expose 3 graphics quality buttons")
	pm_ctrls.append_array(pm_chk.gfx_buttons)
	for pm_ctrl: Control in pm_ctrls:
		assert(pm_ctrl != null and pm_ctrl.focus_mode == Control.FOCUS_NONE, "PauseMenu control must use FOCUS_NONE")
	assert(pm_chk.hint_lbl != null and pm_chk.hint_lbl.size.x >= 380.0 and pm_chk.hint_lbl.size.y >= 40.0, "PauseMenu hint_lbl must have comfortable multi-line width/height")
	pm_chk.queue_free()
	await process_frame
	shell.queue_free()
	await process_frame
	await process_frame
	# 10. English localization (RU/EN), custom icon, and cross-play PvP URL verification
	assert(str(ProjectSettings.get_setting("application/config/icon", "")) == "res://assets/icon.png", "App icon must be configured in project.godot")
	assert(ResourceLoader.exists("res://assets/icon.png"), "Missing res://assets/icon.png")
	var pvp_chk := preload("res://scripts/pvp_client.gd").new()
	assert(pvp_chk._resolve_url() == "wss://amvfeed.com/games/pepelnoe-koltso/ws", "PvpClient must default to amvfeed.com WSS relay")
	pvp_chk.free()
	TranslationServer.set_locale("en")
	assert(String(TranslationServer.translate("Синдикат Самоката")) == "Scooter Syndicate", "EN translation mismatch: %s" % String(TranslationServer.translate("Синдикат Самоката")))
	assert(String(TranslationServer.translate("Кампания")) != "Кампания", "EN translation for Кампания missing")
	var tr_lbl := Label.new()
	tr_lbl.text = "Синдикат Самоката"
	get_root().add_child(tr_lbl)
	await process_frame
	assert(tr_lbl.atr(tr_lbl.text) == "Scooter Syndicate", "Label.atr() failed in EN locale (got '%s')" % tr_lbl.atr(tr_lbl.text))
	tr_lbl.queue_free()
	var en_ui := Control.new()
	en_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_root().add_child(en_ui)
	var en_cmap := CampaignMap.new()
	en_ui.add_child(en_cmap)
	en_cmap.refresh()
	var en_cbrief := CampaignBriefing.new()
	en_ui.add_child(en_cbrief)
	en_cbrief.start_sequence("z1", "briefing", false)
	var en_z1 := _spawn_district(0, 0, "z1")
	await process_frame
	for _ei in 4:
		en_z1.advance_match(0.25)
	en_z1.queue_free()
	en_ui.queue_free()
	await process_frame
	await process_frame
	TranslationServer.set_locale("ru")
	assert(String(TranslationServer.translate("Синдикат Самоката")) == "Синдикат Самоката", "Restoring RU locale must return Russian text")

	# 10b. Auto-locale detection, 12 Achievements, LeaderboardClient signature & RecordsModal (RU + EN)
	var StatsStoreCls := preload("res://scripts/stats_store.gd")
	assert(StatsStoreCls.locale_from_tag("en-US") == "en", "en-US must map to en")
	assert(StatsStoreCls.locale_from_tag("fr-FR") == "en", "fr-FR must map to en")
	assert(StatsStoreCls.locale_from_tag("ru-RU") == "ru", "ru-RU must map to ru")
	assert(StatsStoreCls.locale_from_tag("kk-KZ") == "ru", "kk-KZ must map to ru")
	assert(StatsStoreCls.locale_from_tag("") == "ru", "empty locale tag must default to ru")
	var AchCls := preload("res://scripts/achievements.gd")
	assert(AchCls.DEFS.size() == 12, "Expected 12 achievements, got %d" % AchCls.DEFS.size())
	TranslationServer.set_locale("en")
	for ad: Dictionary in AchCls.DEFS:
		assert(String(TranslationServer.translate(str(ad.title))) != str(ad.title), "Missing EN title for achievement: " + str(ad.id))
		assert(String(TranslationServer.translate(str(ad.desc))) != str(ad.desc), "Missing EN desc for achievement: " + str(ad.id))
	var LbClientCls := preload("res://scripts/leaderboard_client.gd")
	var sig_test: String = LbClientCls.make_signature("survival", "deadbeef12345678", 0, 10, 400, 0, 0)
	assert(sig_test.length() == 64, "SHA-256 signature must be 64 hex chars")
	var lb_inst := LbClientCls.new()
	assert(lb_inst._resolve_api_url() == "https://amvfeed.com/games/pepelnoe-koltso/leaderboard.php", "Default leaderboard URL mismatch")
	var rec_modal := preload("res://scripts/records_modal.gd").new()
	get_root().add_child(lb_inst)
	get_root().add_child(rec_modal)
	await process_frame
	rec_modal.board_data = {
		"ok": true,
		"daily_date": "2026-12-02",
		"daily": [{"player_id": "deadbeef12345678", "name": "Tester", "faction": 0, "difficulty": 2, "waves": 0, "time_s": 190, "stars": 0, "completed": 0, "kills": 36}],
		"survival": [{"player_id": "deadbeef12345678", "name": "Tester", "faction": 0, "difficulty": 1, "waves": 10, "time_s": 400, "stars": 0, "completed": 0, "kills": 55}],
		"campaign": [{"player_id": "deadbeef12345678", "name": "Tester", "faction": 1, "difficulty": 1, "waves": 0, "time_s": 2400, "stars": 39, "completed": 13, "kills": 0}],
		"skirmish": [{"player_id": "deadbeef12345678", "name": "Tester", "faction": 2, "difficulty": 2, "waves": 0, "time_s": 215, "stars": 0, "completed": 0, "kills": 48}],
		"ranks": {"daily": 1, "survival": 1, "campaign": 1, "skirmish": 1}
	}
	for loc_mode: String in ["en", "ru"]:
		TranslationServer.set_locale(loc_mode)
		rec_modal.active_section = "leaderboard"
		for bname: String in ["daily", "survival", "campaign", "skirmish"]:
			rec_modal.active_board = bname
			rec_modal._rebuild()
			await process_frame
		rec_modal.active_section = "achievements"
		rec_modal._rebuild()
		await process_frame
	rec_modal.queue_free()
	lb_inst.queue_free()
	await process_frame

	# 10c. Daily Ops determinism, Daily District simulation, and 3D Codex modal (RU + EN)
	var DailyOpsCls := preload("res://scripts/daily_ops.gd")
	var d_spec_a: Dictionary = DailyOpsCls.spec_for_date("2026-12-02")
	var d_spec_b: Dictionary = DailyOpsCls.spec_for_date("2026-12-02")
	assert(d_spec_a == d_spec_b and not str(d_spec_a.get("map_id", "")).is_empty(), "DailyOps spec must be deterministic")
	for day_i in range(1, 31):
		var ds: Dictionary = DailyOpsCls.spec_for_date("2026-12-%02d" % day_i)
		assert(int(ds.get("enemy_faction", -1)) in [0, 1] and str(ds.get("map_id", "")) != "kremlin_finale", "DailyOps must not spoil RKN faction or Kremlin finale")
	var d_daily := DistrictScene.instantiate()
	d_daily.daily_mode = true
	d_daily.daily_spec = d_spec_a.duplicate(true)
	d_daily.initial_music_muted = true
	get_root().add_child(d_daily)
	await process_frame
	for _di in 4:
		d_daily.advance_match(0.25)
	d_daily.queue_free()
	await process_frame

	var codex_inst := preload("res://scripts/codex_modal.gd").new()
	get_root().add_child(codex_inst)
	await process_frame
	for loc_c: String in ["en", "ru"]:
		TranslationServer.set_locale(loc_c)
		for ctab: String in ["units", "buildings", "commanders"]:
			codex_inst.open_modal(ctab)
			await process_frame
	if not CampaignStore.is_rkn_unlocked():
		codex_inst.active_faction = 2
		codex_inst.open_modal("units")
		await process_frame
		assert(codex_inst.active_faction == 0, "Locked RKN faction must reset active_faction to 0 in Codex")
		var fac2_btn := codex_inst._body_box.get_node_or_null("CodexFac_2") as Button
		assert(fac2_btn != null and fac2_btn.disabled, "CodexFac_2 must be disabled until F7 is completed")
		codex_inst.selected_co = "mosadmin"
		codex_inst.open_modal("commanders")
		await process_frame
		assert(codex_inst.selected_co == "max", "Locked RKN commander must reset selected_co to max")
		var co_mos := codex_inst._body_box.get_node_or_null("CodexCO_mosadmin") as Button
		var co_rila := codex_inst._body_box.get_node_or_null("CodexCO_rila") as Button
		assert(co_mos != null and co_mos.disabled and co_rila != null and co_rila.disabled, "RKN commanders must stay locked in Codex before F7")
	codex_inst.selected_co = "max"
	codex_inst.open_modal("commanders")
	await process_frame
	var p_frame_node := codex_inst._body_box.find_child("PortraitFrame", true, false) as Panel
	var p_img_node := codex_inst._body_box.find_child("PortraitImg", true, false) as TextureRect
	assert(p_frame_node != null and p_frame_node.clip_contents, "Codex PortraitFrame must clip portrait image")
	assert(p_img_node != null and p_img_node.size.x <= 228.5 and p_img_node.size.y <= 228.5, "Codex PortraitImg must stay within 228x228 bounds (got %s)" % str(p_img_node.size if p_img_node != null else Vector2.ZERO))

	codex_inst.open_modal("units")
	await process_frame
	codex_inst.selected_unit = "gendo_mech"
	codex_inst._spawn_preview_model()
	await process_frame
	assert(codex_inst._preview_root.get_child_count() > 0, "Codex preview root must load gendo_mech model")
	codex_inst.selected_unit = "rkn_boss"
	codex_inst._spawn_preview_model()
	await process_frame
	assert(codex_inst._preview_root.get_child_count() > 0, "Codex preview root must contain spawned model")
	var preview_model := codex_inst._preview_root.get_child(0)
	assert(preview_model.has_meta("_cel_touched") or codex_inst.cel_mode == 0, "Codex 3D preview model must apply CelStyle when cel_mode != 0")
	if codex_inst.cel_mode != 0:
		var cel_cls := preload("res://scripts/cel_style.gd")
		var cel_mat_found := false
		var boss_em_tex_ok := false
		var cq: Array[Node] = [preview_model]
		while not cq.is_empty():
			var cn: Node = cq.pop_back()
			for ch in cn.get_children():
				cq.append(ch)
			if cn is MeshInstance3D and (cn as MeshInstance3D).mesh != null:
				var cmesh := cn as MeshInstance3D
				if cmesh.material_override is ShaderMaterial and (cmesh.material_override as ShaderMaterial).shader == cel_cls.CelShader:
					var sh_m := cmesh.material_override as ShaderMaterial
					cel_mat_found = true
					if bool(sh_m.get_shader_parameter("has_emission_tex")) and int(sh_m.get_shader_parameter("emission_op")) == 1:
						boss_em_tex_ok = true
				for cs in cmesh.mesh.get_surface_count():
					var sm: Material = cmesh.get_surface_override_material(cs)
					if sm is ShaderMaterial and (sm as ShaderMaterial).shader == cel_cls.CelShader:
						var sh_s := sm as ShaderMaterial
						cel_mat_found = true
						if bool(sh_s.get_shader_parameter("has_emission_tex")) and int(sh_s.get_shader_parameter("emission_op")) == 1:
							boss_em_tex_ok = true
		assert(cel_mat_found and boss_em_tex_ok, "Codex 3D preview must use CelShader and preserve emission_tex + EMISSION_OP_MULTIPLY on rkn_boss")
	assert(is_instance_valid(codex_inst._world_env) and codex_inst._world_env.environment != null and codex_inst._world_env.environment.tonemap_mode == Environment.TONE_MAPPER_FILMIC, "Codex 3D viewport must use Filmic tonemapping")
	assert(codex_inst._disc_mat is ShaderMaterial, "Codex turntable pedestal must use holographic ShaderMaterial")
	var boss_top_px: Vector2 = codex_inst._cam.unproject_position(Vector3(0.0, 6.79, -0.65))
	var boss_feet_px: Vector2 = codex_inst._cam.unproject_position(Vector3(0.0, 0.0, 0.0))
	assert(boss_top_px.y >= 12.0 and boss_feet_px.y <= 328.0, "Codex rkn_boss must fit cleanly inside 430x356 viewport (top_y=%.1f, feet_y=%.1f)" % [boss_top_px.y, boss_feet_px.y])
	var codex_halo := preview_model.get_node_or_null("BossHaloOuter") as Node3D
	var codex_mons := preview_model.get_node_or_null("BossMonoliths") as Node3D
	var codex_head := preview_model.find_child("Head", true, false) as Node3D
	var codex_motes := preview_model.get_node_or_null("BossEnergyMotes") as Node3D
	assert(codex_mons != null and codex_mons.get_child_count() == 4, "Codex rkn_boss BossMonoliths must keep 4 children")
	assert(codex_motes != null and codex_motes.get_child_count() >= 6, "Codex rkn_boss must expose BossEnergyMotes sparkles")
	var rot_h0 := codex_halo.rotation.z
	var rot_m0 := codex_mons.rotation.y
	var head_y0 := codex_head.rotation.y
	codex_inst._process(0.45)
	assert(absf(codex_halo.rotation.z - rot_h0) > 0.05 and absf(codex_mons.rotation.y - rot_m0) > 0.05 and absf(codex_head.rotation.y - head_y0) > 0.02, "Codex rkn_boss must animate live (halo, monoliths, head)")
	codex_inst.close_modal()
	codex_inst.queue_free()
	await process_frame
	TranslationServer.set_locale("ru")

	# Verify OpenD2K-inspired BattleFX combat VFX overhaul (pools, ember_bed, canopy smoke, dust wakes, shell trails)
	var vfx_cls := preload("res://scripts/battle_fx.gd")
	assert(vfx_cls.LIMIT >= 540 and vfx_cls.SCORCH_LIMIT >= 64, "BattleFX limits must support sustained smoke/ember/crater battlefields")
	var vfx_node: Node3D = vfx_cls.new()
	get_root().add_child(vfx_node)
	vfx_node.quality_level = 2
	vfx_node.prewarm_shaders(Vector3.ZERO)
	for wk: String in ["shell", "pulse", "rifle", "beam"]:
		vfx_node.fire(Vector3(0.0, 1.0, 0.0), Vector3(12.0, 0.8, 4.0), wk, 0)
	vfx_node.dust(Vector3(2.0, 0.0, 2.0), Vector3.BACK, true)
	vfx_node.burst(Vector3(4.0, 0.0, 4.0), false)
	vfx_node.burst(Vector3(8.0, 0.0, 4.0), true)
	assert(vfx_node.scorches.size() >= 2, "Light and heavy bursts must spawn scorch craters")
	var seen_modes := {}
	for _vi in 60:
		for lf in vfx_node.live:
			seen_modes[str(lf.mode)] = true
		vfx_node._process(0.05)
	for req_m: String in ["ember_bed", "smoke", "column", "dust", "shell"]:
		assert(seen_modes.has(req_m), "BattleFX overhaul must spawn and simulate '%s' flecks cleanly" % req_m)
	vfx_node.clear()
	vfx_node.queue_free()
	await process_frame

	preload("res://scripts/street_decals.gd").clear_cache()
	preload("res://scripts/ambient_life.gd").clear_cache()

	print("TEST_FULL_CAMPAIGN_OK (scripts=%d, missions=13)" % script_count)
	quit(0)


func _spawn_district(side: int, diff: int, mission_id: String) -> Node:
	var inst := DistrictScene.instantiate()
	inst.faction = side
	inst.difficulty = diff
	inst.campaign_mission_id = mission_id
	inst.initial_music_muted = true
	inst.match_ended.connect(func(w: bool) -> void:
		_last_won = w
		_ended_count += 1)
	get_root().add_child(inst)
	return inst


func _team_unit_count(sim: Node, tm: int) -> int:
	var n := 0
	for u: Dictionary in sim.units.values():
		if int(u.team) == tm:
			n += 1
	return n
