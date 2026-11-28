extends SceneTree

func _init() -> void:
	var grid: Node = preload("res://scripts/district_grid.gd").new()
	root.add_child(grid)
	grid.setup()
	var deck: RefCounted = preload("res://scripts/zaryadye_deck.gd").new(grid)
	var spine: PackedVector3Array = deck.spine
	var ok := true
	if spine.size() < 80:
		print("FAIL spine size ", spine.size())
		ok = false
	for p: Vector3 in spine:
		if not p.is_finite():
			ok = false
	if spine[0].y > 0.06 or spine[spine.size() - 1].y > 0.06:
		print("FAIL ends not grounded")
		ok = false
	var apex: Vector3 = spine[44]
	var cx: float = (apex.x + 48.0) * 0.5
	var cz: float = (apex.z + 48.0) * 0.5
	var kind: int = grid.kind_at(Vector2i(int(cx), int(cz)))
	print("apex cell ", cx, ",", cz, " kind=", kind, " water=", grid.Tile.WATER)
	if kind != grid.Tile.WATER:
		ok = false
	var min_cx: float = 999.0
	for p: Vector3 in spine:
		min_cx = minf(min_cx, (p.x + 48.0) * 0.5)
	print("min cell x ", min_cx)
	if min_cx < 30.8 or cx < 33.0:
		ok = false
	var holder := Node3D.new()
	root.add_child(holder)
	deck.add_to(holder)
	var mi: MeshInstance3D = holder.get_child(0)
	print("surfaces ", mi.mesh.get_surface_count())
	if mi.mesh.get_surface_count() != 3:
		ok = false
	for s in mi.mesh.get_surface_count():
		var arr: Array = mi.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		print("surface ", s, " verts ", verts.size())
		if verts.size() <= 0:
			ok = false
		for v: Vector3 in verts:
			if not v.is_finite():
				ok = false
				break
	var atlas: Variant = preload("res://scripts/moscow_ground.gd")._build_map(grid)
	if atlas == null:
		print("FAIL atlas")
		ok = false
	print("SMOKE_ZARYADYE_OK" if ok else "SMOKE_ZARYADYE_FAIL")
	quit(0 if ok else 1)
