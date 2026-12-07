extends RefCounted

# Bespoke 3D Moscow Map for Mission Z1 ("Дедлайн на Патриках"):
# Patriarch's Ponds (Патриаршие пруды), Malaya & Bolshaya Bronnaya, Spiridonovka,
# 5G Telecom Pavilion + Order Jammer Van, Krylov Monument, upscale verandas,
# chamfered granite pond embankment with swan boats, Annushka tram rails, and Planter Barricades.

const DistrictArt := preload("res://scripts/district_art.gd")
const HumorProps := preload("res://scripts/moscow_humor_props.gd")
const GroundShader := preload("res://scripts/moscow_paving.gdshader")
const FlowShader := preload("res://scripts/moskva_water.gdshader")
const Grain := preload("res://scripts/district_grain.tres")
const Weather := preload("res://scripts/district_weather.gd")
const ContactAO := preload("res://scripts/contact_ao.gdshader")

const TILE_ASH := 0
const TILE_ROAD := 1
const TILE_RUBBLE := 2
const TILE_CRATER := 3
const TILE_LITHIUM := 4
const TILE_WATER := 5

static var patriki_atlas: ImageTexture


static func build_grid(grid: Node) -> void:
	var cells: int = grid.CELLS
	grid._tiles.fill(TILE_ASH)
	grid.park_rect = Rect2i(14, 15, 20, 18)

	# 1. Avenues framing Patriarch's Ponds edge-to-edge + clean base driveways + pond promenade
	_fill_rect(grid, Rect2i(0, 11, 48, 3), TILE_ROAD)   # North: Malaya Bronnaya / Ermolaevsky
	_fill_rect(grid, Rect2i(0, 33, 48, 3), TILE_ROAD)   # South: Bolshaya Bronnaya
	_fill_rect(grid, Rect2i(10, 0, 3, 48), TILE_ROAD)   # West: Spiridonovka
	_fill_rect(grid, Rect2i(34, 0, 3, 48), TILE_ROAD)   # East: Maly Kozikhinsky

	# Base driveway (NW player base only; SE corner is a lived-in Patriki courtyard + Order outpost)
	_fill_rect(grid, Rect2i(6, 9, 2, 3), TILE_ROAD)

	# Pond promenade walks (hugging the pond tightly so the outer park ring stays green lawn)
	_fill_rect(grid, Rect2i(16, 17, 16, 2), TILE_ROAD)
	_fill_rect(grid, Rect2i(16, 29, 16, 2), TILE_ROAD)
	_fill_rect(grid, Rect2i(16, 19, 2, 10), TILE_ROAD)
	_fill_rect(grid, Rect2i(30, 19, 2, 10), TILE_ROAD)

	# 2. Central Patriarch's Pond (keep corners as TILE_WATER so embankments match walkability)
	_fill_rect(grid, Rect2i(18, 19, 12, 10), TILE_WATER)

	# 3. Three bespoke Landmark Plots
	grid.landmark_plots = {
		"pavilion": Rect2i(27, 16, 3, 2),
		"krylov": Rect2i(15, 29, 2, 2),
		"cafe_row": Rect2i(15, 8, 4, 2)
	}
	for plot: Rect2i in grid.landmark_plots.values():
		_fill_rect(grid, plot, TILE_RUBBLE)

	# 4. Two Guarded Strategic 5G Towers (cleanly on sidewalk/terrace pads, never on asphalt lanes!)
	grid.metro_cells.assign([Vector2i(28, 15), Vector2i(38, 19)])
	for mc: Vector2i in grid.metro_cells:
		grid._tiles[mc.y * cells + mc.x] = TILE_RUBBLE
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var nc := mc + Vector2i(dx, dz)
				if grid.is_inside(nc) and grid.kind_at(nc) in [TILE_CRATER, TILE_LITHIUM]:
					grid._tiles[nc.y * cells + nc.x] = TILE_ASH

	# 5. Eight Balanced Lithium Battery Depots (placed well outside starting base across avenues)
	var ores := [
		Vector2i(15, 6), Vector2i(6, 20),
		Vector2i(22, 8), Vector2i(7, 30), Vector2i(39, 22), Vector2i(23, 38),
		Vector2i(39, 42), Vector2i(44, 30)
	]
	for center: Vector2i in ores:
		_ore_field(grid, center)

	# 6. Three Destructible Planter Barricades (ruins 0..2, close & tactical for Harvester demo)
	for b_rect: Rect2i in [Rect2i(13, 18, 2, 2), Rect2i(32, 24, 2, 2), Rect2i(21, 31, 2, 2)]:
		grid.ruins.append(b_rect)
		_fill_rect(grid, b_rect, TILE_RUBBLE)

	# 7. Historic Patriki Townhouse Blocks (including SE courtyard enclave framing Jammer #3)
	var hand_blocks := [
		Rect2i(2, 15, 3, 2), Rect2i(6, 15, 3, 3), Rect2i(2, 19, 3, 3),
		Rect2i(2, 25, 3, 3), Rect2i(6, 27, 3, 2), Rect2i(2, 37, 4, 2),
		Rect2i(7, 38, 3, 3), Rect2i(14, 2, 4, 3), Rect2i(20, 2, 3, 3),
		Rect2i(26, 2, 4, 3), Rect2i(31, 2, 2, 2), Rect2i(38, 2, 4, 3),
		Rect2i(39, 6, 3, 3), Rect2i(43, 6, 3, 3), Rect2i(39, 15, 3, 3),
		Rect2i(43, 15, 3, 3), Rect2i(43, 20, 3, 3), Rect2i(39, 26, 3, 3),
		Rect2i(43, 26, 3, 3), Rect2i(14, 37, 4, 3), Rect2i(20, 41, 4, 3),
		Rect2i(26, 41, 4, 3), Rect2i(14, 42, 4, 3), Rect2i(3, 41, 3, 3),
		Rect2i(31, 37, 2, 3), Rect2i(43, 36, 4, 3), Rect2i(44, 40, 3, 2),
		Rect2i(37, 44, 5, 3)
	]
	for site: Rect2i in hand_blocks:
		_try_place_townhouse(grid, site)

	grid.corridor_waypoints.assign([Vector2i(11, 23), Vector2i(23, 12), Vector2i(35, 23)])
	grid.crate_spots.assign([
		Vector2i(16, 16), Vector2i(31, 16), Vector2i(17, 30),
		Vector2i(31, 30), Vector2i(23, 14), Vector2i(23, 32)
	])


static func _fill_rect(grid: Node, rect: Rect2i, kind: int) -> void:
	for z in range(maxi(0, rect.position.y), mini(grid.CELLS, rect.end.y)):
		for x in range(maxi(0, rect.position.x), mini(grid.CELLS, rect.end.x)):
			grid._tiles[z * grid.CELLS + x] = kind


static func _ore_field(grid: Node, preferred: Vector2i) -> void:
	var shape := [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i(-1, 1)]
	for offset: Vector2i in shape:
		var c := preferred + offset
		if grid.is_inside(c) and grid.kind_at(c) == TILE_ASH:
			grid._tiles[c.y * grid.CELLS + c.x] = TILE_LITHIUM


static func _try_place_townhouse(grid: Node, rect: Rect2i) -> void:
	if rect.intersects(Rect2i(0, 0, 10, 10)) or rect.intersects(Rect2i(43, 43, 3, 3)):
		return
	if rect.intersects(grid.park_rect):
		return
	# Keep Z1 SE Jammer #3 (39,38) + its patrol approach (37..42, 37..40) clear
	if rect.intersects(Rect2i(38, 37, 4, 4)):
		return
	for z in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := Vector2i(x, z)
			if not grid.is_inside(c) or grid.kind_at(c) != TILE_ASH:
				return
	for other: Rect2i in grid.ruins:
		if other.grow(1).intersects(rect):
			return
	grid.ruins.append(rect)
	_fill_rect(grid, rect, TILE_RUBBLE)


static func _world(p: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(p.x * 2.0 - 48.0, height, p.y * 2.0 - 48.0)


static func _build_atlas(grid: Node) -> ImageTexture:
	var res := 2048 if OS.has_feature("web") else 4096
	var s := PackedStringArray(['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 48 48">' % [res, res]])
	s.append('<rect x="0" y="0" width="48" height="48" fill="#afa698"/>')
	s.append('<rect x="0" y="0" width="20" height="14" fill="#a2998c"/>')

	# SE lived-in courtyard cobblestone & green garden square
	s.append('<rect x="37" y="36" width="10" height="11" rx="0.8" fill="#9c9385"/>')
	s.append('<rect x="37.4" y="36.4" width="5.8" height="6.8" rx="0.6" fill="#4f6c32"/>')
	s.append('<circle cx="40.0" cy="39.0" r="2.35" fill="#bfb5a6" stroke="#857c70" stroke-width="0.14"/>')
	s.append('<rect x="39.1" y="35.0" width="1.8" height="2.6" fill="#989085"/>')

	# Lush Patriki park belt + dappled meadow
	s.append('<rect x="14" y="15" width="20" height="18" rx="1.2" fill="#426328"/>')
	var prng := RandomNumberGenerator.new()
	prng.seed = 1935
	for i in 56:
		var cx := prng.randf_range(14.5, 33.5)
		var cy := prng.randf_range(15.5, 32.5)
		if cx > 15.8 and cx < 32.2 and cy > 16.8 and cy < 31.2:
			continue
		s.append('<circle cx="%.2f" cy="%.2f" r="%.2f" fill="%s" fill-opacity="0.82"/>' % [
			cx, cy, prng.randf_range(0.55, 1.25), "#50732e" if i % 2 == 0 else "#345020"
		])

	# Clean limestone pond promenade + warm sandstone decorative trim & park autumn leaf flecks
	s.append('<polygon points="16.0,18.2 17.2,17.0 30.8,17.0 32.0,18.2 32.0,29.8 30.8,31.0 17.2,31.0 16.0,29.8" fill="#bab1a2" stroke="#b99672" stroke-width="0.22"/>')
	s.append('<polygon points="17.1,19.1 18.1,18.1 29.9,18.1 30.9,19.1 30.9,28.9 29.9,29.9 18.1,29.9 17.1,28.9" fill="#c6bdb0" stroke="#9e7f62" stroke-width="0.12"/>')
	for lc in 28:
		var lx := prng.randf_range(14.5, 33.5)
		var ly := prng.randf_range(15.5, 32.5)
		if lx > 16.1 and lx < 31.9 and ly > 17.1 and ly < 30.9:
			continue
		s.append('<circle cx="%.2f" cy="%.2f" r="0.14" fill="%s" fill-opacity="0.88"/>' % [lx, ly, "#d99429" if lc % 2 == 0 else "#b85526"])

	# Slab pad at NW starting base only
	s.append('<rect x="0.0" y="0.0" width="9" height="9" fill="#a6a39c"/>')
	for j in 9:
		s.append('<rect x="%.2f" y="0.0" width="0.03" height="9" fill="#767674"/>' % float(j))
		s.append('<rect x="0.0" y="%.2f" width="9" height="0.03" fill="#767674"/>' % float(j))

	# Foundation AO under landmarks & ruins
	for plot: Rect2i in grid.landmark_plots.values():
		s.append('<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" fill="#524f4c" fill-opacity="0.72"/>' % [
			plot.position.x - 0.16, plot.position.y - 0.16, plot.size.x + 0.32, plot.size.y + 0.32
		])
	for plot: Rect2i in grid.ruins:
		s.append('<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" fill="#524f4c" fill-opacity="0.68"/>' % [
			plot.position.x - 0.22, plot.position.y - 0.22, plot.size.x + 0.44, plot.size.y + 0.44
		])
		s.append('<rect x="%.2f" y="%.2f" width="%.2f" height="%.2f" fill="#989186"/>' % [
			plot.position.x - 0.10, plot.position.y - 0.10, plot.size.x + 0.20, plot.size.y + 0.20
		])

	# Paved telecom pads under 5G towers
	for mc: Vector2i in grid.metro_cells:
		s.append('<rect x="%.2f" y="%.2f" width="2.30" height="2.30" rx="0.20" fill="#7d8084" stroke="#c8c2b6" stroke-width="0.10" opacity="0.92"/>' % [
			float(mc.x) - 0.65, float(mc.y) - 0.65
		])
		s.append('<rect x="%.2f" y="%.2f" width="1.22" height="1.22" rx="0.10" fill="#3a3e44" fill-opacity="0.65"/>' % [
			float(mc.x) - 0.11, float(mc.y) - 0.11
		])

	# Four main Patriki streets running edge-to-edge + NW base driveway
	var avenues := [
		[Vector2(-2.0, 12.5), Vector2(50.0, 12.5), 2.42],
		[Vector2(-2.0, 34.5), Vector2(50.0, 34.5), 2.42],
		[Vector2(11.5, -2.0), Vector2(11.5, 50.0), 2.42],
		[Vector2(35.5, -2.0), Vector2(35.5, 50.0), 2.42]
	]
	var connectors := [
		[Vector2(7.0, 8.95), Vector2(7.0, 12.5), 1.65]
	]
	var all_roads := avenues + connectors
	for pass_cfg: Array in [[0.54, "#8c8478"], [0.42, "#aba396"], [0.12, "#d0c8b8"], [0.02, "#323740"], [-0.08, "#3d434e"], [-0.42, "#454c58"]]:
		var extra: float = pass_cfg[0]
		var col: String = pass_cfg[1]
		for rd: Array in all_roads:
			var a: Vector2 = rd[0]
			var b: Vector2 = rd[1]
			var w: float = maxf(0.3, float(rd[2]) + extra)
			s.append('<line x1="%.2f" y1="%.2f" x2="%.2f" y2="%.2f" stroke="%s" stroke-width="%.2f" stroke-linecap="butt"/>' % [a.x, a.y, b.x, b.y, col, w])

	for rd: Array in avenues:
		var a: Vector2 = rd[0]
		var b: Vector2 = rd[1]
		s.append('<line x1="%.2f" y1="%.2f" x2="%.2f" y2="%.2f" stroke="#eaedf0" stroke-width="0.06" stroke-dasharray="0.58,0.44"/>' % [a.x, a.y, b.x, b.y])

	# Clean asphalt pads at the 4 avenue intersections + NW driveway junction + zebra crosswalks
	for junc: Vector2 in [Vector2(11.5, 12.5), Vector2(35.5, 12.5), Vector2(11.5, 34.5), Vector2(35.5, 34.5)]:
		s.append('<circle cx="%.1f" cy="%.1f" r="1.15" fill="#414854"/>' % [junc.x, junc.y])
	s.append('<circle cx="7.0" cy="12.5" r="0.82" fill="#414854"/>')
	for zx: float in [14.2, 23.5, 32.8]:
		# Mask dashed centerline under each crosswalk so dashes never poke through zebra bars
		s.append('<rect x="%.2f" y="12.42" width="1.15" height="0.16" fill="#454c58"/>' % [zx - 0.58])
		s.append('<rect x="%.2f" y="34.42" width="1.15" height="0.16" fill="#454c58"/>' % [zx - 0.58])
		for k in range(-3, 4):
			s.append('<rect x="%.2f" y="%.2f" width="0.45" height="0.10" fill="#eaedf0"/>' % [zx - 0.22, 12.5 + float(k) * 0.21 - 0.05])
			s.append('<rect x="%.2f" y="%.2f" width="0.45" height="0.10" fill="#eaedf0"/>' % [zx - 0.22, 34.5 + float(k) * 0.21 - 0.05])
		s.append('<rect x="%.2f" y="12.58" width="0.10" height="0.78" fill="#eaedf0"/>' % [zx - 0.52])
		s.append('<rect x="%.2f" y="34.58" width="0.10" height="0.78" fill="#eaedf0"/>' % [zx - 0.52])
	# Yellow speed-bump stripes at base driveway & SE outpost entrance
	s.append('<rect x="6.35" y="10.55" width="1.30" height="0.14" fill="#f0c230"/>')
	s.append('<rect x="39.20" y="36.05" width="1.60" height="0.14" fill="#f0c230"/>')

	# Pure magenta cutout for Patriarch's Pond (chamfered rectangle x=18..30, z=19..29)
	s.append('<polygon points="19,19 29,19 30,20 30,28 29,29 19,29 18,28 18,20" fill="#ff00ff"/>')
	s.append('</svg>')

	var img := Image.new()
	if img.load_svg_from_string("".join(s)) != OK:
		push_error("Не удалось создать атлас Патриарших прудов.")
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func populate(parent: Node3D, grid: Node) -> Dictionary:
	var art := DistrictArt.Pieces.new()
	var lithium_lamps: Dictionary = {}
	var step: float = grid.STEP
	var half: float = grid.HALF_WORLD

	art.part("ground", Vector3(0.0, -1.86, 0.0), Vector3(1200.0, 0.44, 1200.0), DistrictArt.SOIL)
	if patriki_atlas == null:
		patriki_atlas = _build_atlas(grid)

	var paving := ShaderMaterial.new()
	paving.shader = GroundShader
	paving.set_shader_parameter("atlas", patriki_atlas)
	paving.set_shader_parameter("grain", Grain)
	paving.set_shader_parameter("square_enabled", 0.0)
	Weather.apply_paving_pbr(paving)
	var base_mesh := PlaneMesh.new()
	base_mesh.size = Vector2.ONE * half * 2.0
	var ground := MeshInstance3D.new()
	ground.name = "Улицы и площади"
	ground.mesh = base_mesh
	ground.material_override = paving
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ground)

	# Sunken animated Patriarch's Pond water surface ("Москва-река" name hooks DayNight water shader automatically!)
	var pond_mesh := PlaneMesh.new()
	pond_mesh.size = Vector2(24.8, 20.8)
	pond_mesh.subdivide_width = 16
	pond_mesh.subdivide_depth = 16
	var flow := ShaderMaterial.new()
	flow.shader = FlowShader
	var pond_node := MeshInstance3D.new()
	pond_node.name = "Москва-река"
	pond_node.mesh = pond_mesh
	pond_node.material_override = flow
	pond_node.position = Vector3(0.0, -0.82, 0.0)
	pond_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pond_node)

	_build_pond_embankment(art)
	_build_landmarks(art, grid)
	_build_capture_nodes(art, grid)
	_build_se_outpost(art)
	_build_annushka_rails(art)

	# Lithium & ruins (recording ruin_slices so Harvester demolition hides them!)
	# Pre-register SE outpost & humor prop cells before _ash_detail, trees & street_decals
	for px in range(38, 43):
		for pz in range(37, 42):
			grid.prop_cells[Vector2i(px, pz)] = "se_outpost"
	for hc: Vector2i in [Vector2i(19, 10), Vector2i(14, 10), Vector2i(13, 17), Vector2i(14, 17), Vector2i(23, 32), Vector2i(22, 10), Vector2i(16, 32)]:
		grid.prop_cells[hc] = "patriki_humor"

	for z: int in grid.CELLS:
		for x: int in grid.CELLS:
			var cell := Vector2i(x, z)
			var pos: Vector3 = grid.cell_center(cell)
			var k: int = grid.kind_at(cell)
			if k == TILE_LITHIUM:
				var first: int = art.transforms.get("lamp", []).size()
				DistrictArt._salvage(art, pos, step)
				lithium_lamps[cell] = Vector2i(first, art.transforms["lamp"].size() - first)
			elif k == TILE_ASH:
				DistrictArt._ash_detail(art, grid, cell, pos)

	DistrictArt.ruin_slices.clear()
	for idx in grid.ruins.size():
		var plot: Rect2i = grid.ruins[idx]
		var before := {}
		for shape_k: String in art.transforms:
			before[shape_k] = art.transforms[shape_k].size()
		var center: Vector3 = grid.cell_center(plot.position) + Vector3(plot.size.x - 1, 0, plot.size.y - 1) * step * 0.5
		if idx < 3:
			_build_planter_barricade(art, center, Vector2(plot.size) * step)
		else:
			var rotated := plot.size.y > plot.size.x
			art.frame = Transform3D(Basis(Vector3.UP, PI * 0.5 if rotated else 0.0), center)
			var w := maxf(float(plot.size.x), float(plot.size.y)) * step * 0.87
			var d := minf(float(plot.size.x), float(plot.size.y)) * step * 0.83
			DistrictArt._street_house(art, w, d, plot.position.x * 7 + plot.position.y * 13, plot.position.y > 26, -1 if rotated else 1)
			art.frame = Transform3D.IDENTITY
		var slices := {}
		for shape_k: String in art.transforms:
			var start_i: int = int(before.get(shape_k, 0))
			var count_i: int = art.transforms[shape_k].size() - start_i
			if count_i > 0:
				slices[shape_k] = Vector2i(start_i, count_i)
		DistrictArt.ruin_slices[idx] = slices

	DistrictArt._periphery(art, grid, half)
	art.bake(parent)
	_build_krylov_monument(parent, grid)
	for px in range(38, 43):
		for pz in range(37, 42):
			grid.prop_cells[Vector2i(px, pz)] = "se_outpost"
	Weather.plant(parent, art.weeds, art.roof_sites, grid)
	_populate_patriki_humor(parent, grid)
	preload("res://scripts/street_decals.gd").populate(parent, grid, "patriki")
	return lithium_lamps


static func _build_pond_embankment(art: DistrictArt.Pieces) -> void:
	# Chamfered pond boundary in cell coordinates:
	var pts := [
		Vector2(19.0, 19.0), Vector2(29.0, 19.0),
		Vector2(30.0, 20.0), Vector2(30.0, 28.0),
		Vector2(29.0, 29.0), Vector2(19.0, 29.0),
		Vector2(18.0, 28.0), Vector2(18.0, 20.0)
	]
	for i in pts.size():
		var a := _world(pts[i], 0.0)
		var b := _world(pts[(i + 1) % pts.size()], 0.0)
		var dir := b - a
		var length := dir.length()
		var yaw := atan2(-dir.z, dir.x)
		var mid := (a + b) * 0.5
		# Granite quay wall + stone coping + dark-green iron promenade railing
		art.part("paint", mid - Vector3(0.0, 0.45, 0.0), Vector3(length + 0.12, 0.96, 0.42), Color("#98897e"), Vector3(0.0, yaw, 0.0))
		art.part("paint", mid + Vector3(0.0, 0.10, 0.0), Vector3(length + 0.16, 0.18, 0.52), Color("#cfc3b4"), Vector3(0.0, yaw, 0.0))
		art.part("paint", mid + Vector3(0.0, 0.46, 0.0), Vector3(length, 0.06, 0.06), Color("#243d32"), Vector3(0.0, yaw, 0.0))
		var posts := maxi(2, int(roundf(length / 2.2)))
		for p in posts:
			var t := float(p) / float(posts)
			var pp := a.lerp(b, t)
			art.part("paint", pp + Vector3(0.0, 0.30, 0.0), Vector3(0.11, 0.44, 0.11), Color("#36453f"))

	# Classic Moscow park benches & wrought-iron lamps around the promenade
	var bench_spots := [
		[Vector2(21.0, 17.6), 0.0], [Vector2(25.0, 17.6), 0.0],
		[Vector2(21.0, 30.4), PI], [Vector2(26.0, 30.4), PI],
		[Vector2(16.6, 22.0), PI * 0.5], [Vector2(16.6, 26.0), PI * 0.5],
		[Vector2(31.4, 22.0), -PI * 0.5], [Vector2(31.4, 26.0), -PI * 0.5]
	]
	for bs: Array in bench_spots:
		var bp := _world(bs[0], 0.0)
		art.frame = Transform3D(Basis(Vector3.UP, float(bs[1])), bp)
		art.part("paint", Vector3(0.0, 0.28, 0.0), Vector3(1.15, 0.08, 0.44), Color("#7d4c2d"))
		art.part("paint", Vector3(0.0, 0.50, -0.18), Vector3(1.15, 0.32, 0.06), Color("#7d4c2d"))
		for sx: float in [-0.46, 0.46]:
			art.part("paint", Vector3(sx, 0.18, 0.0), Vector3(0.08, 0.36, 0.40), Color("#202926"))
		art.frame = Transform3D.IDENTITY

	for lp: Vector2 in [
		Vector2(17.5, 17.5), Vector2(30.5, 17.5),
		Vector2(17.5, 30.5), Vector2(30.5, 30.5),
		Vector2(24.0, 17.5), Vector2(24.0, 30.5)
	]:
		DistrictArt._boulevard_lamp(art, _world(lp, 0.0))

	# Wooden boat pier near Pavilion (animated swans are spawned in AmbientLife!)
	var pier := _world(Vector2(27.8, 19.3), -0.64)
	art.part("paint", pier, Vector3(1.8, 0.14, 2.2), Color("#7a5538"))
	for px: float in [-0.75, 0.75]:
		art.part("paint", pier + Vector3(px, -0.35, 0.8), Vector3(0.14, 0.72, 0.14), Color("#4f3827"))


static func _build_landmarks(art: DistrictArt.Pieces, grid: Node) -> void:
	# 1. Pavilion on Patriarch's Ponds + 5G Telecom Mast + Order Jammer Van
	var pav_p: Rect2i = grid.landmark_plots["pavilion"]
	var pav: Vector3 = (grid.cell_center(pav_p.position) + grid.cell_center(pav_p.end - Vector2i.ONE)) * 0.5
	art.frame = Transform3D(Basis.IDENTITY, pav)
	art.box(Vector3(0.0, 0.18, 0.0), Vector3(5.2, 0.36, 3.4), Color("#a89d90"))
	art.box(Vector3(0.0, 1.35, 0.0), Vector3(4.6, 2.0, 2.8), Color("#efe1c2"))
	for cx: float in [-1.8, -0.9, 0.0, 0.9, 1.8]:
		art.part("round", Vector3(cx, 1.35, 1.48), Vector3(0.18, 2.0, 0.18), Color("#f7f2e8"))
		if absi(roundi(cx)) == 1:
			art.part("city_lamp", Vector3(cx * 0.7, 1.35, 1.42), Vector3(0.45, 0.95, 0.05), Color(1.0, 0.78, 0.38, 0.0))
	art.part("mansard", Vector3(0.0, 2.85, 0.0), Vector3(4.9, 1.0, 3.1), Color("#2c755c"))
	# 5G Telecom Lattice Tower on roof
	for leg in 4:
		var lx := -0.45 if leg % 2 == 0 else 0.45
		var lz := -0.45 if leg < 2 else 0.45
		art.beam(Vector3(lx, 3.3, lz), Vector3(0.0, 6.2, 0.0), 0.07, 0.07, Color("#c7d0d6"), "paint")
	art.part("round", Vector3(0.0, 5.2, 0.0), Vector3(0.75, 0.22, 0.75), Color("#2b363d"))
	art.part("lamp", Vector3(0.0, 6.3, 0.0), Vector3(0.35, 0.35, 0.35), Color("#38e8ff"))
	art.frame = Transform3D.IDENTITY

	# 2. Ivan Krylov Monument (SW pond corner) — detailed bronze/granite GLB mounted in _build_krylov_monument()

	# 3. Historic 2-Story Malaya Bronnaya Bistro & Residence + Golden Parking Bollards + Black Geliks
	var cafe_p: Rect2i = grid.landmark_plots["cafe_row"]
	var cafe: Vector3 = (grid.cell_center(cafe_p.position) + grid.cell_center(cafe_p.end - Vector2i.ONE)) * 0.5
	art.frame = Transform3D(Basis.IDENTITY, cafe)
	art.box(Vector3(0.0, 0.18, -0.45), Vector3(7.45, 0.36, 2.35), Color("#9d9387"))
	art.box(Vector3(0.0, 1.38, -0.45), Vector3(7.2, 2.04, 2.2), Color("#e6c496"))
	art.box(Vector3(0.0, 2.18, -0.45), Vector3(7.38, 0.12, 2.36), Color("#f5efe2"))
	art.box(Vector3(0.0, 2.86, -0.45), Vector3(7.05, 1.24, 2.12), Color("#ecd1a7"))
	art.box(Vector3(0.0, 3.52, -0.45), Vector3(7.32, 0.14, 2.34), Color("#f5efe2"))
	art.part("mansard", Vector3(0.0, 4.02, -0.45), Vector3(7.4, 0.92, 2.42), Color("#3d5c66"))
	art.box(Vector3(-2.3, 4.55, -0.55), Vector3(0.45, 0.65, 0.45), Color("#9e4a38"))
	# Ground-floor striped awnings, pilasters & warm arched cafe windows + upper French windows & Juliet balconies
	for i in 7:
		var ax := -2.85 + float(i) * 0.95
		art.part("paint", Vector3(ax, 1.56, 0.88), Vector3(0.92, 0.10, 0.65), Color("#c9382c") if i % 2 == 0 else Color("#f6eed9"), Vector3(0.30, 0.0, 0.0))
	for wx: float in [-2.2, -0.7, 0.8, 2.3]:
		art.part("city_lamp", Vector3(wx, 0.94, 0.68), Vector3(0.84, 0.86, 0.06), Color(1.0, 0.78, 0.38, 0.0))
		art.part("paint", Vector3(wx, 2.84, 0.64), Vector3(0.82, 0.86, 0.08), Color("#f5efe2"))
		art.part("glass", Vector3(wx, 2.84, 0.67), Vector3(0.66, 0.72, 0.04), Color("#304959"))
		art.part("paint", Vector3(wx, 2.48, 0.74), Vector3(0.88, 0.24, 0.14), Color("#26302d"))
	for dx: float in [-2.0, 0.0, 2.0]:
		art.box(Vector3(dx, 3.92, 0.48), Vector3(0.62, 0.56, 0.46), Color("#f0dfc0"))
		art.part("glass", Vector3(dx, 3.92, 0.72), Vector3(0.40, 0.36, 0.04), Color("#334a59"))
	# Wooden veranda deck + bistro tables & chairs + umbrellas + golden bollards
	art.box(Vector3(0.0, 0.08, 1.25), Vector3(7.0, 0.16, 1.3), Color("#7a5436"))
	for ux: float in [-2.0, 0.0, 2.0]:
		art.part("round", Vector3(ux, 0.72, 1.25), Vector3(0.06, 1.25, 0.06), Color("#262b2e"))
		art.part("turret_cap", Vector3(ux, 1.42, 1.25), Vector3(1.15, 0.36, 1.15), Color("#f2ede0"))
		art.part("round", Vector3(ux, 0.42, 1.25), Vector3(0.46, 0.06, 0.46), Color("#efe6d2"))
		art.part("round", Vector3(ux, 0.28, 1.25), Vector3(0.08, 0.24, 0.08), Color("#2a3036"))
		for cx_off: float in [-0.34, 0.34]:
			art.box(Vector3(ux + cx_off, 0.30, 1.25), Vector3(0.20, 0.18, 0.22), Color("#3c4a52"))
	for bx: float in [-3.1, -2.0, -0.9, 0.2, 1.3, 2.4, 3.3]:
		art.part("round", Vector3(bx, 0.28, 2.05), Vector3(0.11, 0.56, 0.11), Color("#e3b63b"))
	# Two detailed Mercedes G-Class ("Гелик") SUVs parked along the veranda curb
	for sx: float in [-1.65, 1.65]:
		_build_gelik(art, Vector3(sx, 0.0, 2.68))
	art.frame = Transform3D.IDENTITY


static func _build_gelik(art: DistrictArt.Pieces, origin: Vector3) -> void:
	# Boxy G-Wagon body in glossy graphite metallic with chrome trim, tinted glass & spare tire
	var body := Color("#2c323b")
	var fender := Color("#1c2026")
	var chrome := Color("#c8d0d8")
	var glass := Color("#151e29")
	var tire := Color("#15171a")
	var rim := Color("#bfc8d1")
	# Lower sill, chassis & chrome running boards
	art.part("paint", origin + Vector3(0.0, 0.28, 0.0), Vector3(1.88, 0.14, 0.88), fender)
	for sz: float in [-0.47, 0.47]:
		art.part("glass", origin + Vector3(0.0, 0.25, sz), Vector3(1.12, 0.05, 0.08), chrome)
	# Flared wheel arches + 4 wheels with alloy hubs
	for wx: float in [-0.58, 0.58]:
		for wz: float in [-0.44, 0.44]:
			var rot_w := Vector3(PI * 0.5, 0.0, 0.0)
			art.part("round", origin + Vector3(wx, 0.21, wz), Vector3(0.40, 0.13, 0.40), tire, rot_w)
			art.part("disk", origin + Vector3(wx, 0.21, wz + (0.045 if wz > 0.0 else -0.045)), Vector3(0.24, 0.06, 0.24), rim, rot_w)
			art.part("paint", origin + Vector3(wx, 0.42, wz * 1.02), Vector3(0.46, 0.12, 0.12), fender)
	# Main boxy hull + sculpted hood (+X front) + upper greenhouse cabin
	art.part("paint", origin + Vector3(0.0, 0.49, 0.0), Vector3(1.86, 0.36, 0.86), body)
	art.part("paint", origin + Vector3(0.56, 0.62, 0.0), Vector3(0.68, 0.12, 0.80), body)
	art.part("paint", origin + Vector3(-0.24, 0.82, 0.0), Vector3(1.18, 0.34, 0.82), body)
	# Side chrome beltline molding & matte roof rails
	for sz: float in [-0.44, 0.44]:
		art.part("glass", origin + Vector3(-0.02, 0.57, sz), Vector3(1.78, 0.035, 0.02), chrome)
		art.part("glass", origin + Vector3(-0.25, 1.01, sz * 0.80), Vector3(1.06, 0.035, 0.035), chrome)
	# Tinted windshield, rear glass, and side cabin windows
	art.part("glass", origin + Vector3(0.35, 0.82, 0.0), Vector3(0.05, 0.25, 0.72), glass, Vector3(0.0, 0.0, 0.22))
	art.part("glass", origin + Vector3(-0.84, 0.82, 0.0), Vector3(0.04, 0.24, 0.70), glass)
	for sz: float in [-0.415, 0.415]:
		art.part("glass", origin + Vector3(0.02, 0.82, sz), Vector3(0.42, 0.23, 0.03), glass)
		art.part("glass", origin + Vector3(-0.48, 0.82, sz), Vector3(0.46, 0.23, 0.03), glass)
		# Side mirrors
		art.part("paint", origin + Vector3(0.28, 0.72, sz * 1.16), Vector3(0.08, 0.07, 0.10), body)
	# Front bumper, chrome grille, round LED headlights (+X) & amber hood blinkers
	art.part("paint", origin + Vector3(0.96, 0.30, 0.0), Vector3(0.10, 0.16, 0.88), fender)
	art.part("glass", origin + Vector3(0.95, 0.50, 0.0), Vector3(0.05, 0.22, 0.46), chrome)
	for lz: float in [-0.31, 0.31]:
		art.part("city_lamp", origin + Vector3(0.96, 0.51, lz), Vector3(0.04, 0.12, 0.12), Color(1.0, 0.94, 0.80, 0.0))
		art.part("city_lamp", origin + Vector3(0.68, 0.70, lz * 1.15), Vector3(0.08, 0.04, 0.05), Color(1.0, 0.58, 0.12, 0.0))
		art.part("city_lamp", origin + Vector3(-0.94, 0.48, lz), Vector3(0.04, 0.10, 0.14), Color(1.0, 0.16, 0.10, 0.0))
	# Rear bumper & signature tailgate-mounted spare wheel (-X)
	art.part("paint", origin + Vector3(-0.95, 0.30, 0.0), Vector3(0.09, 0.15, 0.88), fender)
	art.part("round", origin + Vector3(-0.99, 0.56, 0.0), Vector3(0.42, 0.13, 0.42), fender, Vector3(0.0, 0.0, PI * 0.5))
	art.part("disk", origin + Vector3(-1.05, 0.56, 0.0), Vector3(0.32, 0.05, 0.32), chrome, Vector3(0.0, 0.0, PI * 0.5))


static func _build_capture_nodes(art: DistrictArt.Pieces, grid: Node) -> void:
	for i in grid.metro_cells.size():
		var mc: Vector2i = grid.metro_cells[i]
		var pos: Vector3 = grid.cell_center(mc)
		var col := Color("#38d9ff") if i == 0 else Color("#ff9852")
		art.frame = Transform3D(Basis.IDENTITY, pos)
		# Telecom base cabinet
		art.box(Vector3(0.0, 0.52, 0.0), Vector3(1.35, 1.05, 1.35), Color("#26323a"))
		art.box(Vector3(0.0, 1.08, 0.0), Vector3(1.48, 0.12, 1.48), Color("#465864"))
		# 4 angled 5G lattice mast legs
		for leg in 4:
			var lx := -0.42 if leg % 2 == 0 else 0.42
			var lz := -0.42 if leg < 2 else 0.42
			art.beam(Vector3(lx, 1.12, lz), Vector3(lx * 0.28, 4.25, lz * 0.28), 0.08, 0.08, Color("#c6d1d8"), "paint")
		# Ring mount + 3 directional 5G sector panels
		art.part("round", Vector3(0.0, 3.82, 0.0), Vector3(0.72, 0.20, 0.72), Color("#2c3842"))
		for s_i in 3:
			var ang := TAU * float(s_i) / 3.0
			var dir_p := Vector3(cos(ang), 0.0, sin(ang)) * 0.40
			art.part("paint", Vector3(dir_p.x, 3.85, dir_p.z), Vector3(0.16, 0.72, 0.34), Color("#dfe8ed"), Vector3(0.0, -ang, 0.0))
			art.part("lamp", Vector3(dir_p.x * 1.15, 3.85, dir_p.z * 1.15), Vector3(0.06, 0.42, 0.18), col, Vector3(0.0, -ang, 0.0))
		art.part("lamp", Vector3(0.0, 4.55, 0.0), Vector3(0.30, 0.30, 0.30), col)
		art.frame = Transform3D.IDENTITY
		art.part("lamp_pool", pos + Vector3(0.0, 0.04, 0.0), Vector3(3.8, 0.02, 3.8), Color.WHITE)


static func _build_se_outpost(art: DistrictArt.Pieces) -> void:
	# Lived-in Order Field Checkpoint & Courtyard Details around Jammer #3 (keeping 39..41,38..40 open)
	for side_x: float in [37.4, 42.3]:
		var bp := _world(Vector2(side_x, 36.25), 0.0)
		art.part("paint", bp + Vector3(0.0, 0.32, 0.0), Vector3(1.10, 0.64, 0.36), Color("#c23228"))
		art.part("paint", bp + Vector3(0.0, 0.32, 0.0), Vector3(0.42, 0.66, 0.38), Color("#f2eee2"))
		art.part("round", bp + Vector3(-0.48, 0.45, 0.0), Vector3(0.14, 0.90, 0.14), Color("#2a3238"))
		art.part("round", bp + Vector3(0.48, 0.45, 0.0), Vector3(0.14, 0.90, 0.14), Color("#2a3238"))
	# Courtyard wrought-iron streetlamp & wooden bench near east townhouse frontage
	DistrictArt._boulevard_lamp(art, _world(Vector2(42.5, 38.8), 0.0))
	var bench_p := _world(Vector2(42.4, 37.5), 0.0)
	art.frame = Transform3D(Basis(Vector3.UP, -PI * 0.5), bench_p)
	art.part("paint", Vector3(0.0, 0.28, 0.0), Vector3(1.15, 0.08, 0.44), Color("#7d4c2d"))
	art.part("paint", Vector3(0.0, 0.50, -0.18), Vector3(1.15, 0.32, 0.06), Color("#7d4c2d"))
	art.frame = Transform3D.IDENTITY
	# Parked black SUV near east curb of courtyard
	art.frame = Transform3D(Basis(Vector3.UP, PI * 0.5), _world(Vector2(42.3, 41.2), 0.0))
	_build_gelik(art, Vector3.ZERO)
	art.frame = Transform3D.IDENTITY


static func _build_annushka_rails(art: DistrictArt.Pieces) -> void:
	# Short vintage tram track remnant on the NW boulevard verge
	for side: float in [-0.36, 0.36]:
		art.part("paint", _world(Vector2(14.5, 14.35), 0.04) + Vector3(0.0, 0.0, side), Vector3(11.0, 0.05, 0.08), Color("#5a6168"))


static func _build_planter_barricade(art: DistrictArt.Pieces, center: Vector3, foot: Vector2) -> void:
	art.frame = Transform3D(Basis.IDENTITY, center)
	var w := foot.x * 0.85
	var d := foot.y * 0.85
	for sx: float in [-w * 0.25, w * 0.25]:
		art.box(Vector3(sx, 0.38, -d * 0.18), Vector3(w * 0.42, 0.72, d * 0.45), Color("#9d9589"))
		art.part("paint", Vector3(sx, 0.80, -d * 0.18), Vector3(w * 0.34, 0.16, d * 0.36), Color("#7e776f"))
		art.part("paint", Vector3(sx, 0.72, -d * 0.18), Vector3(w * 0.43, 0.10, d * 0.46), Color("#f0b035"))
	# Red-white municipal barrier & sandbags
	art.box(Vector3(0.0, 0.28, d * 0.24), Vector3(w * 0.88, 0.54, 0.42), Color("#b5986d"))
	for k in 4:
		var bx := -w * 0.33 + float(k) * (w * 0.22)
		art.part("paint", Vector3(bx, 0.78, d * 0.24), Vector3(w * 0.20, 0.28, 0.08), Color("#d93629") if k % 2 == 0 else Color("#f2eee2"))
	art.frame = Transform3D.IDENTITY


static func _populate_patriki_humor(parent: Node3D, grid: Node) -> void:
	var old := parent.get_node_or_null("MoscowHumorProps")
	if old != null:
		parent.remove_child(old)
		old.queue_free()
	var holder := Node3D.new()
	holder.name = "MoscowHumorProps"
	parent.add_child(holder)

	var pav_p: Rect2i = grid.landmark_plots["pavilion"]
	var pav: Vector3 = (grid.cell_center(pav_p.position) + grid.cell_center(pav_p.end - Vector2i.ONE)) * 0.5
	HumorProps._make_sign(holder, pav + Vector3(0.0, 2.36, 1.66), 0.0,
		"ВЫШКА 5G · ГЛУШИЛКА ТСЖ\nНЕТ СЕТИ — НЕТ АРЕНДЫ", Color("#101920"), Color("#ff9829"), Color("#fff0b3"), 3.20, 0.96, 64, 0.0)
	HumorProps._make_sign(holder, grid.cell_center(Vector2i(19, 10)) + Vector3(0.35, 0.0, 0.25), 0.55,
		"ПАРКОВКА ТОЛЬКО\nДЛЯ ГЕЛИКОВ", Color("#1e2126"), Color("#f5c227"), Color("#ffe894"), 1.85, 0.62, 42, 0.72)

	HumorProps._make_scooter_pileup(holder, grid.cell_center(Vector2i(14, 10)) + Vector3(0.4, 0.0, -0.2))
	HumorProps._make_scooter_pileup(holder, grid.cell_center(Vector2i(13, 17)) + Vector3(-0.5, 0.0, 0.2))
	HumorProps._make_cone(holder, grid.cell_center(Vector2i(14, 17)))
	HumorProps._make_cone(holder, grid.cell_center(Vector2i(23, 32)) + Vector3(-0.8, 0.0, 0.4))
	HumorProps._make_cone(holder, grid.cell_center(Vector2i(22, 10)) + Vector3(0.4, 0.0, 0.5))
	HumorProps._make_cone(holder, grid.cell_center(Vector2i(16, 32)) + Vector3(0.4, 0.0, 0.5))


static func _build_krylov_monument(parent: Node3D, grid: Node) -> void:
	var old := parent.get_node_or_null("KrylovMonument")
	if old != null:
		parent.remove_child(old)
		old.queue_free()
	var kry_p: Rect2i = grid.landmark_plots["krylov"]
	var center: Vector3 = (grid.cell_center(kry_p.position) + grid.cell_center(kry_p.end - Vector2i.ONE)) * 0.5
	var packed := load("res://assets/models/krylov_monument.glb") as PackedScene
	if packed == null:
		return
	var monument := packed.instantiate() as Node3D
	if monument == null:
		return
	monument.name = "KrylovMonument"
	monument.position = center
	monument.rotation.y = 1.05
	var queue: Array[Node] = [monument]
	while not queue.is_empty():
		var cur: Node = queue.pop_back()
		for ch in cur.get_children():
			queue.append(ch)
		if cur is MeshInstance3D:
			(cur as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var ao_mat := ShaderMaterial.new()
	ao_mat.shader = ContactAO
	ao_mat.set_shader_parameter("rect_shape", true)
	ao_mat.set_shader_parameter("darkness", 0.56)
	var ao_mesh := PlaneMesh.new()
	ao_mesh.size = Vector2(3.75, 3.75)
	var ao := MeshInstance3D.new()
	ao.name = "KrylovAO"
	ao.mesh = ao_mesh
	ao.material_override = ao_mat
	ao.position = Vector3(0.0, 0.025, 0.0)
	ao.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	monument.add_child(ao)
	parent.add_child(monument)
