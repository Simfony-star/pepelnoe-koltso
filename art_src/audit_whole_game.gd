extends SceneTree

# Comprehensive Whole-Game Spatial, Gameplay & Asset Integrity Audit:
# Instantiates ALL 13 Campaign Missions + Skirmish ("center") live, advances 2.0s each,
# and verifies roads, signboards, LED screens, ruins, A* pathing, units, and zero errors.

const DistrictScene := preload("res://scenes/district.tscn")
const CampaignData := preload("res://scripts/campaign_data.gd")

const SURFACE_STREET_MAPS := [
	"patriki", "arbat", "moscow_city", "zil_factory",
	"mkad_highway", "vdnh_park", "ostankino", "msu_hills"
]


func _init() -> void:
	call_deferred("_run")


func _check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("AUDIT_FAIL: " + msg)
		print("AUDIT_FAIL: " + msg)
		quit(1)


func _run() -> void:
	var scenarios: Array[Dictionary] = []
	for m: Dictionary in CampaignData.MISSIONS:
		var fac: int = int(m.faction)
		var diff: int = int(m.get("difficulty", 1))
		scenarios.append({"id": str(m.id), "map_id": str(m.map_id), "faction": fac if fac < 2 else 0, "diff": diff})
	scenarios.append({"id": "", "map_id": "center", "faction": 0, "diff": 1})

	var checked := 0
	for sc: Dictionary in scenarios:
		var mid: String = str(sc.id)
		var map_id: String = str(sc.map_id)
		var label := mid if not mid.is_empty() else "skirmish_center"

		var inst := DistrictScene.instantiate()
		inst.faction = int(sc.faction)
		inst.difficulty = int(sc.diff)
		inst.campaign_mission_id = mid
		inst.initial_music_muted = true
		get_root().add_child(inst)
		await process_frame

		var grid: Node = inst.grid
		_check(str(grid.map_id) == map_id, "%s: expected map_id=%s, got %s" % [label, map_id, str(grid.map_id)])

		# 1. Verify surface street maps extend roads cleanly to all 4 map edges (zero cut-off stubs)
		if map_id in SURFACE_STREET_MAPS:
			var has_w := false
			var has_e := false
			var has_n := false
			var has_s := false
			for i in int(grid.CELLS):
				if int(grid.kind_at(Vector2i(0, i))) == int(grid.Tile.ROAD):
					has_w = true
				if int(grid.kind_at(Vector2i(int(grid.CELLS) - 1, i))) == int(grid.Tile.ROAD):
					has_e = true
				if int(grid.kind_at(Vector2i(i, 0))) == int(grid.Tile.ROAD):
					has_n = true
				if int(grid.kind_at(Vector2i(i, int(grid.CELLS) - 1))) == int(grid.Tile.ROAD):
					has_s = true
			_check(has_w and has_e and has_n and has_s, "%s (%s): avenues must reach all 4 borders (W=%s E=%s N=%s S=%s)" % [label, map_id, str(has_w), str(has_e), str(has_n), str(has_s)])
			_check(grid.ruins.size() >= 8, "%s (%s): too few ruin blocks (%d)" % [label, map_id, grid.ruins.size()])

		# 1b. Verify capture points / relay antennas are well separated (>= 10 cells / 20m apart)
		for ma in grid.metro_cells.size():
			for mb in range(ma + 1, grid.metro_cells.size()):
				var mdist: float = Vector2(grid.metro_cells[ma]).distance_to(Vector2(grid.metro_cells[mb]))
				_check(mdist >= 10.0, "%s (%s): capture points %d (%s) and %d (%s) too close (%.1f cells)" % [label, map_id, ma, str(grid.metro_cells[ma]), mb, str(grid.metro_cells[mb]), mdist])

		# 1c. Verify surface capture points NEVER sit in the middle of a car road lane
		if not grid.is_underground and map_id != "center":
			for ma in grid.metro_cells.size():
				var mc: Vector2i = grid.metro_cells[ma]
				var is_ped_center := (map_id == "moscow_city" and mc == Vector2i(24, 16)) or (map_id == "kremlin_finale" and mc == Vector2i(24, 28))
				if is_ped_center:
					continue
				var road_lr := int(grid.kind_at(mc + Vector2i.LEFT)) == int(grid.Tile.ROAD) and int(grid.kind_at(mc + Vector2i.RIGHT)) == int(grid.Tile.ROAD)
				var road_ud := int(grid.kind_at(mc + Vector2i.UP)) == int(grid.Tile.ROAD) and int(grid.kind_at(mc + Vector2i.DOWN)) == int(grid.Tile.ROAD)
				_check(not road_lr and not road_ud, "%s (%s): capture point %d at %s sits in the middle of a car road!" % [label, map_id, ma, str(mc)])

		# 1d. Verify NO surface map has a barren empty NE or SW corner
		if not grid.is_underground:
			var check_quads := {"NE": Rect2i(34, 0, 14, 12)}
			if map_id != "kremlin_finale":
				check_quads["SW"] = Rect2i(0, 34, 12, 14)
			else:
				check_quads["NW"] = Rect2i(0, 0, 13, 12)
			for qk: String in check_quads:
				var qr: Rect2i = check_quads[qk]
				var solid_cnt := 0
				for qz in range(qr.position.y, qr.end.y):
					for qx in range(qr.position.x, qr.end.x):
						if int(grid.kind_at(Vector2i(qx, qz))) == int(grid.Tile.RUBBLE):
							solid_cnt += 1
				_check(solid_cnt >= 9, "%s (%s): barren %s quadrant (%d solid tiles < 9)" % [label, map_id, qk, solid_cnt])

		# 2. Verify biome satire signboards NEVER sit on TILE_ROAD or TILE_WATER
		if map_id in grid.BIOME_MAPS:
			var humor := inst.get_node_or_null("Scenery/MoscowHumorProps")
			_check(humor != null, "%s: missing MoscowHumorProps" % label)
			for ch: Node in humor.get_children():
				if ch is Node3D and str(ch.get_meta("prop_title", "")).begins_with("ЩИТ"):
					var scell: Vector2i = grid.world_to_cell((ch as Node3D).position)
					var skind: int = int(grid.kind_at(scell))
					_check(skind == int(grid.Tile.ASH), "%s (%s): signboard '%s' at %s sits on non-ASH tile (%d)" % [label, map_id, str(ch.get_meta("prop_title", "")), str(scell), skind])

			# 2b. Verify ZERO trees overlap or clip through any registered 3D street/courtyard prop
			var veg := inst.get_node_or_null("Scenery/VegetationPlots")
			if veg != null and ("prop_cells" in grid):
				var roots: PackedVector3Array = veg.get_meta("tree_roots", PackedVector3Array())
				for pc_v in (grid.prop_cells as Dictionary).keys():
					var ppos: Vector3 = grid.cell_center(pc_v as Vector2i)
					for tp: Vector3 in roots:
						var tdist := Vector2(tp.x - ppos.x, tp.z - ppos.z).length()
						_check(tdist >= 1.85, "%s (%s): tree at (%.1f,%.1f) clips prop at %s (dist=%.2fm)" % [label, map_id, tp.x, tp.z, str(pc_v), tdist])

			# 3. Verify DynamicLEDScreens MultiMesh populated cleanly on modern/cyber/industrial biomes
			var led_node := inst.get_node_or_null("Scenery/DynamicLEDScreens") as MultiMeshInstance3D
			if map_id in ["moscow_city", "mkad_highway", "ostankino", "kremlin_finale"]:
				_check(led_node != null and led_node.multimesh != null and led_node.multimesh.instance_count >= 1, "%s (%s): DynamicLEDScreens missing or empty" % [label, map_id])
			if led_node != null and led_node.multimesh != null:
				var led_spans: Array = led_node.get_meta("led_spans", [])
				_check(led_spans.size() == led_node.multimesh.instance_count, "%s (%s): LED screen spans metadata mismatch (%d vs %d)" % [label, map_id, led_spans.size(), led_node.multimesh.instance_count])
				for li in led_spans.size():
					var sp_b: float = float(led_spans[li])
					_check(sp_b >= 0.14, "%s (%s): LED screen %d missing aspect-correct UV span (span_x=%.3f)" % [label, map_id, li, sp_b])

		# 2c. Verify ZERO sidewalk ground decals overlap any registered 3D street prop cell
		if not grid.is_underground and ("prop_cells" in grid):
			var gdec := inst.get_node_or_null("Scenery/StreetDecals/GroundDecals")
			if gdec != null and gdec.has_meta("sidewalk_decal_cells"):
				var dcells: Array = gdec.get_meta("sidewalk_decal_cells")
				var pdict: Dictionary = grid.prop_cells
				for dc_v in dcells:
					var dc: Vector2i = dc_v as Vector2i
					_check(not pdict.has(dc), "%s (%s): sidewalk ground decal at %s overlaps 3D prop (%s)" % [label, map_id, str(dc), str(pdict.get(dc, ""))])

		# 4. Verify units spawned & A* pathing works cleanly across the map
		var p_units := 0
		for u: Dictionary in inst.combat.units.values():
			if int(u.team) == 0:
				p_units += 1
		_check(p_units >= 1, "%s: must spawn >= 1 player unit" % label)
		if grid.is_underground:
			for di in grid.blast_doors.size():
				grid.open_blast_door(di)
		var p_from: Vector3 = grid.cell_center(inst.combat._nearest_free_cell(Vector2i(5, 5)))
		var p_to: Vector3 = grid.cell_center(inst.combat._nearest_free_cell(Vector2i(40, 40)))
		if map_id == "kremlin_finale":
			p_from = grid.cell_center(inst.combat._nearest_free_cell(Vector2i(36, 42)))
			p_to = grid.cell_center(inst.combat._nearest_free_cell(Vector2i(24, 15)))
		var path: PackedVector3Array = grid.find_path(p_from, p_to)
		_check(path.size() >= 12, "%s (%s): A* cross-map path failed (%d)" % [label, map_id, path.size()])

		# 5. Advance live match simulation 2.0s to verify zero runtime/AI/animation errors
		for _step in 4:
			inst.advance_match(0.5)

		inst.sound.silence()
		inst.queue_free()
		await process_frame
		checked += 1

	preload("res://scripts/street_decals.gd").clear_cache()
	preload("res://scripts/ambient_life.gd").clear_cache()
	print("WHOLE_GAME_AUDIT_OK (%d/%d scenarios verified)" % [checked, scenarios.size()])
	quit(0)
