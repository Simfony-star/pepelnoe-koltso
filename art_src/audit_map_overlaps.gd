extends SceneTree

const MAPS := [
	"center", "patriki", "arbat", "metro_komsomolskaya", "metro_mayakovskaya",
	"moscow_city", "zil_factory", "mkad_highway", "vdnh_park", "ostankino",
	"msu_hills", "metro_d6", "metro_gost74", "kremlin_finale"
]

const SKIP_EXACT := {
	"District_ground": true,
	"District_asphalt": true,
	"District_lamp_pool": true,
	"District_ore_halo": true,
	"District_paint": true,
	"District_disk": true,
	"District_lamp": true,
	"District_city_lamp": true,
	"District_slab": true,
	"District_glass": true,
	"District_gable": true,
	"District_mansard": true,
	"District_turret_cap": true,
	"StreetDecals": true,
	"MoskvaWater": true,
	"PondWater": true,
	"Water": true,
	"MetroFloor": true,
	"MetroCeiling": true,
	"RknMonolithFX": true,
	"District_city_bagration_bridge": true,
	"District_ostankino_pond_bridge": true,
	"LeafLitter": true,
	"RoadsideWeeds": true,
	"Wildflowers": true,
	"DynamicLEDScreens": true
}

const SKIP_PREFIXES := [
	"Weed", "Grass", "Flower", "Pigeon", "Searchlight", "Bird",
	"Car", "Traffic", "Train", "MetroTrain", "Crowd", "Lamp"
]

const TREE_TOKENS := ["tree", "canopy", "trunk", "birch", "maple", "oak", "pine", "linden", "spruce", "poplar", "bush", "bark", "canopies"]


func _init() -> void:
	call_deferred("_run")


func _should_skip_node(name_s: String) -> bool:
	if SKIP_EXACT.has(name_s):
		return true
	for pref: String in SKIP_PREFIXES:
		if name_s.begins_with(pref):
			return true
	return false


func _is_tree_name(name_s: String) -> bool:
	var low := name_s.to_lower()
	for tok: String in TREE_TOKENS:
		if low.contains(tok):
			return true
	return false


func _world_aabb(local_aabb: AABB, xf: Transform3D) -> AABB:
	var p := local_aabb.position
	var s := local_aabb.size
	var corners := [
		Vector3(p.x, p.y, p.z),
		Vector3(p.x + s.x, p.y, p.z),
		Vector3(p.x, p.y + s.y, p.z),
		Vector3(p.x, p.y, p.z + s.z),
		Vector3(p.x + s.x, p.y + s.y, p.z),
		Vector3(p.x + s.x, p.y, p.z + s.z),
		Vector3(p.x, p.y + s.y, p.z + s.z),
		Vector3(p.x + s.x, p.y + s.y, p.z + s.z)
	]
	var mn := xf * (corners[0] as Vector3)
	var mx := mn
	for i in range(1, 8):
		var wc: Vector3 = xf * (corners[i] as Vector3)
		mn = Vector3(minf(mn.x, wc.x), minf(mn.y, wc.y), minf(mn.z, wc.z))
		mx = Vector3(maxf(mx.x, wc.x), maxf(mx.y, wc.y), maxf(mx.z, wc.z))
	return AABB(mn, mx - mn)


func _check_aabb(grid: Node, node_name: String, wb: AABB, findings: Dictionary) -> void:
	var mn := wb.position
	var mx := wb.position + wb.size
	if mx.y <= 0.18 or mn.y >= 2.2:
		return
	if maxf(wb.size.x, wb.size.z) < 0.35 and mx.y < 0.55:
		return
	var half: float = float(grid.HALF_WORLD)
	if mx.x <= -half or mn.x >= half or mx.z <= -half or mn.z >= half:
		return

	var x0 := mn.x + 0.12
	var x1 := mx.x - 0.12
	var z0 := mn.z + 0.12
	var z1 := mx.z - 0.12
	if x1 <= x0 or z1 <= z0:
		return

	var step: float = float(grid.STEP)
	var cells: int = int(grid.CELLS)
	var cx0 := clampi(floori((x0 + half) / step), 0, cells - 1)
	var cx1 := clampi(floori((x1 + half) / step), 0, cells - 1)
	var cz0 := clampi(floori((z0 + half) / step), 0, cells - 1)
	var cz1 := clampi(floori((z1 + half) / step), 0, cells - 1)

	var is_tree := _is_tree_name(node_name)

	var road_cnt := 0
	var road_depth := 0.0
	var road_cell := Vector2i(-1, -1)
	var water_cnt := 0
	var water_depth := 0.0
	var water_cell := Vector2i(-1, -1)
	var rubble_cnt := 0
	var rubble_depth := 0.0
	var rubble_cell := Vector2i(-1, -1)

	for cz in range(cz0, cz1 + 1):
		for cx in range(cx0, cx1 + 1):
			var c := Vector2i(cx, cz)
			var k: int = int(grid.kind_at(c))
			var tx0 := cx * step - half
			var tx1 := tx0 + step
			var tz0 := cz * step - half
			var tz1 := tz0 + step
			var ox := minf(x1, tx1) - maxf(x0, tx0)
			var oz := minf(z1, tz1) - maxf(z0, tz0)
			var depth := minf(ox, oz)
			if depth < 0.18:
				continue
			if k == 1: # Tile.ROAD
				if grid.bridge_at(c):
					continue
				road_cnt += 1
				if depth > road_depth:
					road_depth = depth
					road_cell = c
			elif k == 5: # Tile.WATER
				water_cnt += 1
				if depth > water_depth:
					water_depth = depth
					water_cell = c
			elif k == 2 and is_tree: # Tile.RUBBLE
				rubble_cnt += 1
				if depth > rubble_depth:
					rubble_depth = depth
					rubble_cell = c

	var ctr := (mn + mx) * 0.5
	if road_cnt > 0:
		_add_finding(findings, node_name, "ROAD", ctr, road_cell, wb.size, road_depth, road_cnt)
	if water_cnt > 0:
		_add_finding(findings, node_name, "WATER", ctr, water_cell, wb.size, water_depth, water_cnt)
	if rubble_cnt > 0:
		_add_finding(findings, node_name, "TREE_IN_RUBBLE", ctr, rubble_cell, wb.size, rubble_depth, rubble_cnt)


func _add_finding(findings: Dictionary, node_name: String, issue_type: String, ctr: Vector3, cell: Vector2i, sz: Vector3, depth: float, cell_cnt: int) -> void:
	var key := "%s|%s" % [node_name, issue_type]
	if not findings.has(key):
		findings[key] = []
	(findings[key] as Array).append({
		"ctr": Vector2(ctr.x, ctr.z),
		"cell": cell,
		"sz": sz,
		"depth": depth,
		"cnt": cell_cnt
	})


func _run() -> void:
	Engine.set_meta("audit_xforms", true)
	var grid_script := preload("res://scripts/district_grid.gd")
	var art_script := preload("res://scripts/district_art.gd")
	for map_id: String in MAPS:
		print("=== MAP: %s ===" % map_id)
		var grid := grid_script.new()
		root.add_child(grid)
		grid.setup(map_id)
		var scenery := Node3D.new()
		root.add_child(scenery)
		art_script.populate(scenery, grid)

		for lname: String in grid.landmark_plots:
			var r: Rect2i = grid.landmark_plots[lname]
			if r.position.x < 0 or r.position.y < 0 or r.end.x > grid.CELLS or r.end.y > grid.CELLS:
				print("  [GRID] landmark %s out of bounds: %s" % [lname, str(r)])
			for ri in grid.ruins.size():
				var rr: Rect2i = grid.ruins[ri]
				if r.intersects(rr):
					print("  [GRID] landmark %s intersects ruin #%d %s" % [lname, ri, str(rr)])

		var findings: Dictionary = {}
		var queue: Array[Node] = [scenery]
		while not queue.is_empty():
			var cur: Node = queue.pop_back()
			if _should_skip_node(str(cur.name)):
				continue
			if cur is MultiMeshInstance3D:
				var mmi := cur as MultiMeshInstance3D
				var mm := mmi.multimesh
				if mm != null and mm.mesh != null and mmi.has_meta("audit_xforms"):
					var laabb := mm.mesh.get_aabb()
					var gxf := mmi.global_transform
					var xforms: Array = mmi.get_meta("audit_xforms")
					for x_v in xforms:
						var ixf: Transform3D = x_v
						if ixf.basis.get_scale().length_squared() < 1e-6:
							continue
						var wb := _world_aabb(laabb, gxf * ixf)
						_check_aabb(grid, str(mmi.name), wb, findings)
			elif cur is MeshInstance3D:
				var mi := cur as MeshInstance3D
				if mi.mesh != null:
					var wb := _world_aabb(mi.mesh.get_aabb(), mi.global_transform)
					var label := str(mi.name)
					if mi.get_parent() != null and mi.get_parent() != scenery:
						label = "%s/%s" % [str(mi.get_parent().name), label]
					_check_aabb(grid, label, wb, findings)
			for ch in cur.get_children():
				queue.append(ch)

		if findings.is_empty():
			print("  CLEAN (no overlaps)")
		else:
			var keys := findings.keys()
			keys.sort()
			for key: String in keys:
				var arr: Array = findings[key]
				arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.depth) > float(b.depth))
				var top := mini(arr.size(), 8)
				print("  [%s] total=%d" % [key, arr.size()])
				for i in top:
					var it: Dictionary = arr[i]
					var c: Vector2 = it.ctr
					var sz: Vector3 = it.sz
					print("    #%d ctr=(%.2f,%.2f) cell=%s size=(%.2f,%.2f,%.2f) depth=%.2fm cells=%d" % [
						i + 1, c.x, c.y, str(it.cell), sz.x, sz.y, sz.z, float(it.depth), int(it.cnt)
					])

		scenery.free()
		grid.free()
	print("AUDIT_COMPLETE")
	quit(0)
