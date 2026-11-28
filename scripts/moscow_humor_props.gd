extends RefCounted

# Bespoke 3D visual-humor props and neon Moscow street gags placed strictly off road
# lanes & buildable lots so unit/harvester pathing is never blocked.

static var _font: SystemFont
static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}


static func clear_cache() -> void:
	_font = null
	_mats.clear()
	_meshes.clear()


static func _get_font() -> Font:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Segoe UI", "Arial", "DejaVu Sans", "Noto Sans"])
		_font.font_weight = 700
		_font.generate_mipmaps = true
		_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	return _font


static func _mat(col: Color, lit: bool = false, energy: float = 1.6) -> StandardMaterial3D:
	var key := col.to_html(false) + ("/e%.1f" % energy if lit else "/m")
	if _mats.has(key):
		return _mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.72 if not lit else 0.35
	if lit:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = energy
	_mats[key] = m
	return m


static func _box(parent: Node3D, pos: Vector3, sz: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, lit: bool = false, energy: float = 1.6) -> MeshInstance3D:
	var mkey := "box/%s/%.1f" % [col.to_html(false), energy if lit else 0.0]
	var mesh: BoxMesh = _meshes.get(mkey) as BoxMesh
	if mesh == null:
		mesh = BoxMesh.new()
		mesh.size = Vector3.ONE
		mesh.material = _mat(col, lit, energy)
		_meshes[mkey] = mesh
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = Transform3D(Basis.from_euler(rot) * Basis.from_scale(sz), pos)
	parent.add_child(mi)
	return mi


static func _cyl(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, h: float, col: Color, rot: Vector3 = Vector3.ZERO, lit: bool = false) -> MeshInstance3D:
	var mkey := "cyl/%.2f/%.2f/%s" % [top_r, bot_r, col.to_html(false)]
	var mesh: CylinderMesh = _meshes.get(mkey) as CylinderMesh
	if mesh == null:
		mesh = CylinderMesh.new()
		mesh.top_radius = top_r
		mesh.bottom_radius = bot_r
		mesh.height = 1.0
		mesh.radial_segments = 10
		mesh.rings = 0
		mesh.material = _mat(col, lit, 1.5)
		_meshes[mkey] = mesh
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = Transform3D(Basis.from_euler(rot) * Basis.from_scale(Vector3(1.0, h, 1.0)), pos)
	parent.add_child(mi)
	return mi


static func ensure_holder(parent: Node3D) -> Node3D:
	var holder := parent.get_node_or_null("MoscowHumorProps") as Node3D
	if holder == null:
		holder = Node3D.new()
		holder.name = "MoscowHumorProps"
		parent.add_child(holder)
	return holder


static func _tag_prop(node: Node3D, title: String, hp: float, heavy: bool) -> Node3D:
	node.set_meta("destructible_prop", true)
	node.set_meta("prop_title", title)
	node.set_meta("prop_hp", hp)
	node.set_meta("prop_heavy", heavy)
	return node


static func blast_props_near(scenery: Node3D, pos: Vector3, radius: float, amount: float) -> Array[Dictionary]:
	var destroyed: Array[Dictionary] = []
	if not is_instance_valid(scenery) or amount <= 0.0:
		return destroyed
	var candidates: Array[Node] = []
	var holder := scenery.get_node_or_null("MoscowHumorProps")
	if holder != null:
		candidates.append_array(holder.get_children())
	for dc: Node in scenery.get_children():
		if dc != holder and dc.get_meta("destructible_prop", false):
			candidates.append(dc)
	for child: Node in candidates:
		if not (child is Node3D) or not child.get_meta("destructible_prop", false):
			continue
		var prop := child as Node3D
		var ppos := prop.position
		var dist := Vector2(pos.x - ppos.x, pos.z - ppos.z).length()
		if dist <= radius:
			var hp := float(prop.get_meta("prop_hp", 45.0)) - amount * clampf(1.0 - dist / maxf(0.1, radius) * 0.45, 0.45, 1.0)
			if hp <= 0.0:
				prop.set_meta("destructible_prop", false)
				destroyed.append({
					"pos": ppos,
					"title": str(prop.get_meta("prop_title", "ОБЪЕКТ")),
					"heavy": bool(prop.get_meta("prop_heavy", false))
				})
				prop.queue_free()
			else:
				prop.set_meta("prop_hp", hp)
	return destroyed


static func _make_sign(
	parent: Node3D, pos: Vector3, yaw: float, txt: String,
	bg_col: Color, border_col: Color, text_col: Color,
	board_w: float, board_h: float, font_px: int,
	stilts_h: float = 0.0
) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	var steel := Color("#30383c")
	var base_y := stilts_h + board_h * 0.5
	if stilts_h > 0.05:
		for sx: float in [-board_w * 0.34, board_w * 0.34]:
			_box(root, Vector3(sx, stilts_h * 0.52, -0.02), Vector3(0.08, stilts_h + 0.06, 0.08), steel)
	_box(root, Vector3(0.0, base_y, 0.0), Vector3(board_w + 0.12, board_h + 0.12, 0.06), border_col, Vector3.ZERO, true, 1.10)
	_box(root, Vector3(0.0, base_y, 0.025), Vector3(board_w, board_h, 0.05), bg_col)
	var render_px: int = maxi(font_px, 96)
	var lines: PackedStringArray = txt.split("\n")
	var max_line_w: float = 1.0
	var line_h: float = 1.0
	for line: String in lines:
		var lsz: Vector2 = _get_font().get_string_size(line, HORIZONTAL_ALIGNMENT_CENTER, -1, render_px)
		var lw: float = lsz.x if lsz.x >= 1.0 else float(line.length()) * float(render_px) * 0.62
		max_line_w = maxf(max_line_w, lw + 36.0)
		line_h = maxf(line_h, maxf(lsz.y, float(render_px) * 1.12))
	var total_h: float = line_h * float(lines.size()) + float(maxi(0, lines.size() - 1)) * 6.0
	var fit_px: float = minf((board_w * 0.83) / maxf(1.0, max_line_w), (board_h * 0.82) / maxf(1.0, total_h))
	var lbl := Label3D.new()
	lbl.text = txt
	lbl.font = _get_font()
	lbl.font_size = render_px
	lbl.pixel_size = clampf(fit_px, 0.0008, 0.018)
	lbl.modulate = text_col
	lbl.outline_size = 0
	lbl.line_spacing = 6.0
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.shaded = false
	lbl.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	lbl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	lbl.double_sided = false
	lbl.render_priority = 1
	lbl.position = Vector3(0.0, base_y, 0.072)
	root.add_child(lbl)
	parent.add_child(root)
	_clear_sign_sightline(parent, root, board_w)
	return _tag_prop(root, "ЩИТ «%s»" % txt.replace("\n", " "), 45.0, false)


static func _clear_sign_sightline(parent: Node3D, root: Node3D, board_w: float) -> void:
	var sign_pos: Vector3 = root.position
	var cur: Node = parent
	var veg: Node = null
	while cur != null:
		veg = cur.get_node_or_null("VegetationPlots")
		if veg != null:
			break
		if cur is Node3D:
			sign_pos = (cur as Node3D).transform * sign_pos
		cur = cur.get_parent()
	if veg != null and veg.has_method("clear_trees_near"):
		var cam_dir := Vector3(0.5812, 0.0, 0.8137)
		veg.clear_trees_near(sign_pos, maxf(2.9, board_w * 0.5 + 1.85), cam_dir * 2.2, maxf(2.4, board_w * 0.5 + 1.35))


static func _make_cone(parent: Node3D, pos: Vector3) -> void:
	_box(parent, pos + Vector3(0.0, 0.025, 0.0), Vector3(0.28, 0.05, 0.28), Color("#26292c"))
	_cyl(parent, pos + Vector3(0.0, 0.22, 0.0), 0.035, 0.11, 0.36, Color("#ff5b1f"))
	_cyl(parent, pos + Vector3(0.0, 0.23, 0.0), 0.072, 0.095, 0.10, Color("#f7f4eb"), Vector3.ZERO, true)


static func _make_courier_bag(parent: Node3D, pos: Vector3, yaw: float, yellow: bool = true) -> void:
	var bag := Node3D.new()
	bag.position = pos
	bag.rotation.y = yaw
	var body_col := Color("#f5c618") if yellow else Color("#e64588")
	_box(bag, Vector3(0.0, 0.23, 0.0), Vector3(0.42, 0.44, 0.40), body_col)
	_box(bag, Vector3(0.0, 0.44, 0.0), Vector3(0.44, 0.05, 0.42), body_col.lightened(0.12))
	_box(bag, Vector3(0.0, 0.25, 0.0), Vector3(0.435, 0.06, 0.415), Color("#f2f6fa"), Vector3.ZERO, true, 1.0)
	for sx: float in [-0.12, 0.12]:
		_box(bag, Vector3(sx, 0.24, -0.21), Vector3(0.055, 0.38, 0.03), Color("#1f2326"))
	parent.add_child(bag)


static func _make_scooter_pileup(parent: Node3D, pos: Vector3) -> void:
	var pile := Node3D.new()
	pile.position = pos
	var brands := [Color("#9a3cf5"), Color("#f5c818"), Color("#27dec6")]
	var offsets := [
		[Vector3(-0.18, 0.06, -0.10), Vector3(0.12, 0.45, 1.38)],
		[Vector3(0.15, 0.13, 0.12), Vector3(-0.22, 2.35, -1.22)],
		[Vector3(0.02, 0.21, -0.04), Vector3(0.32, -1.10, 1.05)],
	]
	for i in 3:
		var sc := Node3D.new()
		sc.position = offsets[i][0]
		sc.rotation = offsets[i][1]
		var col: Color = brands[i]
		_box(sc, Vector3(0.0, 0.06, 0.0), Vector3(0.17, 0.05, 0.72), col)
		_box(sc, Vector3(0.0, 0.36, 0.30), Vector3(0.045, 0.62, 0.045), col, Vector3(-0.16, 0.0, 0.0))
		_box(sc, Vector3(0.0, 0.65, 0.25), Vector3(0.36, 0.045, 0.045), Color("#2a3033"))
		_box(sc, Vector3(0.0, 0.04, 0.32), Vector3(0.05, 0.12, 0.12), Color("#1d2022"))
		_box(sc, Vector3(0.0, 0.04, -0.32), Vector3(0.05, 0.12, 0.12), Color("#1d2022"))
		pile.add_child(sc)
	_make_courier_bag(pile, Vector3(0.54, 0.0, 0.26), 0.55, true)
	parent.add_child(pile)
	_tag_prop(pile, "КУЧА САМОКАТОВ", 40.0, false)


static func _make_shawarma_kiosk(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var stall := Node3D.new()
	stall.position = pos
	stall.rotation.y = yaw
	var cream := Color("#efe2c3")
	var red := Color("#d93226")
	var gold := Color("#f5c227")
	_box(stall, Vector3(0.0, 0.86, 0.0), Vector3(1.56, 1.72, 1.14), cream)
	_box(stall, Vector3(0.0, 0.20, 0.0), Vector3(1.62, 0.40, 1.20), Color("#4b5559"))
	# Serving window + golden vertical shawarma meat spit inside
	_box(stall, Vector3(0.0, 1.02, 0.58), Vector3(1.16, 0.56, 0.04), Color("#231914"))
	_box(stall, Vector3(0.0, 0.72, 0.64), Vector3(1.24, 0.07, 0.22), Color("#a8b0b3"))
	_cyl(stall, Vector3(0.0, 1.04, 0.52), 0.13, 0.07, 0.36, Color("#c4712b"), Vector3.ZERO, true)
	_box(stall, Vector3(0.0, 1.02, 0.44), Vector3(1.10, 0.50, 0.04), Color("#ffbf5e"), Vector3.ZERO, true, 1.55)
	# Striped red & gold awning
	for i in 5:
		var ax := -0.62 + float(i) * 0.31
		_box(stall, Vector3(ax, 1.46, 0.72), Vector3(0.30, 0.08, 0.44), red if i % 2 == 0 else gold, Vector3(0.32, 0.0, 0.0))
	# Glowing kiosk header sign
	parent.add_child(stall)
	_make_sign(stall, Vector3(0.0, 1.72, 0.58), 0.0, "ШАУРМА 24/7", Color("#7a1410"), gold, gold, 1.92, 0.54, 48, 0.0)
	_tag_prop(stall, "ЛАРЁК ШАУРМЫ", 85.0, true)


static func _make_roadwork_diorama(parent: Node3D, pos: Vector3) -> void:
	var rw := Node3D.new()
	rw.position = pos
	# Green & white municipal Moscow roadwork barrier
	var green := Color("#238c4e")
	var white := Color("#f2f0e6")
	for sx: float in [-0.62, 0.62]:
		_box(rw, Vector3(sx, 0.46, 0.0), Vector3(0.07, 0.92, 0.07), Color("#374044"))
	for k in 4:
		var bx := -0.45 + float(k) * 0.30
		_box(rw, Vector3(bx, 0.68, 0.0), Vector3(0.30, 0.26, 0.05), green if k % 2 == 0 else white)
	# Wooden pallet stacked with fresh grey granite tiles
	_box(rw, Vector3(0.15, 0.06, 0.62), Vector3(0.76, 0.10, 0.68), Color("#9c7244"))
	_box(rw, Vector3(0.15, 0.20, 0.62), Vector3(0.64, 0.18, 0.56), Color("#8f959b"))
	for cz: Vector3 in [Vector3(-0.82, 0.0, 0.32), Vector3(0.84, 0.0, 0.30), Vector3(-0.56, 0.0, 0.95), Vector3(0.72, 0.0, 0.92)]:
		_make_cone(rw, cz)
	parent.add_child(rw)
	_make_sign(rw, Vector3(0.0, 0.0, -0.35), 0.58, "РЕМОНТ\nПЛИТКИ", Color("#1b262c"), Color("#ff9829"), Color("#ffe699"), 1.95, 0.78, 48, 0.95)
	_tag_prop(rw, "РЕМОНТ ПЛИТКИ", 70.0, true)


static func populate(parent: Node3D, grid: Node) -> void:
	var old := parent.get_node_or_null("MoscowHumorProps")
	if old != null:
		parent.remove_child(old)
		old.queue_free()
	var holder := Node3D.new()
	holder.name = "MoscowHumorProps"
	parent.add_child(holder)

	# Metro 0 (visible in starting camera frame!): sign + 3-scooter pileup + Shawarma 24/7 kiosk
	var stop0: Dictionary = grid.TRANSIT_STOPS[0]
	var shelter0: Vector3 = grid.cell_center(stop0.shelter)
	var taxi0: Vector3 = grid.cell_center(stop0.taxi)
	_make_sign(holder, shelter0 + Vector3(-0.65, 1.82, -0.15), 0.62, "САМОКАТЫ\nНЕ БРОСАТЬ!", Color("#123c73"), Color("#63c5ff"), Color("#ffffff"), 2.45, 0.80, 48, 0.0)
	_make_scooter_pileup(holder, shelter0 + Vector3(-0.78, 0.0, 0.58))
	_make_shawarma_kiosk(holder, taxi0 + Vector3(0.45, 0.0, -1.45), 0.62)

	# Metro 2 (South bank near enemy side): second Shawarma kiosk + shelter sign
	var stop2: Dictionary = grid.TRANSIT_STOPS[2]
	var shelter2: Vector3 = grid.cell_center(stop2.shelter)
	var station2: Vector3 = grid.cell_center(stop2.station)
	_make_sign(holder, shelter2 + Vector3(0.0, 1.58, 0.10), 0.62, "ПАРКОВКА\nЗАПРЕЩЕНА", Color("#731616"), Color("#ff7052"), Color("#ffffff"), 2.35, 0.80, 48, 0.0)
	_make_shawarma_kiosk(holder, station2 + Vector3(0.25, 0.0, 1.35), 0.45)

	# Roadwork "РЕМОНТ ПЛИТКИ" diorama on the open sunlit sidewalk triangle across the intersection
	var rw_cell := Vector2i(12, 11)
	for cand: Vector2i in [Vector2i(12, 11), Vector2i(13, 11), Vector2i(12, 12)]:
		if int(grid.kind_at(cand)) == grid.Tile.ASH:
			rw_cell = cand
			break
	_make_roadwork_diorama(holder, grid.cell_center(rw_cell))

	# Bridge 0 repair joke sign on north embankment (off bridge lanes)
	var bx0: float = float(grid.plan.BRIDGES[0])
	var bank0_z: float = float(grid.plan.bank_z(bx0, -1))
	var br_pos := Vector3((bx0 - 24.0) * 2.0 + 3.4, 0.0, (bank0_z - 24.0) * 2.0 - 2.4)
	_make_sign(holder, br_pos, 0.62, "РЕМОНТ\nДО ВТОРНИКА", Color("#261b14"), Color("#ffa22e"), Color("#ffe6a3"), 2.45, 0.82, 48, 1.10)
	_make_cone(holder, br_pos + Vector3(-0.85, 0.0, 0.55))
	_make_cone(holder, br_pos + Vector3(0.85, 0.0, 0.55))

	# Mid-map Moscow satire billboards near GUM & Boulevards
	_make_sign(holder, grid.cell_center(Vector2i(26, 13)) + Vector3(0.0, 0.0, -0.35), 0.62, "ИПОТЕКА 30%\nНАВСЕГДА", Color("#221712"), Color("#ff9c38"), Color("#fff0cc"), 2.85, 0.96, 48, 1.45)
	_make_sign(holder, grid.cell_center(Vector2i(35, 11)), 0.62, "САМОКАТ\nВ КРЕДИТ 0%", Color("#0d1e33"), Color("#3baaff"), Color("#d6f2ff"), 2.75, 0.96, 48, 1.45)
