extends SceneTree

const DistrictScene := preload("res://scenes/district.tscn")
const UnitModels := preload("res://scripts/unit_models.gd")
const BaseModels := preload("res://scripts/base_models.gd")

const MAPS := [
	{"id": "center", "mission": ""},
	{"id": "patriki", "mission": "z1"},
	{"id": "arbat", "mission": "m1"},
	{"id": "metro_komsomolskaya", "mission": "z2"},
	{"id": "metro_mayakovskaya", "mission": "m2"},
	{"id": "moscow_city", "mission": "z3"},
	{"id": "zil_factory", "mission": "m3"},
	{"id": "mkad_highway", "mission": "z4"},
	{"id": "vdnh_park", "mission": "m4"},
	{"id": "ostankino", "mission": "z5"},
	{"id": "msu_hills", "mission": "m5"},
	{"id": "metro_d6", "mission": "z6"},
	{"id": "metro_gost74", "mission": "m6"},
	{"id": "kremlin_finale", "mission": "f7"}
]


func _init() -> void:
	call_deferred("_run")


func _count_tree(node: Node) -> Dictionary:
	var stats := {"nodes": 0, "mi": 0, "mmi": 0, "lights": 0, "particles": 0}
	var q: Array[Node] = [node]
	while not q.is_empty():
		var cur: Node = q.pop_back()
		stats.nodes += 1
		if cur is MultiMeshInstance3D:
			stats.mmi += 1
		elif cur is MeshInstance3D:
			stats.mi += 1
		elif cur is OmniLight3D or cur is SpotLight3D:
			stats.lights += 1
		elif cur is GPUParticles3D:
			stats.particles += 1
		for ch in cur.get_children():
			q.append(ch)
	return stats


func _check_nan_actors(d: Node) -> int:
	var bad := 0
	for u: Dictionary in d.combat.units.values():
		var p: Vector3 = u.pos
		if not p.is_finite():
			bad += 1
	for b: Dictionary in d.economy.buildings.values():
		var hp_val := float(b.get("hp", 0.0))
		if is_nan(hp_val) or is_inf(hp_val):
			bad += 1
		if b.has("center"):
			var bp: Vector3 = b.center
			if not bp.is_finite():
				bad += 1
	return bad


func _spawn_district(map_id: String, mission_id: String, side: int = 0) -> Node:
	var d := DistrictScene.instantiate()
	d.map_id = map_id
	d.campaign_mission_id = mission_id
	d.faction = side
	d.difficulty = 1
	d.initial_music_muted = true
	d.initial_graphics_quality = 1
	get_root().add_child(d)
	return d


func _pct(sorted_arr: Array[float], q: float) -> float:
	if sorted_arr.is_empty():
		return 0.0
	var idx := clampi(int(floor(q * float(sorted_arr.size() - 1))), 0, sorted_arr.size() - 1)
	return sorted_arr[idx]


func _run() -> void:
	TranslationServer.set_locale("ru")

	# 1. Cold vs Warm Asset Spawn Stutter Audit
	print("=== SECTION 1: COLD VS WARM SPAWN STUTTERS ===")
	for kind_v in UnitModels.GLB_PATHS.keys():
		var kind := str(kind_v)
		var t0 := Time.get_ticks_usec()
		var n1 := UnitModels.make(kind, 0)
		var cold_ms := float(Time.get_ticks_usec() - t0) / 1000.0
		var t1 := Time.get_ticks_usec()
		var n2 := UnitModels.make(kind, 0)
		var warm_ms := float(Time.get_ticks_usec() - t1) / 1000.0
		n1.free()
		n2.free()
		print("UNIT_SPAWN kind=%s cold_ms=%.2f warm_ms=%.2f" % [kind, cold_ms, warm_ms])

	var bspecs := [
		["yard", Vector2i(3, 3)],
		["generator", Vector2i(2, 2)],
		["refinery", Vector2i(3, 2)],
		["barracks", Vector2i(2, 2)],
		["factory", Vector2i(3, 3)],
		["turret", Vector2i(1, 1)]
	]
	for f in 3:
		for bs: Array in bspecs:
			var bk := str(bs[0])
			var bsz: Vector2i = bs[1]
			var t0 := Time.get_ticks_usec()
			var b1 := BaseModels.building(bk, f, bsz)
			var cold_ms := float(Time.get_ticks_usec() - t0) / 1000.0
			var t1 := Time.get_ticks_usec()
			var b2 := BaseModels.building(bk, f, bsz)
			var warm_ms := float(Time.get_ticks_usec() - t1) / 1000.0
			b1.free()
			b2.free()
			if cold_ms >= 3.0 or warm_ms >= 1.5:
				print("BLDG_SPAWN kind=%s_f%d cold_ms=%.2f warm_ms=%.2f" % [bk, f, cold_ms, warm_ms])

	# 2. All 14 Maps Load Time, Scene Complexity & Orphan Leak Audit
	print("=== SECTION 2: 14 MAPS COMPLEXITY & ORPHAN LEAK AUDIT ===")
	await process_frame
	var base_orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var base_objs := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for spec: Dictionary in MAPS:
		var mid := str(spec.id)
		var miss := str(spec.mission)
		var orph_before := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
		var obj_before := int(Performance.get_monitor(Performance.OBJECT_COUNT))
		var t0 := Time.get_ticks_usec()
		var d := _spawn_district(mid, miss, 0)
		for _f in 5:
			await process_frame
		var load_ms := float(Time.get_ticks_usec() - t0) / 1000.0
		var cnt := _count_tree(d)
		var nan_cnt := _check_nan_actors(d)
		assert(nan_cnt == 0, "NaN actors on map %s" % mid)
		d.queue_free()
		for _f in 4:
			await process_frame
		var orph_delta := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) - orph_before
		var obj_delta := int(Performance.get_monitor(Performance.OBJECT_COUNT)) - obj_before
		print("MAP_AUDIT id=%s load_ms=%.1f nodes=%d mi=%d mmi=%d lights=%d fx=%d orphan_delta=%d obj_delta=%d" % [
			mid, load_ms, int(cnt.nodes), int(cnt.mi), int(cnt.mmi), int(cnt.lights), int(cnt.particles), orph_delta, obj_delta
		])

	# 3x rapid restart stress test on center
	print("=== SECTION 2B: 3X RESTART LEAK STRESS TEST (center) ===")
	var r0_orph := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var r0_obj := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for ri in 3:
		var d := _spawn_district("center", "", 0)
		for _f in 20:
			d.advance_match(0.05)
			await process_frame
		d.queue_free()
		for _f in 4:
			await process_frame
		var cur_orph := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) - r0_orph
		var cur_obj := int(Performance.get_monitor(Performance.OBJECT_COUNT)) - r0_obj
		print("RESTART_STEP iter=%d orphan_cum=%d obj_cum=%d" % [ri + 1, cur_orph, cur_obj])
	var total_orph_delta := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) - base_orphans
	var total_obj_delta := int(Performance.get_monitor(Performance.OBJECT_COUNT)) - base_objs
	print("OVERALL_LEAK_DELTA orphans=%d objects=%d" % [total_orph_delta, total_obj_delta])

	# 3. Heavy Combat CPU Tick & Subsystem Breakdown (F7 Kremlin Finale)
	print("=== SECTION 3: HEAVY COMBAT SUBSYSTEM BREAKDOWN (kremlin_finale F7) ===")
	var f7 := _spawn_district("kremlin_finale", "f7", 0)
	await process_frame
	f7.apply_graphics_quality(2)
	if is_instance_valid(f7.weather_rain):
		f7.weather_rain.forced_rain = 0.85
		f7.weather_rain.rain_amount = 0.85
	if is_instance_valid(f7.day_night):
		f7.day_night.set_weather_rain(0.85)
	var extra_kinds := ["buggy", "apc", "neuro", "carrier", "howitzer", "streamer", "drone"]
	var ally_ids: Array[int] = []
	for i in 22:
		var uk: String = extra_kinds[i % extra_kinds.size()]
		var team := 0
		var cell := Vector2i(18 + (i % 7) * 2, 26 + (i / 7) * 2)
		var u: Dictionary = f7.combat._spawn(uk, team, cell)
		if not u.is_empty():
			ally_ids.append(int(u.id))
	var rkn_kinds := ["rkn_rover", "rkn_censor", "rkn_enforcer", "rkn_firewall", "rkn_obelisk"]
	for i in 14:
		var rk: String = rkn_kinds[i % rkn_kinds.size()]
		var cell := Vector2i(18 + (i % 6) * 2, 16 + (i / 6) * 2)
		f7.combat._spawn(rk, 2, cell)
	f7.combat.command_attack_move(ally_ids, Vector2i(24, 10), false, 0)
	f7.selected = ally_ids.slice(0, mini(12, ally_ids.size()))

	# Trigger heavy ability VFX
	f7.combat.use_ability(f7.grid.cell_center(Vector2i(24, 15)), 0)
	if is_instance_valid(f7.troops) and is_instance_valid(f7.troops.effects):
		var fx: Node = f7.troops.effects
		var bpos: Vector3 = f7.grid.cell_center(Vector2i(24, 14))
		fx.burst(bpos, true)
		fx.spawn_emp_dome(bpos, 7.0)
		fx.spawn_ban_shockwave(bpos, 5.0)
		fx.fire(bpos + Vector3(-4.0, 0.8, 0.0), bpos + Vector3(4.0, 0.5, 0.0), "beam", 0)

	var tick_times: Array[float] = []
	var sum_econ := 0.0
	var sum_cmd := 0.0
	var sum_sim := 0.0
	var sum_base := 0.0
	var sum_troops := 0.0
	var sum_fog := 0.0
	var sum_fx := 0.0
	var sum_minimap := 0.0
	var minimap_runs := 0
	var mmap = f7.panel.get("radar") if is_instance_valid(f7.panel) else null
	var dt := 0.05
	for ti in 240:
		var t_all0 := Time.get_ticks_usec()

		var t0 := Time.get_ticks_usec()
		f7.economy.advance(dt)
		var t1 := Time.get_ticks_usec()
		f7.commander.advance(dt)
		var t2 := Time.get_ticks_usec()
		f7.combat.advance(dt)
		var t3 := Time.get_ticks_usec()
		f7.fog.tick_reveals(dt)
		if ti % 3 == 0:
			f7.fog.refresh()
		if is_instance_valid(f7.fog):
			f7.fog._process(dt)
		var t4 := Time.get_ticks_usec()
		f7.base.sync()
		var t5 := Time.get_ticks_usec()
		f7.troops.sync(f7.selected)
		var t6 := Time.get_ticks_usec()
		if is_instance_valid(f7.troops) and is_instance_valid(f7.troops.effects):
			f7.troops.effects._process(dt)
		var t7 := Time.get_ticks_usec()
		if mmap != null and ti % 4 == 0:
			mmap.rebuild_terrain()
			minimap_runs += 1
		var t8 := Time.get_ticks_usec()

		sum_econ += float(t1 - t0) / 1000.0
		sum_cmd += float(t2 - t1) / 1000.0
		sum_sim += float(t3 - t2) / 1000.0
		sum_fog += float(t4 - t3) / 1000.0
		sum_base += float(t5 - t4) / 1000.0
		sum_troops += float(t6 - t5) / 1000.0
		sum_fx += float(t7 - t6) / 1000.0
		sum_minimap += float(t8 - t7) / 1000.0
		tick_times.append(float(t8 - t_all0) / 1000.0)

		if ti % 20 == 0:
			f7.troops.effects.burst(f7.grid.cell_center(Vector2i(24, 15)), true)
		if ti % 8 == 0:
			await process_frame

	assert(_check_nan_actors(f7) == 0, "NaN actors after F7 combat")
	var sorted_t := tick_times.duplicate()
	sorted_t.sort()
	var sum_tot := 0.0
	var spk16 := 0
	var spk33 := 0
	for v: float in tick_times:
		sum_tot += v
		if v > 16.6:
			spk16 += 1
		if v > 33.3:
			spk33 += 1
	var unit_cnt: int = f7.combat.units.size()
	var fleck_live: int = f7.troops.effects.live.size() if is_instance_valid(f7.troops.effects) else 0
	print("COMBAT_CPU units=%d live_fx=%d avg_ms=%.3f p95_ms=%.3f p99_ms=%.3f max_ms=%.3f spk16=%d spk33=%d" % [
		unit_cnt, fleck_live, sum_tot / float(tick_times.size()), _pct(sorted_t, 0.95), _pct(sorted_t, 0.99), sorted_t[sorted_t.size() - 1], spk16, spk33
	])
	print("SUBSYSTEM_AVG_MS econ=%.3f cmd=%.3f sim=%.3f fog=%.3f base_sync=%.3f troops_sync=%.3f fx=%.3f minimap_per_call=%.3f" % [
		sum_econ / 240.0, sum_cmd / 240.0, sum_sim / 240.0, sum_fog / 240.0, sum_base / 240.0, sum_troops / 240.0, sum_fx / 240.0,
		(sum_minimap / float(maxi(1, minimap_runs)))
	])
	f7.queue_free()
	for _f in 3:
		await process_frame

	# 4. Edge-case & Runtime Bug Fuzzing
	print("=== SECTION 4: EDGE-CASE & BUG FUZZING ===")
	var c_map := _spawn_district("center", "", 0)
	await process_frame
	for q_i: int in [0, 1, 2, 0, 2, 1]:
		c_map.apply_graphics_quality(q_i)
		await process_frame
	var bridge_idx := 0
	if not c_map.grid.bridge_state.is_empty():
		var b_center: Vector3 = c_map.grid.bridge_state[0].center
		var b_cell: Vector2i = c_map.grid.world_to_cell(b_center)
		var mv_ids: Array[int] = []
		for u_id: int in c_map.combat.units:
			var u: Dictionary = c_map.combat.units[u_id]
			if int(u.team) == 0:
				mv_ids.append(u_id)
		c_map.combat.command_move(mv_ids, b_cell + Vector2i(0, 8), false, 0)
		for _s in 10:
			c_map.advance_match(0.1)
		c_map.grid.damage_bridge(bridge_idx, 999.0)
		for _s in 15:
			c_map.advance_match(0.1)
		c_map.grid.repair_bridge(bridge_idx)
		for _s in 15:
			c_map.advance_match(0.1)
	# Kill half units & damage an enemy building
	var uids: Array = c_map.combat.units.keys()
	for idx_u in range(0, uids.size(), 2):
		var u: Dictionary = c_map.combat.units.get(uids[idx_u], {})
		if not u.is_empty():
			u.hp = -10.0
	var bids: Array = c_map.economy.buildings.keys()
	for b_id in bids:
		var b: Dictionary = c_map.economy.buildings[b_id]
		if int(b.team) != 0:
			b.hp = -10.0
			break
	for _s in 30:
		c_map.advance_match(0.05)
	assert(_check_nan_actors(c_map) == 0, "NaN actors after bridge+kill fuzz")
	c_map.queue_free()
	await process_frame

	for ug_mid: String in ["metro_komsomolskaya", "metro_d6"]:
		var m_id := "z2" if ug_mid == "metro_komsomolskaya" else "z6"
		var mg := _spawn_district(ug_mid, m_id, 0)
		await process_frame
		for di in mg.grid.blast_doors.size():
			mg.grid.open_blast_door(di)
		for _s in 12:
			mg.advance_match(0.1)
		assert(_check_nan_actors(mg) == 0, "NaN actors after blast door fuzz on " + ug_mid)
		mg.queue_free()
		await process_frame

	print("PERF_BUG_AUDIT_OK")
	quit(0)
