extends RefCounted

# Rich batched urban, tactical & biome-specific street props for all Moscow biome maps.
# Everything static merges into DistrictArt.Pieces (zero extra draw calls in WebGL2).

const TILE_ASH := 0
const TILE_ROAD := 1
const TILE_RUBBLE := 2
const TILE_WATER := 5


static func populate(art, parent: Node3D, grid: Node, mid: String) -> void:
	var step: float = float(grid.STEP)
	var half: float = float(grid.HALF_WORLD)
	var cells: int = int(grid.CELLS)
	var used: Dictionary = grid.prop_cells

	# Helper to keep props cleanly outside bases, AI sites, roads, ruins & capture zones
	var is_safe_sidewalk := func(c: Vector2i) -> bool:
		if not grid.is_inside(c) or used.has(c):
			return false
		if int(grid.kind_at(c)) != TILE_ASH:
			return false
		if c.x <= 10 and c.y <= 10:
			return false
		if c.x >= 34 and c.y >= 34:
			return false
		if mid == "kremlin_finale":
			if c.y <= 21 and c.x >= 14 and c.x <= 34:
				return false
			if c.y >= 37 and (c.x <= 16 or c.x >= 32):
				return false
		for mc: Vector2i in grid.metro_cells:
			if c.distance_to(mc) < 2.6:
				return false
		return true

	# Bulky structures (kiosks, bus stops, cars, cafes, substations, gazebos) must keep 1-cell clearance from walls
	var has_wall_clearance := func(c: Vector2i) -> bool:
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var nc := c + Vector2i(dx, dz)
				if grid.is_inside(nc) and int(grid.kind_at(nc)) == TILE_RUBBLE:
					return false
		return true

	# 1. Traffic lights on road intersections + parked taxis/cars + bus stops + benches + kiosks
	var light_cnt := 0
	var car_cnt := 0
	var stop_cnt := 0
	var cafe_cnt := 0
	var bench_cnt := 0
	var wreck_cnt := 0

	for z in range(3, cells - 3):
		for x in range(3, cells - 3):
			var c := Vector2i(x, z)
			if not is_safe_sidewalk.call(c):
				continue
			var l_r := int(grid.kind_at(c + Vector2i.LEFT)) == TILE_ROAD
			var r_r := int(grid.kind_at(c + Vector2i.RIGHT)) == TILE_ROAD
			var u_r := int(grid.kind_at(c + Vector2i.UP)) == TILE_ROAD
			var d_r := int(grid.kind_at(c + Vector2i.DOWN)) == TILE_ROAD
			var road_adj := int(l_r) + int(r_r) + int(u_r) + int(d_r)
			if road_adj == 0:
				continue

			var pos: Vector3 = grid.cell_center(c)
			var h := posmod(x * 89 + z * 151 + x * z * 13, 997)
			var road_yaw := 0.0 if (u_r or d_r) else PI * 0.5
			# Orient sidewalk furniture (+Z front) directly TOWARD the adjacent road instead of into buildings
			var face_road_yaw := 0.0 if d_r else (PI if u_r else (PI * 0.5 if r_r else -PI * 0.5))
			var is_highway := (mid == "mkad_highway")

			# Intersection corner -> Traffic Light (point 2; omitted on 100 km/h MKAD motorway)
			if not is_highway and road_adj >= 2 and light_cnt < 14 and h % 3 == 0:
				_add_traffic_light(art, pos, face_road_yaw - PI * 0.5, (x + z) % 2 == 0)
				used[c] = true
				light_cnt += 1
				continue

			# Sidewalk next to straight road
			if road_adj == 1:
				var clear_wall: bool = has_wall_clearance.call(c)
				if clear_wall and not is_highway and stop_cnt < 4 and h % 47 == 5:
					# "Московский транспорт" bus stop + scooter parking rack facing the street (point 4)
					_add_bus_stop_and_scooters(art, pos, face_road_yaw)
					used[c] = true
					stop_cnt += 1
				elif clear_wall and car_cnt < (3 if is_highway else 10) and not grid.is_park(c) and h % 31 == 7:
					# Parked yellow Moscow taxi (city) or civilian service car (highway shoulders)
					_add_parked_car(art, pos, road_yaw, (not is_highway) and (h % 2 == 0))
					used[c] = true
					car_cnt += 1
				elif clear_wall and cafe_cnt < 5 and mid in ["arbat", "vdnh_park", "msu_hills", "kremlin_finale"] and h % 37 == 11:
					# Street cafe umbrella table OR illuminated coffee/print kiosk (points 6 & 8)
					if cafe_cnt % 2 == 0:
						_add_street_cafe(art, pos, h)
					else:
						_add_kiosk(art, pos, face_road_yaw, h % 3 == 0)
					used[c] = true
					cafe_cnt += 1
				elif not is_highway and bench_cnt < 14 and h % 19 == 3:
					# Sidewalk bench, trash bin & bollards facing the street (point 7)
					_add_bench_and_bollards(art, pos, face_road_yaw)
					used[c] = true
					bench_cnt += 1
				elif clear_wall and wreck_cnt < 5 and h % 53 == 17:
					# Battle-scarred burnt wreck / rubble barricade on neutral curb (point 13)
					_add_battle_wreck(art, pos, road_yaw + 0.35)
					used[c] = true
					wreck_cnt += 1

	# 2. Tactical checkpoints, FBS blocks, sandbags, cable spools & field generators near capture points (points 11, 12, 14)
	for m_i in grid.metro_cells.size():
		var mc: Vector2i = grid.metro_cells[m_i]
		var mp: Vector3 = grid.cell_center(mc)
		# Flagpole on outer plaza corner next to capture station
		art.box(mp + Vector3(1.38, 1.55, -1.38), Vector3(0.08, 3.1, 0.08), Color("#7d8792"))
		art.part("city_lamp", mp + Vector3(1.75, 2.75, -1.38), Vector3(0.72, 0.44, 0.05), Color("#4fe8ff") if m_i % 2 == 0 else Color("#ffd27d"))
		# Sandbag arcs, FBS concrete blocks & field generator/cable spool on adjacent walkable spots
		for off: Vector2i in [Vector2i(-2, 1), Vector2i(2, -1)]:
			var sc := mc + off
			if is_safe_sidewalk.call(sc) and has_wall_clearance.call(sc):
				_add_tactical_post(art, grid.cell_center(sc), off.x > 0)
				used[sc] = true

	# 3. Biome-unique signature props (points 15, 16, 17, 18)
	match mid:
		"arbat":
			_populate_arbat_unique(art, grid, step, half, is_safe_sidewalk, used)
		"moscow_city":
			_populate_moscow_city_unique(art, grid, step, half)
		"zil_factory", "mkad_highway":
			_populate_industrial_unique(art, grid, is_safe_sidewalk, used, mid)
		"vdnh_park", "msu_hills":
			_populate_park_unique(art, grid, step, half, is_safe_sidewalk, used, mid)
		"kremlin_finale":
			_populate_kremlin_unique(art, grid, step, half)

	# 3b. Moscow Inner-Courtyard Props (substations, gazebos, benches, warm yard lamps) in NE/SW/W/E quarters
	_populate_courtyards(art, grid, mid, is_safe_sidewalk, has_wall_clearance, used)

	# 4. Dynamic Sky Searchlights (points 10 & 18) on City, Ostankino & Kremlin
	if mid in ["moscow_city", "ostankino", "kremlin_finale"]:
		_spawn_sky_searchlights(parent, grid, mid)

	# 5. Dynamic Street LED Screens, Media Facades & Rooftop Illuminated Billboards (single batched MultiMesh!)
	_spawn_led_media(art, parent, grid, mid, used, is_safe_sidewalk)


static func _add_traffic_light(art, pos: Vector3, yaw: float, green_on: bool) -> void:
	art.frame = Transform3D(Basis(Vector3.UP, yaw), pos)
	art.box(Vector3(0, 1.35, 0), Vector3(0.11, 2.7, 0.11), Color("#252c34"))
	art.box(Vector3(0.35, 2.55, 0), Vector3(0.75, 0.09, 0.09), Color("#252c34"))
	art.box(Vector3(0.62, 2.28, 0), Vector3(0.22, 0.62, 0.20), Color("#181d22"))
	art.part("city_lamp", Vector3(0.62, 2.46, 0.11), Vector3(0.11, 0.11, 0.04), Color("#ff3b30") if not green_on else Color("#4a1818"))
	art.part("city_lamp", Vector3(0.62, 2.28, 0.11), Vector3(0.11, 0.11, 0.04), Color("#ffbe30"))
	art.part("city_lamp", Vector3(0.62, 2.10, 0.11), Vector3(0.11, 0.11, 0.04), Color("#34e878") if green_on else Color("#143822"))
	art.frame = Transform3D.IDENTITY


static func _add_parked_car(art, pos: Vector3, yaw: float, is_taxi: bool) -> void:
	if is_taxi:
		var taxi_scale := 0.88
		var taxi_xf := Transform3D(Basis(Vector3.UP, yaw + PI * 0.5).scaled_local(Vector3.ONE * taxi_scale), pos + Vector3(0.0, 0.34 * taxi_scale, 0.0))
		art.place_glb("moscow_taxi", taxi_xf)
		return
	var civ_cols: Array[Color] = [Color("#d4dce4"), Color("#2c3846"), Color("#8c3232"), Color("#345c76")]
	var col: Color = civ_cols[posmod(int(pos.x * 7 + pos.z * 13), 4)]
	art.frame = Transform3D(Basis(Vector3.UP, yaw), pos)
	# Lower sill, bumpers & sculpted sedan body (+X front)
	art.box(Vector3(0, 0.20, 0), Vector3(1.64, 0.14, 0.80), Color("#1c2026"))
	art.box(Vector3(0, 0.37, 0), Vector3(1.58, 0.28, 0.78), col)
	art.box(Vector3(0.46, 0.46, 0), Vector3(0.58, 0.12, 0.74), col)
	art.box(Vector3(-0.56, 0.46, 0), Vector3(0.40, 0.12, 0.74), col)
	# Cabin greenhouse & tinted angled windshield/rear glass
	art.box(Vector3(-0.08, 0.68, 0), Vector3(0.84, 0.30, 0.68), col.darkened(0.06))
	art.part("glass", Vector3(-0.08, 0.69, 0), Vector3(0.82, 0.23, 0.71), Color("#1b3040"))
	art.part("glass", Vector3(0.34, 0.66, 0), Vector3(0.06, 0.24, 0.62), Color("#233c50"), Vector3(0, 0, 0.32))
	art.part("glass", Vector3(-0.50, 0.66, 0), Vector3(0.06, 0.22, 0.62), Color("#233c50"), Vector3(0, 0, -0.28))
	# 4 tires with alloy hubs
	for wx: float in [-0.48, 0.48]:
		for wz: float in [-0.39, 0.39]:
			art.part("round", Vector3(wx, 0.17, wz), Vector3(0.32, 0.14, 0.32), Color("#181b1f"), Vector3(PI * 0.5, 0, 0))
			art.part("disk", Vector3(wx, 0.17, wz + (0.04 if wz > 0 else -0.04)), Vector3(0.18, 0.06, 0.18), Color("#b8c2cc"), Vector3(PI * 0.5, 0, 0))
	# Headlights (+X) & taillights (-X)
	for lz: float in [-0.24, 0.24]:
		art.part("city_lamp", Vector3(0.80, 0.38, lz), Vector3(0.04, 0.10, 0.15), Color("#fff0cc"))
		art.part("city_lamp", Vector3(-0.80, 0.38, lz), Vector3(0.04, 0.09, 0.16), Color("#ff3028"))
	art.frame = Transform3D.IDENTITY


static func _add_bus_stop_and_scooters(art, pos: Vector3, yaw: float) -> void:
	art.frame = Transform3D(Basis(Vector3.UP, yaw), pos)
	# Blue "Московский транспорт" shelter
	art.box(Vector3(0, 1.32, 0), Vector3(1.65, 0.12, 0.78), Color("#1b6ec2"))
	art.box(Vector3(-0.76, 0.66, -0.32), Vector3(0.09, 1.32, 0.09), Color("#25303c"))
	art.box(Vector3(0.76, 0.66, -0.32), Vector3(0.09, 1.32, 0.09), Color("#25303c"))
	art.part("glass", Vector3(0, 0.68, -0.32), Vector3(1.46, 1.12, 0.05), Color("#4688ab"))
	art.part("city_lamp", Vector3(0.68, 0.92, -0.22), Vector3(0.24, 0.42, 0.08), Color("#5ef0ff"))
	# 3 parked e-scooters next to the stop (with wheels, deck, stem & handlebars)
	for si in 3:
		var sx := -0.45 + float(si) * 0.45
		art.part("round", Vector3(sx, 0.065, 0.23), Vector3(0.05, 0.13, 0.13), Color("#1c2128"))
		art.part("round", Vector3(sx, 0.065, 0.61), Vector3(0.05, 0.13, 0.13), Color("#1c2128"))
		art.box(Vector3(sx, 0.075, 0.42), Vector3(0.13, 0.045, 0.46), Color("#2be0c8"))
		art.box(Vector3(sx, 0.36, 0.58), Vector3(0.045, 0.54, 0.045), Color("#222a32"))
		art.box(Vector3(sx, 0.64, 0.58), Vector3(0.30, 0.038, 0.038), Color("#1c2128"))
	art.frame = Transform3D.IDENTITY


static func _add_street_cafe(art, pos: Vector3, seed_v: int) -> void:
	var ucol := Color("#d9483b") if seed_v % 2 == 0 else Color("#2e8a78")
	art.frame = Transform3D(Basis.IDENTITY, pos)
	art.box(Vector3(0, 0.42, 0), Vector3(0.68, 0.06, 0.68), Color("#e6dec8"))
	art.box(Vector3(0, 0.21, 0), Vector3(0.10, 0.42, 0.10), Color("#2a3036"))
	art.box(Vector3(0, 0.85, 0), Vector3(0.06, 1.65, 0.06), Color("#464d54"))
	art.part("mansard", Vector3(0, 1.68, 0), Vector3(1.38, 0.34, 1.38), ucol)
	for cx: float in [-0.55, 0.55]:
		art.box(Vector3(cx, 0.26, 0), Vector3(0.28, 0.06, 0.28), Color("#6b4a34"))
	art.frame = Transform3D.IDENTITY


static func _add_kiosk(art, pos: Vector3, yaw: float, is_coffee: bool) -> void:
	var accent := Color("#e89a38") if is_coffee else Color("#38a8e8")
	art.frame = Transform3D(Basis(Vector3.UP, yaw), pos)
	art.box(Vector3(0, 0.72, 0), Vector3(1.35, 1.44, 0.96), Color("#28323c"))
	art.part("glass", Vector3(0, 0.84, 0.49), Vector3(1.05, 0.62, 0.05), Color("#589ec2"))
	art.box(Vector3(0, 1.50, 0.08), Vector3(1.48, 0.18, 1.15), accent)
	art.part("city_lamp", Vector3(0, 1.50, 0.66), Vector3(1.24, 0.14, 0.05), Color("#fff0cc"))
	art.frame = Transform3D.IDENTITY


static func _add_bench_and_bollards(art, pos: Vector3, yaw: float) -> void:
	art.frame = Transform3D(Basis(Vector3.UP, yaw), pos)
	art.box(Vector3(0, 0.26, 0), Vector3(1.05, 0.08, 0.34), Color("#7a5236"))
	art.box(Vector3(0, 0.44, -0.14), Vector3(1.05, 0.26, 0.06), Color("#7a5236"))
	for bx: float in [-0.78, 0.78]:
		art.part("round", Vector3(bx, 0.28, 0.35), Vector3(0.14, 0.56, 0.14), Color("#363e46"))
	art.frame = Transform3D.IDENTITY


static func _add_battle_wreck(art, pos: Vector3, yaw: float) -> void:
	art.frame = Transform3D(Basis(Vector3.UP, yaw), pos)
	art.box(Vector3(0, 0.28, 0), Vector3(1.42, 0.46, 0.88), Color("#2b2624"), 0.12)
	art.box(Vector3(0.15, 0.54, 0), Vector3(0.68, 0.28, 0.62), Color("#1e1b1a"), -0.22)
	art.box(Vector3(-0.62, 0.14, 0.42), Vector3(0.54, 0.24, 0.38), Color("#5e5a54"), 0.4)
	art.frame = Transform3D.IDENTITY


static func _add_tactical_post(art, pos: Vector3, with_generator: bool) -> void:
	art.frame = Transform3D(Basis.IDENTITY, pos)
	# FBS concrete blocks + sandbag wall
	art.box(Vector3(-0.35, 0.26, 0.35), Vector3(0.85, 0.52, 0.32), Color("#8c8880"))
	art.box(Vector3(0.42, 0.20, 0.28), Vector3(0.68, 0.40, 0.38), Color("#9e8d6c"))
	# Anti-tank Czech hedgehog
	art.box(Vector3(0.45, 0.38, -0.38), Vector3(0.75, 0.09, 0.09), Color("#3c4046"), 0.78)
	art.box(Vector3(0.45, 0.38, -0.38), Vector3(0.09, 0.75, 0.09), Color("#3c4046"), 0.45)
	if with_generator:
		# Portable field generator + cable spool
		art.box(Vector3(-0.38, 0.34, -0.34), Vector3(0.62, 0.54, 0.46), Color("#345448"))
		art.part("city_lamp", Vector3(-0.38, 0.58, -0.10), Vector3(0.16, 0.10, 0.04), Color("#68f29e"))
		art.part("round", Vector3(0.15, 0.26, -0.45), Vector3(0.42, 0.32, 0.42), Color("#7d5a38"), Vector3(PI * 0.5, 0, 0))
	art.frame = Transform3D.IDENTITY


static func _populate_arbat_unique(art, grid: Node, step: float, half: float, is_safe: Callable, used: Dictionary) -> void:
	# Classic Old Arbat ornate twin-globe Victorian streetlamps along the pedestrian promenade curbs
	for lz: float in [19.8, 26.2]:
		for lx: float in [17.5, 21.0, 26.5, 29.2]:
			var lp := Vector3(lx * step - half, 0.0, lz * step - half)
			art.box(lp + Vector3(0.0, 0.25, 0.0), Vector3(0.32, 0.50, 0.32), Color("#22282e"))
			art.box(lp + Vector3(0.0, 1.65, 0.0), Vector3(0.12, 2.75, 0.12), Color("#1e242a"))
			art.box(lp + Vector3(0.0, 2.96, 0.0), Vector3(0.76, 0.08, 0.10), Color("#1e242a"))
			for gx: float in [-0.36, 0.36]:
				art.part("city_lamp", lp + Vector3(gx, 3.14, 0.0), Vector3(0.24, 0.24, 0.24), Color("#ffd88a"))
			art.part("lamp_pool", lp + Vector3(0.0, 0.05, 0.0), Vector3(4.2, 1.0, 4.2), Color("#ffcf78"))
	# Street-artist wooden easels & souvenir bookstalls on verified safe sidewalk cells
	for ec: Vector2i in [Vector2i(19, 19), Vector2i(26, 26)]:
		if is_safe.call(ec):
			var ep: Vector3 = grid.cell_center(ec)
			art.box(ep + Vector3(-0.35, 0.55, 0.0), Vector3(0.10, 1.15, 0.10), Color("#6e4b30"), 0.12)
			art.box(ep + Vector3(0.35, 0.55, 0.0), Vector3(0.10, 1.15, 0.10), Color("#6e4b30"), -0.12)
			art.box(ep + Vector3(0.0, 0.78, 0.06), Vector3(0.76, 0.58, 0.08), Color("#e8dcc4"))
			art.box(ep + Vector3(0.0, 0.78, 0.11), Vector3(0.62, 0.44, 0.04), Color("#d98a42"))
			used[ec] = true


static func _populate_moscow_city_unique(art, grid: Node, step: float, half: float) -> void:
	# River electric-tram pier on the North embankment (x=18.5, z=21.6)
	var pier := Vector3(18.5 * step - half, 0.0, 21.7 * step - half)
	art.box(pier + Vector3(0, 0.25, 0.6), Vector3(5.2, 0.45, 2.2), Color("#34404e"))
	art.box(pier + Vector3(0, 1.55, 0.2), Vector3(4.6, 0.16, 1.8), Color("#1e78c8"))
	art.part("glass", pier + Vector3(0, 0.92, -0.35), Vector3(4.2, 1.15, 0.08), Color("#58c4e8"))
	art.part("city_lamp", pier + Vector3(0, 1.66, 1.05), Vector3(4.4, 0.10, 0.10), Color("#4fe8ff"))
	# Illuminated media billboards on Federation & Evolution plazas
	for bp: Vector3 in [Vector3(16.5 * step - half, 3.6, 17.5 * step - half), Vector3(31.5 * step - half, 3.6, 17.5 * step - half)]:
		art.box(bp, Vector3(3.4, 1.45, 0.22), Color("#141c26"))
		art.part("city_lamp", bp + Vector3(0, 0, 0.14), Vector3(3.1, 1.15, 0.05), Color("#4fe8ff"))
	# Rooftop helipad rings ('H') on 4 key skyscraper annexes
	for r_i in mini(grid.ruins.size(), 6):
		var rp: Rect2i = grid.ruins[r_i]
		var rc: Vector3 = grid.cell_center(rp.position) + Vector3(rp.size.x - 1, 0, rp.size.y - 1) * step * 0.5
		var top_y := 1.7 + 8.8 + float((rp.position.x * 7 + rp.position.y * 13) % 4) * 1.55 + 1.56
		art.part("city_lamp", Vector3(rc.x, top_y, rc.z), Vector3(2.2, 0.06, 2.2), Color("#ffd27d"))


static func _populate_industrial_unique(art, grid: Node, is_safe: Callable, used: Dictionary, mid: String) -> void:
	# Stacked shipping containers (point 16): organized logistics yards on MKAD, scattered on ZIL factory
	var cont_cols := [Color("#b8382c"), Color("#285c94"), Color("#d48a2e"), Color("#366c4e")]
	if mid == "mkad_highway":
		var yard_spots: Array[Vector2i] = [
			Vector2i(36, 6), Vector2i(40, 6),
			Vector2i(3, 27), Vector2i(6, 27), Vector2i(9, 27),
			Vector2i(36, 27)
		]
		for yi in yard_spots.size():
			var c: Vector2i = yard_spots[yi]
			if not is_safe.call(c):
				continue
			var p: Vector3 = grid.cell_center(c)
			var cc: Color = cont_cols[yi % cont_cols.size()]
			art.box(p + Vector3(0, 0.58, 0), Vector3(1.86, 1.16, 0.92), cc)
			if yi % 2 == 0:
				art.box(p + Vector3(0, 1.74, 0), Vector3(1.86, 1.16, 0.92), cont_cols[(yi + 1) % cont_cols.size()])
			used[c] = true
		# Bright roadside highway gas station ("АЗС") cleanly on the paved MKAD pull-off forecourt (x=4..9, z=15..17)
		var gs: Vector3 = grid.cell_center(Vector2i(7, 15))
		art.box(gs + Vector3(0, 2.65, 0), Vector3(5.4, 0.42, 3.0), Color("#e03c28"))
		art.box(gs + Vector3(0, 2.88, 0), Vector3(5.5, 0.12, 3.1), Color("#f5f2eb"))
		art.part("city_lamp", gs + Vector3(0, 2.40, 0), Vector3(4.9, 0.10, 2.6), Color("#fff2cc"))
		for sx: float in [-2.0, 2.0]:
			art.box(gs + Vector3(sx, 1.3, 0), Vector3(0.30, 2.6, 0.30), Color("#e6e2d8"))
		for px: float in [-0.95, 0.95]:
			art.box(gs + Vector3(px, 0.52, 0), Vector3(0.46, 1.04, 0.36), Color("#d8d4cc"))
			art.part("city_lamp", gs + Vector3(px, 0.72, 0.20), Vector3(0.28, 0.22, 0.04), Color("#4fe8ff"))
		# Small roadside gas-station shop booth behind the canopy at (7, 14)
		var shop_c := Vector2i(7, 14)
		if is_safe.call(shop_c):
			var sp: Vector3 = grid.cell_center(shop_c)
			art.box(sp + Vector3(0, 0.85, 0), Vector3(3.4, 1.70, 1.45), Color("#26303a"))
			art.part("glass", sp + Vector3(0, 0.82, 0.74), Vector3(2.4, 1.05, 0.06), Color("#4f92b8"))
			art.box(sp + Vector3(0, 1.76, 0.04), Vector3(3.55, 0.22, 1.60), Color("#e03c28"))
			art.part("city_lamp", sp + Vector3(0, 1.76, 0.85), Vector3(2.6, 0.12, 0.05), Color("#fff2cc"))
			for ox in [-1, 0, 1]:
				used[Vector2i(7 + ox, 14)] = true
		for gx in range(4, 10):
			for gz in range(14, 18):
				used[Vector2i(gx, gz)] = true
		return
	var placed := 0
	for z in range(4, int(grid.CELLS) - 4, 5):
		for x in range(4, int(grid.CELLS) - 4, 6):
			var c := Vector2i(x, z)
			if placed >= 8 or not is_safe.call(c):
				continue
			var p: Vector3 = grid.cell_center(c)
			var cc: Color = cont_cols[placed % cont_cols.size()]
			art.box(p + Vector3(0, 0.58, 0), Vector3(1.82, 1.16, 0.92), cc)
			if placed % 2 == 0:
				art.box(p + Vector3(0, 1.74, 0), Vector3(1.82, 1.16, 0.92), cont_cols[(placed + 1) % cont_cols.size()], 0.06)
			used[c] = true
			placed += 1
	# ZIL overhead red-oxide industrial steam-pipe gantry spanning the central freight corridor (4.3m clearance)
	if mid == "zil_factory":
		var g_step: float = float(grid.STEP)
		var g_half: float = float(grid.HALF_WORLD)
		var gp := Vector3(24.0 * g_step - g_half, 0.0, 15.5 * g_step - g_half)
		for sx: float in [-4.5, 4.5]:
			art.box(gp + Vector3(sx, 2.25, 0.0), Vector3(0.36, 4.5, 0.42), Color("#464d54"))
		art.box(gp + Vector3(0.0, 4.45, 0.0), Vector3(9.4, 0.36, 0.62), Color("#b84232"))
		art.box(gp + Vector3(0.0, 4.82, -0.18), Vector3(9.4, 0.24, 0.24), Color("#d9a23b"))
		art.part("city_lamp", gp + Vector3(0.0, 4.24, 0.0), Vector3(4.2, 0.08, 0.16), Color("#ffb86c"))
		# Railroad crossing signal posts (светофоры переезда) flanking North (y=12..15) & South (y=30..33) avenues
		for post_spec: Array in [
			[22.85, 11.55, 0.0], [25.15, 11.55, 0.0],
			[22.85, 33.45, PI], [25.15, 33.45, PI]
		]:
			var rp := Vector3(float(post_spec[0]) * g_step - g_half, 0.0, float(post_spec[1]) * g_step - g_half)
			art.frame = Transform3D(Basis(Vector3.UP, float(post_spec[2])), rp)
			art.box(Vector3(0.0, 1.25, 0.0), Vector3(0.11, 2.50, 0.11), Color("#252c34"))
			art.box(Vector3(0.0, 0.14, 0.0), Vector3(0.32, 0.28, 0.32), Color("#6d7278"))
			# St. Andrew's crossbuck (red/white)
			art.part("box", Vector3(0.0, 2.18, 0.07), Vector3(0.68, 0.11, 0.04), Color("#e6e8ec"), Vector3(0.0, 0.0, 0.65))
			art.part("box", Vector3(0.0, 2.18, 0.08), Vector3(0.68, 0.11, 0.04), Color("#d9382c"), Vector3(0.0, 0.0, -0.65))
			# Twin red crossing signal lamps
			art.box(Vector3(0.0, 1.72, 0.06), Vector3(0.56, 0.24, 0.10), Color("#181d22"))
			art.part("city_lamp", Vector3(-0.16, 1.72, 0.12), Vector3(0.13, 0.13, 0.04), Color("#ff3b30"))
			art.part("city_lamp", Vector3(0.16, 1.72, 0.12), Vector3(0.13, 0.13, 0.04), Color("#ff3b30"))
			art.frame = Transform3D.IDENTITY


static func _populate_park_unique(art, grid: Node, step: float, half: float, is_safe: Callable, used: Dictionary, mid: String) -> void:
	# Ornamental stone flowerbeds & festive park banners strictly on verified TILE_ASH lawn cells
	for pc: Vector2i in [Vector2i(15, 18), Vector2i(30, 27)]:
		if is_safe.call(pc):
			var fp: Vector3 = grid.cell_center(pc)
			art.part("round", fp + Vector3(0, 0.24, 0), Vector3(1.55, 0.48, 1.55), Color("#c9bba3"))
			art.part("round", fp + Vector3(0, 0.56, 0), Vector3(1.18, 0.26, 1.18), Color("#467a38"))
			art.part("city_lamp", fp + Vector3(0, 0.74, 0), Vector3(0.42, 0.20, 0.42), Color("#f5c258"))
			used[pc] = true
	# Festive park banners along alleys
	for bx in [16, 20, 28, 31]:
		var c := Vector2i(bx, 18)
		if is_safe.call(c):
			var bp: Vector3 = grid.cell_center(c)
			art.box(bp + Vector3(0, 1.8, 0), Vector3(0.10, 3.6, 0.10), Color("#d8ccb4"))
			art.part("city_lamp", bp + Vector3(0.38, 2.9, 0), Vector3(0.68, 0.95, 0.06), Color("#f5c258"))
			used[c] = true
	if mid == "vdnh_park":
		# Kosmos-66 Substation telemetry transformer & radar dish on solid south apron of Vostok rocket facing (30, 20)
		var kp := Vector3(30.5 * step - half, 0.0, 18.6 * step - half)
		art.box(kp + Vector3(0.0, 0.72, 0.0), Vector3(1.55, 1.44, 0.92), Color("#26343c"))
		art.box(kp + Vector3(0.0, 1.52, 0.0), Vector3(1.62, 0.16, 0.98), Color("#d9a23b"))
		art.part("city_lamp", kp + Vector3(0.0, 0.96, 0.49), Vector3(1.10, 0.44, 0.06), Color("#4ef2e0"))
		art.box(kp + Vector3(0.42, 2.15, -0.10), Vector3(0.12, 1.15, 0.12), Color("#7a8692"))
		art.part("city_lamp", kp + Vector3(0.42, 2.75, -0.10), Vector3(0.26, 0.26, 0.26), Color("#4ef2e0"))
		var pad_p: Vector3 = grid.cell_center(Vector2i(30, 20))
		art.part("lamp_pool", pad_p + Vector3(0.0, 0.05, 0.0), Vector3(5.2, 1.0, 4.2), Color("#4ef2e0"))
	elif mid == "msu_hills":
		# Classic cast-iron Moscow twin-globe boulevard lanterns framing University Square & Overlook Promenade
		for lc: Vector2i in [Vector2i(16, 21), Vector2i(19, 21), Vector2i(16, 26), Vector2i(19, 26), Vector2i(27, 26), Vector2i(30, 26)]:
			if not is_safe.call(lc):
				continue
			var lp: Vector3 = grid.cell_center(lc)
			art.part("round", lp + Vector3(0.0, 0.18, 0.0), Vector3(0.26, 0.36, 0.26), Color("#222830"))
			art.part("round", lp + Vector3(0.0, 1.65, 0.0), Vector3(0.09, 2.80, 0.09), Color("#222830"))
			art.box(lp + Vector3(0.0, 2.98, 0.0), Vector3(0.84, 0.07, 0.07), Color("#222830"))
			for ox: float in [-0.36, 0.36]:
				art.part("city_lamp", lp + Vector3(ox, 3.16, 0.0), Vector3(0.22, 0.22, 0.22), Color("#ffd882"))
			art.part("lamp_pool", lp + Vector3(0.0, 0.05, 0.0), Vector3(3.6, 1.0, 3.6), Color("#ffd278"))
			used[lc] = true


static func _populate_kremlin_unique(art, _grid: Node, step: float, half: float) -> void:
	# Red Square parade grandstands flanking the central cobblestone plaza + holographic RKN shields (point 18)
	for sx: float in [14.6, 33.4]:
		var gp := Vector3(sx * step - half, 0.0, 28.0 * step - half)
		for tier in 3:
			var t_off := (float(tier) * 0.55) * (-1.0 if sx < 24.0 else 1.0)
			art.box(gp + Vector3(t_off, 0.35 + float(tier) * 0.45, 0), Vector3(0.68, 0.70 + float(tier) * 0.90, 9.5), Color("#6e5b54"))
		art.box(gp + Vector3(0, 0.22, 0), Vector3(2.2, 0.44, 10.2), Color("#8f2f25"))
	# Kremlin merlon wall segments guarding the East & West borders of the North Kremlin plaza
	for wx: float in [13.5, 34.5]:
		var wp := Vector3(wx * step - half, 0.0, 4.5 * step - half)
		art.box(wp + Vector3(0, 1.1, 0), Vector3(1.1, 2.2, 8.5), Color("#852e26"))
		for mz in range(-3, 4):
			art.box(wp + Vector3(0, 2.45, float(mz) * 1.2), Vector3(1.15, 0.55, 0.62), Color("#8f2f25"))
	# Holographic RKN warning pylons before the 3 fortification bars
	for hx: float in [16.8, 31.2]:
		var hp := Vector3(hx * step - half, 0.0, 20.5 * step - half)
		art.box(hp + Vector3(0, 0.55, 0), Vector3(0.65, 1.1, 0.65), Color("#26222c"))
		art.part("city_lamp", hp + Vector3(0, 2.15, 0), Vector3(1.65, 1.85, 0.08), Color("#ff3888"))


static func _populate_courtyards(art, grid: Node, mid: String, is_safe: Callable, has_wall_clearance: Callable, used: Dictionary) -> void:
	var is_ind := mid in ["zil_factory", "mkad_highway"]
	# Courtyard Transformer Substations ("ТП Мосэнерго") / Industrial Utility Kiosks in outer quarters
	var sub_spots: Array[Vector2i] = [Vector2i(40, 5), Vector2i(5, 39), Vector2i(23, 8), Vector2i(22, 39)]
	for si in sub_spots.size():
		var sc: Vector2i = sub_spots[si]
		if not is_safe.call(sc) or not has_wall_clearance.call(sc):
			continue
		var p: Vector3 = grid.cell_center(sc)
		art.frame = Transform3D(Basis(Vector3.UP, PI * 0.5 if si % 2 == 1 else 0.0), p)
		art.box(Vector3(0.0, 0.78, 0.0), Vector3(1.48, 1.56, 1.12), Color("#a89d8a") if not is_ind else Color("#525a62"))
		art.box(Vector3(0.0, 1.62, 0.0), Vector3(1.58, 0.14, 1.22), Color("#464e56"))
		art.box(Vector3(-0.32, 0.68, 0.57), Vector3(0.46, 1.16, 0.05), Color("#36424a"))
		art.box(Vector3(0.32, 0.68, 0.57), Vector3(0.46, 1.16, 0.05), Color("#36424a"))
		art.part("city_lamp", Vector3(0.0, 1.38, 0.58), Vector3(0.36, 0.14, 0.04), Color("#f2c84b"))
		art.frame = Transform3D.IDENTITY
		used[sc] = true

	# Warm courtyard lamp posts + wooden pergola/benches (residential/park) or pipe-racks (industrial)
	var yard_spots: Array[Vector2i] = [
		Vector2i(41, 6), Vector2i(39, 8), Vector2i(5, 39), Vector2i(8, 39),
		Vector2i(8, 22), Vector2i(40, 21), Vector2i(23, 39)
	]
	if mid == "kremlin_finale":
		yard_spots.append(Vector2i(6, 5))
		yard_spots.append(Vector2i(5, 6))
	for yi in yard_spots.size():
		var yc: Vector2i = yard_spots[yi]
		if not is_safe.call(yc) or not has_wall_clearance.call(yc):
			continue
		var yp: Vector3 = grid.cell_center(yc)
		if is_ind:
			# Industrial cable reel + hazard crate stack + yard floodlight
			art.box(yp + Vector3(-0.35, 0.34, 0.0), Vector3(0.72, 0.68, 0.72), Color("#6d553a"))
			art.part("round", yp + Vector3(0.38, 0.38, 0.18), Vector3(0.62, 0.42, 0.62), Color("#8c6840"), Vector3(PI * 0.5, 0.0, 0.0))
			art.box(yp + Vector3(0.0, 1.55, -0.48), Vector3(0.10, 3.1, 0.10), Color("#384048"))
			art.part("city_lamp", yp + Vector3(0.0, 3.12, -0.32), Vector3(0.42, 0.14, 0.18), Color("#ffcb78"))
			art.part("lamp_pool", yp + Vector3(0.0, 0.05, 0.0), Vector3(4.0, 1.0, 4.0), Color("#ffcb78"))
		else:
			if yi % 2 == 0:
				# Cozy Moscow courtyard wooden gazebo / pergola + bench
				art.frame = Transform3D(Basis.IDENTITY, yp)
				for gx: float in [-0.62, 0.62]:
					for gz: float in [-0.52, 0.52]:
						art.box(Vector3(gx, 0.78, gz), Vector3(0.10, 1.56, 0.10), Color("#5c402c"))
				art.box(Vector3(0.0, 1.62, 0.0), Vector3(1.52, 0.14, 1.32), Color("#36664a"))
				art.box(Vector3(0.0, 0.32, 0.0), Vector3(0.95, 0.10, 0.36), Color("#8a5c3c"))
				art.frame = Transform3D.IDENTITY
			else:
				# Courtyard lantern + planter bed
				art.box(yp + Vector3(-0.38, 1.45, 0.0), Vector3(0.10, 2.9, 0.10), Color("#242c34"))
				art.part("city_lamp", yp + Vector3(-0.38, 2.95, 0.0), Vector3(0.24, 0.24, 0.24), Color("#ffd88a"))
				art.part("lamp_pool", yp + Vector3(0.0, 0.05, 0.0), Vector3(3.8, 1.0, 3.8), Color("#ffd482"))
				art.box(yp + Vector3(0.35, 0.22, 0.18), Vector3(0.82, 0.44, 0.82), Color("#8f887d"))
				art.box(yp + Vector3(0.35, 0.52, 0.18), Vector3(0.64, 0.26, 0.64), Color("#46783a"))
		used[yc] = true


static func _spawn_sky_searchlights(parent: Node3D, grid: Node, mid: String) -> void:
	var holder := Node3D.new()
	holder.name = "SkySearchlights"
	var step: float = float(grid.STEP)
	var half: float = float(grid.HALF_WORLD)
	var spots: Array = (
		[Vector2(18, 5), Vector2(30, 5), Vector2(10, 21), Vector2(38, 21)] if mid == "kremlin_finale"
		else ([Vector2(16, 15), Vector2(31, 15), Vector2(16, 30), Vector2(31, 30)] if mid == "moscow_city"
		else [Vector2(15, 16), Vector2(31, 16), Vector2(21, 29)])
	)
	var beam_col := Color("#ff5c98") if mid == "kremlin_finale" else (Color("#5ef0ff") if mid == "moscow_city" else Color("#66f2a1"))
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform vec3 beam_color = vec3(0.35, 0.92, 1.0);
uniform float intensity = 0.42;
void fragment() {
	float edge = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.6);
	float v_fade = smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.18, UV.y);
	ALBEDO = beam_color;
	ALPHA = edge * v_fade * intensity;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("beam_color", Vector3(beam_col.r, beam_col.g, beam_col.b))
	mat.set_shader_parameter("intensity", 0.44 if mid == "kremlin_finale" else (0.24 if mid == "ostankino" else 0.34))
	var cone := CylinderMesh.new()
	cone.top_radius = 1.9
	cone.bottom_radius = 0.16
	cone.height = 28.0
	cone.radial_segments = 16
	cone.cap_top = false
	cone.cap_bottom = false
	for i in spots.size():
		var sp: Vector2 = spots[i]
		var pivot := Node3D.new()
		pivot.name = "Searchlight_%d" % i
		pivot.position = Vector3(sp.x * step - half, 0.5, sp.y * step - half)
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.material_override = mat
		mi.position = Vector3(0, 14.0, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mi)
		holder.add_child(pivot)
	var scr := GDScript.new()
	scr.source_code = """extends Node3D
var t := 0.0
func _process(dt: float) -> void:
	t += dt
	for i in get_child_count():
		var p := get_child(i) as Node3D
		if p != null:
			p.rotation.x = sin(t * (0.45 + float(i) * 0.09) + float(i) * 1.7) * 0.34
			p.rotation.z = cos(t * (0.38 + float(i) * 0.07) + float(i) * 2.3) * 0.34
"""
	scr.reload()
	holder.set_script(scr)
	parent.add_child(holder)


static func _spawn_led_media(art, parent: Node3D, grid: Node, mid: String, used: Dictionary, is_safe_sidewalk: Callable) -> void:
	const LED_ATLAS_PATH := "res://assets/textures/moscow_led_ads.png"
	if not ResourceLoader.exists(LED_ATLAS_PATH):
		return
	var tex := load(LED_ATLAS_PATH) as Texture2D
	if tex == null:
		return

	var step: float = float(grid.STEP)
	var half: float = float(grid.HALF_WORLD)
	var xforms: Array[Transform3D] = []
	var colors: PackedColorArray = PackedColorArray()

	# A. Clean, restrained architectural media facades (only on modern/cyber/industrial tall facades, respecting building rotation!)
	var max_facades := 3 if mid in ["moscow_city", "ostankino"] else (2 if mid in ["kremlin_finale", "mkad_highway"] else (1 if mid == "zil_factory" else 0))
	var added_f := 0
	if max_facades > 0 and not grid.ruins.is_empty():
		for r_i in range(0, grid.ruins.size(), maxi(1, grid.ruins.size() / maxi(1, max_facades))):
			if added_f >= max_facades:
				break
			var plot: Rect2i = grid.ruins[r_i]
			var seed_v := plot.position.x * 7 + plot.position.y * 13
			var rc: Vector3 = grid.cell_center(plot.position) + Vector3(plot.size.x - 1, 0, plot.size.y - 1) * step * 0.5
			var rotated := plot.size.y > plot.size.x
			var w := maxf(float(plot.size.x), float(plot.size.y)) * step * 0.86
			var d := minf(float(plot.size.x), float(plot.size.y)) * step * 0.82
			var wx := d if rotated else w
			var wz := w if rotated else d

			var phase_r := fposmod(float(added_f) * 0.31 + (0.5 if mid == "kremlin_finale" else 0.0), 1.0)
			var phase_g := 0.35 + float(added_f % 3) * 0.22
			if mid == "moscow_city":
				# Flush architectural media screen inset cleanly within South (+Z) glass wall of skyscraper shaft
				var h := 8.8 + float(seed_v % 4) * 1.55
				var fw := wx * 0.62
				var fh := 2.4
				var fy := 1.7 + h * 0.56
				var fz := rc.z + wz * 0.42 + 0.09
				var span_x := clampf((fw / fh) / 4.0, 0.15, 1.0)
				art.box(Vector3(rc.x, fy, fz - 0.04), Vector3(fw + 0.14, fh + 0.14, 0.08), Color("#10151c"))
				xforms.append(Transform3D(Basis.from_scale(Vector3(fw, fh, 1.0)), Vector3(rc.x, fy, fz + 0.02)))
				colors.append(Color(phase_r, phase_g, span_x, 1.0))
			elif mid == "zil_factory":
				# Low brick ZIL factory hall (1.9..2.2m tall) — mount compact media board safely below eaves
				var fw := clampf(wx * 0.56, 1.6, 2.6)
				var fh := 0.74
				var fy := 1.25
				var fz := rc.z + wz * 0.50 + 0.10
				var span_x := clampf((fw / fh) / 4.0, 0.15, 1.0)
				art.box(Vector3(rc.x, fy, fz - 0.04), Vector3(fw + 0.12, fh + 0.12, 0.08), Color("#12171e"))
				xforms.append(Transform3D(Basis.from_scale(Vector3(fw, fh, 1.0)), Vector3(rc.x, fy, fz + 0.02)))
				colors.append(Color(phase_r, phase_g, span_x, 1.0))
			else:
				# Clean facade media board mounted flush on front (+Z) facade below roofline
				var fw := clampf(wx * 0.62, 1.8, 3.4)
				var fh := 1.18
				var fy := 2.45
				var fz := rc.z + wz * 0.50 + 0.10
				var span_x := clampf((fw / fh) / 4.0, 0.15, 1.0)
				art.box(Vector3(rc.x, fy, fz - 0.04), Vector3(fw + 0.14, fh + 0.14, 0.08), Color("#12171e"))
				xforms.append(Transform3D(Basis.from_scale(Vector3(fw, fh, 1.0)), Vector3(rc.x, fy, fz + 0.02)))
				colors.append(Color(phase_r, phase_g, span_x, 1.0))
			if "led_facade_ruins" in grid:
				(grid.led_facade_ruins as Dictionary)[r_i] = true
			added_f += 1

	# B. Signature Moscow-City L-shaped corner 3D media pavilion (like Afimall/City corner LED cube!)
	if mid == "moscow_city":
		var cp := Vector3(19.6 * step - half, 0.0, 13.8 * step - half)
		# Glazed ground floor + matte black upper L-corner media cube
		art.box(cp + Vector3(0, 0.85, 0), Vector3(2.2, 1.7, 2.2), Color("#141a22"))
		art.part("glass", cp + Vector3(0, 0.85, 0), Vector3(2.26, 1.45, 2.26), Color("#387ca6"))
		art.box(cp + Vector3(0, 2.85, 0), Vector3(2.32, 2.3, 2.32), Color("#0f141b"))
		# Two seamless perpendicular LED faces wrapping the South (+Z) and East (+X) corner
		var cube_span := clampf((2.18 / 2.08) / 4.0, 0.15, 1.0)
		xforms.append(Transform3D(Basis.from_scale(Vector3(2.18, 2.08, 1.0)), cp + Vector3(0.0, 2.85, 1.18)))
		colors.append(Color(0.0, 0.45, cube_span, 1.0))
		xforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(2.18, 2.08, 1.0)), cp + Vector3(1.18, 2.85, 0.0)))
		colors.append(Color(cube_span, 0.45, cube_span, 1.0))

	# C. Sleek freestanding vertical Moscow cityformat LED pylons (max 3 per map, omitted on MKAD motorway)
	var street_added := 0
	if mid != "mkad_highway":
		for z in range(6, int(grid.CELLS) - 6, 7):
			for x in range(6, int(grid.CELLS) - 6, 8):
				if street_added >= 3:
					break
				var c := Vector2i(x, z)
				if not is_safe_sidewalk.call(c):
					continue
				# Guarantee 2-cell clearance from any building/ruin/landmark so a pylon can NEVER clip a wall
				var clear_bldg := true
				for dz in range(-2, 3):
					for dx in range(-2, 3):
						var nc := c + Vector2i(dx, dz)
						if grid.is_inside(nc) and int(grid.kind_at(nc)) == TILE_RUBBLE:
							clear_bldg = false
							break
					if not clear_bldg:
						break
				if not clear_bldg:
					continue
				var adj_road := (
					int(grid.kind_at(c + Vector2i.LEFT)) == TILE_ROAD or int(grid.kind_at(c + Vector2i.RIGHT)) == TILE_ROAD
					or int(grid.kind_at(c + Vector2i.UP)) == TILE_ROAD or int(grid.kind_at(c + Vector2i.DOWN)) == TILE_ROAD
				)
				if not adj_road:
					continue
				var p: Vector3 = grid.cell_center(c)
				var syaw := 0.0 if (street_added % 2 == 0) else PI * 0.25
				art.frame = Transform3D(Basis(Vector3.UP, syaw), p)
				# Matte black plinth + sleek vertical bezel (like Moscow-City digital cityformat!)
				art.box(Vector3(0, 0.42, 0), Vector3(1.22, 0.84, 0.36), Color("#10141a"))
				art.box(Vector3(0, 1.78, -0.02), Vector3(1.22, 1.92, 0.20), Color("#0c1015"))
				art.frame = Transform3D.IDENTITY
				var fwd := Vector3(sin(syaw), 0.0, cos(syaw))
				var pylon_span := clampf((1.06 / 1.74) / 4.0, 0.15, 1.0)
				xforms.append(Transform3D(Basis(Vector3.UP, syaw) * Basis.from_scale(Vector3(1.06, 1.74, 1.0)), p + Vector3(0, 1.78, 0) + fwd * 0.10))
				colors.append(Color(fposmod(float(street_added) * 0.33 + 0.15, 1.0), 0.48, pylon_span, 1.0))
				used[c] = true
				street_added += 1

	if xforms.is_empty():
		return

	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/led_screen.gdshader")
	mat.set_shader_parameter("ad_atlas", tex)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.name = "DynamicLEDScreens"
	node.multimesh = mm
	var spans: Array[float] = []
	for c_i in colors.size():
		spans.append(colors[c_i].b)
	node.set_meta("led_spans", spans)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
