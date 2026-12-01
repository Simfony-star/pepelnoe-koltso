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
	var used: Dictionary = {}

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

			# Intersection corner -> Traffic Light (point 2)
			if road_adj >= 2 and light_cnt < 14 and h % 3 == 0:
				_add_traffic_light(art, pos, road_yaw, (x + z) % 2 == 0)
				used[c] = true
				light_cnt += 1
				continue

			# Sidewalk next to straight road
			if road_adj == 1:
				if stop_cnt < 4 and h % 47 == 5:
					# "Московский транспорт" bus stop + scooter parking rack (point 4)
					_add_bus_stop_and_scooters(art, pos, road_yaw)
					used[c] = true
					stop_cnt += 1
				elif car_cnt < 10 and h % 31 == 7:
					# Parked yellow Moscow taxi or civilian sedan (point 3)
					_add_parked_car(art, pos, road_yaw, (h % 2 == 0))
					used[c] = true
					car_cnt += 1
				elif cafe_cnt < 5 and mid in ["arbat", "vdnh_park", "msu_hills", "kremlin_finale"] and h % 37 == 11:
					# Street cafe umbrella table OR illuminated coffee/print kiosk (points 6 & 8)
					if cafe_cnt % 2 == 0:
						_add_street_cafe(art, pos, h)
					else:
						_add_kiosk(art, pos, road_yaw, h % 3 == 0)
					used[c] = true
					cafe_cnt += 1
				elif bench_cnt < 14 and h % 19 == 3:
					# Sidewalk bench, trash bin & bollards (point 7)
					_add_bench_and_bollards(art, pos, road_yaw)
					used[c] = true
					bench_cnt += 1
				elif wreck_cnt < 5 and h % 53 == 17:
					# Battle-scarred burnt wreck / rubble barricade on neutral curb (point 13)
					_add_battle_wreck(art, pos, road_yaw + 0.35)
					used[c] = true
					wreck_cnt += 1

	# 2. Tactical checkpoints, FBS blocks, sandbags, cable spools & field generators near capture points (points 11, 12, 14)
	for m_i in grid.metro_cells.size():
		var mc: Vector2i = grid.metro_cells[m_i]
		var mp: Vector3 = grid.cell_center(mc)
		# Flagpole next to capture node
		art.box(mp + Vector3(1.15, 1.55, -1.15), Vector3(0.08, 3.1, 0.08), Color("#7d8792"))
		art.part("city_lamp", mp + Vector3(1.52, 2.75, -1.15), Vector3(0.72, 0.44, 0.05), Color("#4fe8ff") if m_i % 2 == 0 else Color("#ffd27d"))
		# Sandbag arcs, FBS concrete blocks & field generator/cable spool on adjacent walkable spots
		for off: Vector2i in [Vector2i(-2, 1), Vector2i(2, -1)]:
			var sc := mc + off
			if is_safe_sidewalk.call(sc):
				_add_tactical_post(art, grid.cell_center(sc), off.x > 0)
				used[sc] = true

	# 3. Biome-unique signature props (points 15, 16, 17, 18)
	match mid:
		"moscow_city":
			_populate_moscow_city_unique(art, grid, step, half)
		"zil_factory", "mkad_highway":
			_populate_industrial_unique(art, grid, is_safe_sidewalk, used, mid)
		"vdnh_park", "msu_hills":
			_populate_park_unique(art, grid, step, half, is_safe_sidewalk, used, mid)
		"kremlin_finale":
			_populate_kremlin_unique(art, grid, step, half)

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
	var civ_cols: Array[Color] = [Color("#cfd6de"), Color("#2c3846"), Color("#7d2e2e"), Color("#34546b")]
	var col: Color = Color("#f2c428") if is_taxi else civ_cols[posmod(int(pos.x * 7 + pos.z * 13), 4)]
	art.frame = Transform3D(Basis(Vector3.UP, yaw), pos)
	art.box(Vector3(0, 0.34, 0), Vector3(1.52, 0.42, 0.78), col)
	art.box(Vector3(-0.08, 0.68, 0), Vector3(0.84, 0.32, 0.68), col.darkened(0.08))
	art.part("glass", Vector3(-0.08, 0.69, 0), Vector3(0.88, 0.24, 0.71), Color("#1f3444"))
	if is_taxi:
		art.part("city_lamp", Vector3(-0.08, 0.89, 0), Vector3(0.26, 0.10, 0.16), Color("#ffcf44"))
	for wx: float in [-0.48, 0.48]:
		for wz: float in [-0.39, 0.39]:
			art.part("round", Vector3(wx, 0.17, wz), Vector3(0.30, 0.14, 0.30), Color("#1a1d21"), Vector3(PI * 0.5, 0, 0))
	art.part("city_lamp", Vector3(0.77, 0.36, -0.24), Vector3(0.04, 0.10, 0.14), Color("#fff0cc"))
	art.part("city_lamp", Vector3(0.77, 0.36, 0.24), Vector3(0.04, 0.10, 0.14), Color("#fff0cc"))
	art.frame = Transform3D.IDENTITY


static func _add_bus_stop_and_scooters(art, pos: Vector3, yaw: float) -> void:
	art.frame = Transform3D(Basis(Vector3.UP, yaw), pos)
	# Blue "Московский транспорт" shelter
	art.box(Vector3(0, 1.32, 0), Vector3(1.65, 0.12, 0.78), Color("#1b6ec2"))
	art.box(Vector3(-0.76, 0.66, -0.32), Vector3(0.09, 1.32, 0.09), Color("#25303c"))
	art.box(Vector3(0.76, 0.66, -0.32), Vector3(0.09, 1.32, 0.09), Color("#25303c"))
	art.part("glass", Vector3(0, 0.68, -0.32), Vector3(1.46, 1.12, 0.05), Color("#4688ab"))
	art.part("city_lamp", Vector3(0.68, 0.92, -0.22), Vector3(0.24, 0.42, 0.08), Color("#5ef0ff"))
	# 3 parked e-scooters next to the stop
	for si in 3:
		var sx := -0.45 + float(si) * 0.45
		art.box(Vector3(sx, 0.10, 0.42), Vector3(0.12, 0.06, 0.46), Color("#2be0c8"))
		art.box(Vector3(sx, 0.36, 0.58), Vector3(0.06, 0.52, 0.06), Color("#222a32"))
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
	# Stacked shipping containers & tank cars (point 16)
	var cont_cols := [Color("#b8382c"), Color("#285c94"), Color("#d48a2e"), Color("#366c4e")]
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
	if mid == "mkad_highway":
		# Bright highway gas station canopy
		var gs: Vector3 = grid.cell_center(Vector2i(16, 17))
		art.box(gs + Vector3(0, 2.65, 0), Vector3(5.6, 0.42, 3.6), Color("#e03c28"))
		art.part("city_lamp", gs + Vector3(0, 2.40, 0), Vector3(5.2, 0.10, 3.2), Color("#fff2cc"))
		for sx: float in [-2.2, 2.2]:
			art.box(gs + Vector3(sx, 1.3, 0), Vector3(0.32, 2.6, 0.32), Color("#e6e2d8"))


static func _populate_park_unique(art, grid: Node, step: float, half: float, is_safe: Callable, used: Dictionary, mid: String) -> void:
	# Grand multi-tier turquoise fountain + festive banners & garden pergolas (point 17)
	var fc := Vector3(24.0 * step - half, 0.0, (23.5 if mid == "vdnh_park" else 24.0) * step - half)
	art.part("round", fc + Vector3(0, 0.28, 0), Vector3(4.2, 0.56, 4.2), Color("#c9bba3"))
	art.part("city_lamp", fc + Vector3(0, 0.58, 0), Vector3(3.6, 0.08, 3.6), Color("#3ee8dc"))
	art.part("round", fc + Vector3(0, 1.15, 0), Vector3(1.8, 1.1, 1.8), Color("#dba944"))
	art.part("city_lamp", fc + Vector3(0, 1.85, 0), Vector3(0.55, 0.55, 0.55), Color("#8ef8ff"))
	# Festive park banners along alleys
	for bx in [16, 20, 28, 32]:
		var c := Vector2i(bx, 18)
		if is_safe.call(c):
			var bp: Vector3 = grid.cell_center(c)
			art.box(bp + Vector3(0, 1.8, 0), Vector3(0.10, 3.6, 0.10), Color("#d8ccb4"))
			art.part("city_lamp", bp + Vector3(0.38, 2.9, 0), Vector3(0.68, 0.95, 0.06), Color("#f5c258"))
			used[c] = true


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


static func _spawn_sky_searchlights(parent: Node3D, grid: Node, mid: String) -> void:
	var holder := Node3D.new()
	holder.name = "SkySearchlights"
	var step: float = float(grid.STEP)
	var half: float = float(grid.HALF_WORLD)
	var spots: Array = (
		[Vector2(18, 5), Vector2(30, 5), Vector2(10, 21), Vector2(38, 21)] if mid == "kremlin_finale"
		else ([Vector2(16, 15), Vector2(31, 15), Vector2(16, 30), Vector2(31, 30)] if mid == "moscow_city"
		else [Vector2(24, 14), Vector2(14, 28), Vector2(34, 28)])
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
	mat.set_shader_parameter("intensity", 0.46 if mid == "kremlin_finale" else 0.36)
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
	var xforms: Array[Transform3D] = []
	var colors: PackedColorArray = PackedColorArray()

	# A. Rooftop Illuminated LED Constructions + Facade Media Screens on building ruins
	var max_ruin_leds := 12 if mid == "moscow_city" else (8 if mid in ["arbat", "ostankino", "kremlin_finale", "mkad_highway"] else 5)
	var added_r := 0
	for r_i in grid.ruins.size():
		if added_r >= max_ruin_leds:
			break
		if mid != "moscow_city" and r_i % 2 != 0:
			continue
		var plot: Rect2i = grid.ruins[r_i]
		var seed_v := plot.position.x * 7 + plot.position.y * 13
		var rc: Vector3 = grid.cell_center(plot.position) + Vector3(plot.size.x - 1, 0, plot.size.y - 1) * step * 0.5
		var w := maxf(float(plot.size.x), float(plot.size.y)) * step * 0.86
		var d := minf(float(plot.size.x), float(plot.size.y)) * step * 0.82

		var roof_y := 4.4
		if mid == "moscow_city":
			roof_y = 1.7 + 8.8 + float(seed_v % 4) * 1.55 + 1.55
		elif mid == "ostankino":
			roof_y = 3.6 + float(seed_v % 2) * 1.2 + 0.36
		elif mid == "kremlin_finale":
			roof_y = float(3 + (seed_v % 2)) * 1.55 + 1.26

		var phase_c := Color(fposmod(float(added_r) * 0.27 + (0.5 if mid == "kremlin_finale" else 0.0), 1.0), 0.25 + float(added_r % 4) * 0.22, 0.0, 1.0)
		var face_east := (added_r % 3 == 1)
		var yaw := PI * 0.5 if face_east else 0.0

		# 1) Rooftop steel truss frame + illuminated wide LED billboard facing camera (+Z or +X)
		var bw := clampf(w * 0.88, 3.2, 4.8)
		var bh := 1.45
		var by := roof_y + bh * 0.5 + 0.42
		art.frame = Transform3D(Basis(Vector3.UP, yaw), Vector3(rc.x, 0.0, rc.z))
		for sx: float in [-bw * 0.34, bw * 0.34]:
			art.box(Vector3(sx, roof_y + 0.35, 0.0), Vector3(0.14, 0.72, 0.14), Color("#252d36"))
		art.box(Vector3(0.0, by, -0.09), Vector3(bw + 0.20, bh + 0.18, 0.16), Color("#181e26"))
		art.frame = Transform3D.IDENTITY

		var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(bw, bh, 1.0)), Vector3(rc.x, by, rc.z) + Vector3(0.04 if face_east else 0.0, 0.0, 0.0 if face_east else 0.04))
		xforms.append(xf)
		colors.append(phase_c)

		# 2) Facade Media Screen mounted directly on South (+Z) wall of tall City / Ostankino / Kremlin / Arbat buildings
		if mid in ["moscow_city", "ostankino", "kremlin_finale", "arbat"] and added_r < 8:
			var fw := clampf(w * 0.76, 2.8, 4.2)
			var fh := 1.55 if mid == "moscow_city" else 1.25
			var fy := (roof_y * 0.54) if mid == "moscow_city" else (roof_y * 0.62)
			var fz := rc.z + (d * 0.44 if mid == "moscow_city" else d * 0.52) + 0.14
			art.box(Vector3(rc.x, fy, fz - 0.07), Vector3(fw + 0.16, fh + 0.14, 0.12), Color("#151a22"))
			xforms.append(Transform3D(Basis.from_scale(Vector3(fw, fh, 1.0)), Vector3(rc.x, fy, fz + 0.02)))
			colors.append(Color(fposmod(phase_c.r + 0.25, 1.0), 0.65, 0.0, 1.0))
		added_r += 1

	# B. Freestanding Street LED Supersite Billboards along main avenues
	var street_added := 0
	for z in range(5, int(grid.CELLS) - 5, 4):
		for x in range(5, int(grid.CELLS) - 5, 5):
			if street_added >= 5:
				break
			var c := Vector2i(x, z)
			if not is_safe_sidewalk.call(c):
				continue
			var adj_road := (
				int(grid.kind_at(c + Vector2i.LEFT)) == TILE_ROAD or int(grid.kind_at(c + Vector2i.RIGHT)) == TILE_ROAD
				or int(grid.kind_at(c + Vector2i.UP)) == TILE_ROAD or int(grid.kind_at(c + Vector2i.DOWN)) == TILE_ROAD
			)
			if not adj_road:
				continue
			var p: Vector3 = grid.cell_center(c)
			var syaw := PI * 0.25 if (street_added % 2 == 0) else 0.0
			art.frame = Transform3D(Basis(Vector3.UP, syaw), p)
			art.box(Vector3(0, 1.35, 0), Vector3(0.24, 2.7, 0.24), Color("#26303c"))
			art.box(Vector3(0, 3.15, -0.10), Vector3(3.35, 1.38, 0.18), Color("#161d26"))
			art.frame = Transform3D.IDENTITY
			var fwd := Vector3(sin(syaw), 0.0, cos(syaw))
			xforms.append(Transform3D(Basis(Vector3.UP, syaw) * Basis.from_scale(Vector3(3.15, 1.22, 1.0)), p + Vector3(0, 3.15, 0) + fwd * 0.02))
			colors.append(Color(fposmod(float(street_added) * 0.31, 1.0), 0.55, 0.0, 1.0))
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
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
