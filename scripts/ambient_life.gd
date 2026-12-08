extends Node3D

# Lightweight interactive ambient life for Moscow maps:
#  - Peaceful yellow-striped delivery rovers, civilians (babushka/hipster/janitor),
#    underground metro workers & rats, and pecking pigeon flocks.
#  - Zero selection rings, zero HP bars, zero pathing collision.
#  - Reacts to nearby units, explosions, heavy vehicle trample, and LMB Easter-egg clicks.

const HEAVY_VEHICLES := ["buggy", "neuro", "apc", "craft", "carrier", "howitzer", "eva_mech", "mammoth_zhek", "gendo_mech"]
const ROVER_CALM_LINES := [
	"Заказ #4821: остывающий тыквенный раф",
	"Маршрут: Патрики — Сити, без пробок!",
	"Поставьте 5 звёзд, я старался…",
	"Перехожу по зебре… ну почти"
]
const ROVER_FLEE_LINES := [
	"Я на заказе, не стреляйте!",
	"Том-ям остывает, расступитесь!",
	"Перестраиваю маршрут через двор!",
	"Осторожнее, там роллы Филадельфия!"
]
const POLICE_LINE := "Я сейчас вызову полицию!"
const SWAN_CALM_LINES := [
	"Га-га! Багет без глютена принесли?",
	"Тише, мы на Патриках, ведите себя прилично!",
	"Пруд наш, плывите на Чистые!",
	"Осторожнее, Аннушка уже с маслом!"
]
const SWAN_STARTLE_LINES := [
	"Кря-га!! Волну не поднимайте, ироды!",
	"Пернатый патруль отходит к причалу!"
]
const CROC_CALM_LINES := [
	"Клац-клац! Гена на дежурстве по коллектору!",
	"Говорили же — не смывайте рептилий в раковину…",
	"Мосводоканал одобрил, я тут сантехник",
	"Пальцы в воду не совать — откушу вместе с вайфаем!"
]
const CROC_STARTLE_LINES := [
	"РРР-КЛАЦ!! Кто опять глушит рыбу гранатами?!",
	"Ухожу на глубину! Всплыву в следующем патче!"
]

const CIV_CALM_LINES := {
	"babushka": ["Опять плитку перекладывают, спасу нет…", "Всё по ГОСТу должно быть, не иначе!", "Куда только управа смотрит?!", "Шумят с утра, а совесть где?"],
	"hipster": ["Где тут коворкинг с розеткой?", "Интернет опять просел, ну камон…", "Овсяное молоко кончилось, трагедия!", "Сниму в кружочек для канала"],
	"janitor": ["Свежую плитку берегите, граждане!", "Весной всё равно переложим…", "Метро рядом, а урн не сыщешь!", "Кто окурок мимо урны кинул?!"],
	"metro_worker": ["Интервал держим строго по графику!", "Кабель на третьем пути проверить бы…", "Осторожнее, контактный рельс!", "По платформе не бегать, граждане!"]
}

const CIV_FLEE_LINES := {
	"babushka": ["Тишина после 23:00, бессовестные!!", "Хулиганы!! На танках по клумбе!", "Участковый, куда вы смотрите?!"],
	"hipster": ["Мой лавандовый раф пролился!!", "Вы мне весь Wi-Fi положили!!", "Это вообще не в моём вайбе!"],
	"janitor": ["Не по свежей плитке, ироды!!", "Акт не подписан, стой говорю!!", "Я только подмёл, совесть имейте!!"],
	"metro_worker": ["За ограничительную линию не заходить!!", "Срочно перекрыть гермозатвор!", "Машинист, экстренное торможение!!"]
}

static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}
static var _model_cache: Dictionary = {}
static var _swan_scene: PackedScene
static var _croc_scene: PackedScene
static var _wake_mesh: TorusMesh

var grid: Node
var combat: Node
var fog: Node
var tactics: Control
var effects: Node3D
var sound: Node
var hud: Control

var agents: Array[Dictionary] = []
var _spawn_pool: Array[Vector2i] = []
var _mkad_vehicles: Array[Dictionary] = []
var _mkad_t := 0.0
var _kremlin_chime_cd := -1.0
var _kremlin_chime_first := true
var _ghost_train: Node3D
var _ghost_active := false
var _ghost_cd := -1.0
var _ghost_dir := 1.0
var _ghost_z := 0.0
var _ghost_first := true
var _ghost_spark_cd := 0.0
var _rng := RandomNumberGenerator.new()
var _popup_cd := 1.5
var _order_seq := 4820
var _pond_cells: Array[Vector2i] = []
var _pond_surface_y := -0.78


static func clear_cache() -> void:
	_mats.clear()
	_meshes.clear()
	_model_cache.clear()
	_swan_scene = null
	_croc_scene = null
	_wake_mesh = null


static func _load_glb(path: String) -> Node3D:
	if not _model_cache.has(path) and ResourceLoader.exists(path):
		_model_cache[path] = load(path)
	var sc := _model_cache.get(path) as PackedScene
	if sc == null:
		return null
	var inst := sc.instantiate() as Node3D
	if inst == null:
		return null
	var q: Array[Node] = [inst]
	while not q.is_empty():
		var cur: Node = q.pop_back()
		for ch in cur.get_children():
			q.append(ch)
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var nm := mi.name.to_lower()
			var is_fx := nm.contains("hazard") or nm.contains("flag")
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if is_fx else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return inst


static func _mat(col: Color, lit: bool = false, energy: float = 1.6) -> StandardMaterial3D:
	var key := col.to_html(false) + ("/e%.1f" % energy if lit else "/m")
	if _mats.has(key):
		return _mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.32 if lit else 0.78
	if lit:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = energy
	_mats[key] = m
	return m


static func _part(parent: Node3D, pos: Vector3, sz: Vector3, col: Color, lit: bool = false, shape: String = "box", rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var key := "%s/%s/%.1f" % [shape, col.to_html(false), energy_key(lit)]
	var mesh: Mesh = _meshes.get(key) as Mesh
	if mesh == null:
		if shape == "cyl":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.5
			cm.bottom_radius = 0.5
			cm.height = 1.0
			cm.radial_segments = 10
			cm.rings = 0
			cm.material = _mat(col, lit, 1.8)
			mesh = cm
		else:
			var bm := BoxMesh.new()
			bm.size = Vector3.ONE
			bm.material = _mat(col, lit, 1.8)
			mesh = bm
		_meshes[key] = mesh
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = Transform3D(Basis.from_euler(rot) * Basis.from_scale(sz), pos)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func energy_key(lit: bool) -> float:
	return 1.8 if lit else 0.0


func setup(grid_node: Node, combat_node: Node, fog_node: Node, tactics_node: Control, effects_node: Node3D, sound_node: Node, hud_node: Control, is_rkn_robots: bool) -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	agents.clear()
	_spawn_pool.clear()
	_mkad_vehicles.clear()
	_mkad_t = 0.0
	_kremlin_chime_cd = -1.0
	_kremlin_chime_first = true
	_ghost_train = null
	_ghost_active = false
	_ghost_cd = -1.0
	_ghost_first = true
	_ghost_spark_cd = 0.0

	grid = grid_node
	combat = combat_node
	fog = fog_node
	tactics = tactics_node
	effects = effects_node
	sound = sound_node
	hud = hud_node
	_rng.seed = int(hash(str(grid.map_id))) ^ 918273
	_popup_cd = 1.6

	var preferred: Array[Vector2i] = []
	var fallback: Array[Vector2i] = []
	var s0 := Vector2(grid.SPAWN_CELLS[0])
	var s1 := Vector2(grid.SPAWN_CELLS[1])
	for cy in range(2, grid.CELLS - 2):
		for cx in range(2, grid.CELLS - 2):
			var c := Vector2i(cx, cy)
			if not _is_safe_ground(c, true):
				continue
			if Vector2(c).distance_to(s0) < 8.5 or Vector2(c).distance_to(s1) < 8.5:
				continue
			var tile: int = int(grid.kind_at(c))
			if str(grid.map_id) == "mkad_highway" and tile == int(grid.Tile.ROAD):
				continue
			var near_road: bool = tile == int(grid.Tile.ROAD)
			if not near_road:
				for n: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nc: Vector2i = c + n
					if grid.is_inside(nc) and int(grid.kind_at(nc)) == int(grid.Tile.ROAD):
						near_road = true
						break
			if near_road:
				preferred.append(c)
			else:
				fallback.append(c)
	_spawn_pool = preferred if preferred.size() >= 10 else (preferred + fallback)
	if _spawn_pool.is_empty():
		return

	var plan_kinds: Array[String] = []
	if str(grid.map_id) == "metro_komsomolskaya":
		plan_kinds = ["rat", "rat", "rat", "rat"]
	elif bool(grid.is_underground):
		plan_kinds = ["metro_worker", "metro_worker", "rat", "rat"]
	elif is_rkn_robots:
		plan_kinds = ["babushka", "hipster", "janitor", "babushka", "pigeons"]
	elif str(grid.map_id) == "mkad_highway":
		plan_kinds = ["peace_rover", "peace_rover", "janitor", "janitor", "pigeons", "pigeons"]
	else:
		plan_kinds = ["peace_rover", "peace_rover", "babushka", "hipster", "janitor", "pigeons", "pigeons"]

	for kind: String in plan_kinds:
		_spawn_agent(kind)

	if str(grid.map_id) == "moscow_city":
		_spawn_river_trams()
	elif str(grid.map_id) == "zil_factory":
		_spawn_zil_tram()
	elif str(grid.map_id) == "mkad_highway":
		_spawn_mkad_traffic()
	elif str(grid.map_id) == "vdnh_park":
		_spawn_vdnh_shuttles()
	elif str(grid.map_id) == "kremlin_finale":
		_kremlin_chime_cd = 3.6
	elif str(grid.map_id) in ["metro_mayakovskaya", "metro_komsomolskaya"]:
		_setup_metro_ghost_train()
	_pond_cells.clear()
	if not bool(grid.is_underground):
		var p_rect: Rect2i = grid.park_rect if grid.get("park_rect") != null else Rect2i()
		var all_water: Array[Vector2i] = []
		var inner_water: Array[Vector2i] = []
		for cy in range(2, grid.CELLS - 2):
			for cx in range(2, grid.CELLS - 2):
				var wc := Vector2i(cx, cy)
				if int(grid.kind_at(wc)) != int(grid.Tile.WATER):
					continue
				if p_rect.has_area() and not p_rect.has_point(wc):
					continue
				all_water.append(wc)
				var interior := true
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var nwc := wc + Vector2i(dx, dy)
						if not grid.is_inside(nwc) or int(grid.kind_at(nwc)) != int(grid.Tile.WATER):
							interior = false
							break
					if not interior:
						break
				if interior:
					inner_water.append(wc)
		if inner_water.size() >= 10:
			_pond_cells.assign(inner_water)
		elif all_water.size() >= 18:
			_pond_cells.assign(all_water)
		_pond_surface_y = -0.80 if str(grid.map_id) == "patriki" else -0.72
		if _pond_cells.size() >= 8:
			for sw_i in 6:
				_spawn_pond_swan(sw_i >= 4)
	_spawn_water_crocodiles()


func _pick_free_cell() -> Vector2i:
	if _spawn_pool.is_empty():
		return Vector2i(24, 24)
	for _attempt in 24:
		var c := _spawn_pool[_rng.randi() % _spawn_pool.size()]
		var wp: Vector3 = grid.cell_center(c)
		var busy := false
		if is_instance_valid(combat):
			for u: Dictionary in combat.units.values():
				if Vector3(u.pos).distance_squared_to(wp) < 25.0:
					busy = true
					break
		if not busy:
			return c
	return _spawn_pool[_rng.randi() % _spawn_pool.size()]


func _spawn_river_trams() -> void:
	var holder := Node3D.new()
	holder.name = "RiverTrams"
	var step: float = float(grid.STEP)
	var half: float = float(grid.HALF_WORLD)
	var wz: float = 24.0 * step - half
	var tram_scene: PackedScene = load("res://assets/models/moscow_river_tram.glb") as PackedScene if ResourceLoader.exists("res://assets/models/moscow_river_tram.glb") else null
	# Shared soft volumetric searchlight beam, headlight lens & elliptical water-shimmer meshes
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.68
	beam_mesh.bottom_radius = 0.08
	beam_mesh.height = 4.0
	beam_mesh.radial_segments = 24
	beam_mesh.rings = 4
	beam_mesh.cap_top = false
	beam_mesh.cap_bottom = false
	var beam_sh := Shader.new()
	beam_sh.code = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded, fog_disabled, shadows_disabled;
uniform vec3 beam_color = vec3(0.54, 0.94, 1.0);
uniform float intensity = 0.22;
uniform float half_height = 2.0;
uniform float invert_dir = 0.0;
varying float h_t;
void vertex() {
	float t = clamp((VERTEX.y + half_height) / max(0.001, half_height * 2.0), 0.0, 1.0);
	h_t = mix(t, 1.0 - t, invert_dir);
}
void fragment() {
	float fresnel = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.1);
	float along = smoothstep(0.0, 0.14, h_t) * pow(clamp(1.0 - h_t, 0.0, 1.0), 1.85);
	ALBEDO = beam_color;
	ALPHA = fresnel * along * intensity;
}
"""
	var beam_mat := ShaderMaterial.new()
	beam_mat.shader = beam_sh
	beam_mat.set_shader_parameter("beam_color", Vector3(0.54, 0.94, 1.0))
	beam_mat.set_shader_parameter("intensity", 0.22)
	beam_mat.set_shader_parameter("half_height", 2.0)
	beam_mat.set_shader_parameter("invert_dir", 0.0)
	var nav_mesh := SphereMesh.new()
	nav_mesh.radius = 0.09
	nav_mesh.height = 0.18
	var lens_mat := StandardMaterial3D.new()
	lens_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lens_mat.albedo_color = Color("#d4fbff")
	var red_mat := StandardMaterial3D.new()
	red_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red_mat.albedo_color = Color("#ff3b48")
	var grn_mat := StandardMaterial3D.new()
	grn_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	grn_mat.albedo_color = Color("#42ff88")
	var glint_mesh := PlaneMesh.new()
	glint_mesh.size = Vector2(3.4, 1.8)
	var glint_sh := Shader.new()
	glint_sh.code = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled, shadows_disabled;
uniform vec3 glow_color = vec3(0.45, 0.92, 1.0);
uniform float intensity = 0.28;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float soft = pow(clamp(1.0 - r, 0.0, 1.0), 2.5);
	float ripple = 0.80 + 0.20 * sin(UV.x * 18.0 - TIME * 4.5 + sin(UV.y * 9.0) * 1.4);
	ALBEDO = glow_color;
	ALPHA = soft * ripple * intensity;
}
"""
	var glint_mat := ShaderMaterial.new()
	glint_mat.shader = glint_sh
	glint_mat.set_shader_parameter("glow_color", Vector3(0.45, 0.92, 1.0))
	glint_mat.set_shader_parameter("intensity", 0.28)

	# Three electric river trams cruising Moskva River cleanly UNDER all 3 bridges with sweeping bow searchlights
	var lane_specs := [
		[-half * 0.58, -1.20,  1.0, 2.55],
		[ half * 0.42,  1.20, -1.0, 2.85],
		[ half * 0.12, -1.20,  1.0, 2.35],
	]
	for ti in lane_specs.size():
		var sp: Array = lane_specs[ti]
		var boat := Node3D.new()
		boat.name = "Sinichka_%d" % ti
		boat.position = Vector3(float(sp[0]), -1.70, wz + float(sp[1]))
		boat.rotation.y = 0.0 if float(sp[2]) > 0.0 else PI
		boat.set_meta("dir", float(sp[2]))
		boat.set_meta("spd", float(sp[3]))
		if tram_scene != null:
			var inst := tram_scene.instantiate() as Node3D
			inst.scale = Vector3.ONE * 0.78
			boat.add_child(inst)
		# Sweeping bow searchlight pivot (+X forward)
		var light_pivot := Node3D.new()
		light_pivot.name = "BowSearchlight"
		light_pivot.position = Vector3(1.55, 0.62, 0.0)
		var lens := MeshInstance3D.new()
		lens.name = "HeadlightLens"
		lens.mesh = nav_mesh
		lens.material_override = lens_mat
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lens.position = Vector3(0.02, 0.0, 0.0)
		light_pivot.add_child(lens)
		var cone := MeshInstance3D.new()
		cone.name = "SearchlightBeam"
		cone.mesh = beam_mesh
		cone.material_override = beam_mat
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.position = Vector3(2.05, -0.04, 0.0)
		cone.rotation = Vector3(0.0, 0.0, -PI * 0.5 + 0.025)
		light_pivot.add_child(cone)
		var glint := MeshInstance3D.new()
		glint.name = "WaterGlint"
		glint.mesh = glint_mesh
		glint.material_override = glint_mat
		glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glint.position = Vector3(2.6, -0.56, 0.0)
		light_pivot.add_child(glint)
		boat.add_child(light_pivot)
		# Port (red) & Starboard (green) navigation beacons
		for side_i in [-1, 1]:
			var nav := MeshInstance3D.new()
			nav.mesh = nav_mesh
			nav.material_override = red_mat if side_i < 0 else grn_mat
			nav.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			nav.position = Vector3(0.95, 0.72, float(side_i) * 0.56)
			boat.add_child(nav)
		holder.add_child(boat)
	var scr := GDScript.new()
	scr.source_code = """extends Node3D
var t := 0.0
var half_w := 45.0
func _process(dt: float) -> void:
	t += dt
	for i in get_child_count():
		var b := get_child(i) as Node3D
		if b == null: continue
		var dir := float(b.get_meta("dir", 1.0))
		var spd := float(b.get_meta("spd", 2.5))
		b.position.x += dir * spd * dt
		if b.position.x > half_w: b.position.x = -half_w
		elif b.position.x < -half_w: b.position.x = half_w
		b.position.y = -1.70 + sin(t * 2.2 + float(i) * 1.9) * 0.035
		b.rotation.x = sin(t * 1.7 + float(i)) * 0.025
		var sl := b.get_node_or_null("BowSearchlight") as Node3D
		if sl != null:
			sl.rotation.y = sin(t * 1.15 + float(i) * 2.1) * 0.28
"""
	scr.reload()
	holder.set_script(scr)
	add_child(holder)


func _spawn_zil_tram() -> void:
	var holder := Node3D.new()
	holder.name = "ZilTrams"
	var step: float = float(grid.STEP)
	var half: float = float(grid.HALF_WORLD)
	var rail_x: float = 24.0 * step - half
	var tram := Node3D.new()
	tram.name = "MoscowTram_T3"
	tram.position = Vector3(rail_x, 0.0, -half * 0.35)

	var mat_red := StandardMaterial3D.new()
	mat_red.albedo_color = Color("#c83226")
	mat_red.roughness = 0.42
	var mat_cream := StandardMaterial3D.new()
	mat_cream.albedo_color = Color("#efe5d2")
	mat_cream.roughness = 0.46
	var mat_dark := StandardMaterial3D.new()
	mat_dark.albedo_color = Color("#282e35")
	mat_dark.roughness = 0.65
	var mat_win := StandardMaterial3D.new()
	mat_win.albedo_color = Color("#ffe09a")
	mat_win.emission_enabled = true
	mat_win.emission = Color("#ffd478")
	mat_win.emission_energy_multiplier = 1.15
	var mat_head := StandardMaterial3D.new()
	mat_head.albedo_color = Color("#fff4cc")
	mat_head.emission_enabled = true
	mat_head.emission = Color("#fff0b5")
	mat_head.emission_energy_multiplier = 2.4
	var mat_tail := StandardMaterial3D.new()
	mat_tail.albedo_color = Color("#ff3b30")
	mat_tail.emission_enabled = true
	mat_tail.emission = Color("#ff3b30")
	mat_tail.emission_energy_multiplier = 2.0

	var add_box := func(parent_n: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_x: float = 0.0) -> void:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		mi.material_override = mat
		mi.position = pos
		mi.rotation.x = rot_x
		parent_n.add_child(mi)

	# Two-car classic Moscow Tatra T3 consist (lead + trailer, total height 3.45m < 4.24m gantry clearance)
	for car_i in 2:
		var car := Node3D.new()
		car.position = Vector3(0.0, 0.0, 0.0 if car_i == 0 else -5.95)
		# Wheel bogies & undercarriage riding directly on the rails
		add_box.call(car, Vector3(0.0, 0.24, -1.55), Vector3(1.18, 0.42, 1.35), mat_dark)
		add_box.call(car, Vector3(0.0, 0.24, 1.55), Vector3(1.18, 0.42, 1.35), mat_dark)
		add_box.call(car, Vector3(0.0, 0.42, 0.0), Vector3(1.36, 0.22, 5.20), mat_dark)
		# Iconic red lower body, cream window belt, dark roof
		add_box.call(car, Vector3(0.0, 0.96, 0.0), Vector3(1.48, 0.88, 5.36), mat_red)
		add_box.call(car, Vector3(0.0, 1.78, 0.0), Vector3(1.46, 0.78, 5.28), mat_cream)
		add_box.call(car, Vector3(0.0, 2.28, 0.0), Vector3(1.40, 0.24, 5.16), mat_dark)
		# Warm glowing passenger windows along both flanks + front/rear windshields
		for wz: float in [-1.75, -0.60, 0.60, 1.75]:
			add_box.call(car, Vector3(0.74, 1.78, wz), Vector3(0.04, 0.50, 0.88), mat_win)
			add_box.call(car, Vector3(-0.74, 1.78, wz), Vector3(0.04, 0.50, 0.88), mat_win)
		add_box.call(car, Vector3(0.0, 1.78, 2.66), Vector3(1.16, 0.52, 0.04), mat_win)
		add_box.call(car, Vector3(0.0, 1.78, -2.66), Vector3(1.16, 0.52, 0.04), mat_win)
		if car_i == 0:
			# Twin warm headlights + destination board + diamond roof pantograph
			add_box.call(car, Vector3(-0.44, 0.86, 2.70), Vector3(0.24, 0.20, 0.05), mat_head)
			add_box.call(car, Vector3(0.44, 0.86, 2.70), Vector3(0.24, 0.20, 0.05), mat_head)
			add_box.call(car, Vector3(0.0, 2.24, 2.62), Vector3(0.76, 0.16, 0.06), mat_head)
			add_box.call(car, Vector3(0.0, 2.68, 0.45), Vector3(0.08, 0.62, 0.08), mat_dark, 0.48)
			add_box.call(car, Vector3(0.0, 3.08, 0.22), Vector3(0.08, 0.62, 0.08), mat_dark, -0.48)
			add_box.call(car, Vector3(0.0, 3.36, 0.45), Vector3(0.92, 0.07, 0.10), mat_dark)
		else:
			# Red taillights on rear trailer + coupler bar
			add_box.call(car, Vector3(-0.46, 0.86, -2.70), Vector3(0.22, 0.16, 0.05), mat_tail)
			add_box.call(car, Vector3(0.46, 0.86, -2.70), Vector3(0.22, 0.16, 0.05), mat_tail)
			add_box.call(car, Vector3(0.0, 0.56, 2.98), Vector3(0.22, 0.14, 0.72), mat_dark)
		tram.add_child(car)

	holder.add_child(tram)
	var scr := GDScript.new()
	scr.source_code = """extends Node3D
var t := 0.0
var half_z := 46.0
func _process(dt: float) -> void:
	t += dt
	for i in get_child_count():
		var tr := get_child(i) as Node3D
		if tr == null: continue
		tr.position.z += 4.6 * dt
		if tr.position.z > half_z + 6.0:
			tr.position.z = -half_z - 2.0
		tr.position.y = absf(sin(t * 7.2)) * 0.014
		tr.rotation.z = sin(t * 3.8) * 0.008
"""
	scr.reload()
	holder.set_script(scr)
	add_child(holder)


func _spawn_mkad_traffic() -> void:
	var holder := Node3D.new()
	holder.name = "MkadTraffic"
	add_child(holder)
	var step: float = float(grid.STEP)
	var half: float = float(grid.HALF_WORLD)
	var taxi_sc: PackedScene = load("res://assets/models/moscow_taxi.glb") as PackedScene if ResourceLoader.exists("res://assets/models/moscow_taxi.glb") else null
	var bus_sc: PackedScene = load("res://assets/models/moscow_electrobus.glb") as PackedScene if ResourceLoader.exists("res://assets/models/moscow_electrobus.glb") else null
	var truck_sc: PackedScene = load("res://assets/models/mkad_semi_truck.glb") as PackedScene if ResourceLoader.exists("res://assets/models/mkad_semi_truck.glb") else null

	var mat_beacon := StandardMaterial3D.new()
	mat_beacon.albedo_color = Color("#ff4a28")
	mat_beacon.emission_enabled = true
	mat_beacon.emission = Color("#ff3b1f")
	mat_beacon.emission_energy_multiplier = 2.8

	# [axis("x"|"z"), dir(+1|-1), lane_tile, start_tile, speed, kind("taxi"|"bus"|"hazard_truck")]
	# Right-hand Moscow traffic: Westbound z=18..20 (-X), Eastbound z=23..25 (+X), Radials x=13..16 & 30..33
	var specs: Array = [
		["x", -1.0, 20.1, 14.0, 9.2, "taxi"],
		["x", -1.0, 20.1, 38.0, 9.2, "taxi"],
		["x", -1.0, 18.8, 26.0, 6.2, "hazard_truck"],
		["x", 1.0, 23.9, 10.0, 9.4, "taxi"],
		["x", 1.0, 23.9, 34.0, 9.4, "taxi"],
		["x", 1.0, 25.2, 20.0, 6.4, "hazard_truck"],
		["x", 1.0, 25.2, 42.0, 6.4, "bus"],
		["z", 1.0, 14.0, 10.0, 6.4, "hazard_truck"],
		["z", -1.0, 15.8, 36.0, 6.6, "bus"],
		["z", 1.0, 31.0, 16.0, 6.4, "hazard_truck"],
		["z", -1.0, 32.8, 32.0, 8.2, "taxi"]
	]

	for i in specs.size():
		var sp: Array = specs[i]
		var axis: String = str(sp[0])
		var dir: float = float(sp[1])
		var lane: float = float(sp[2]) * step - half
		var start: float = float(sp[3]) * step - half
		var speed: float = float(sp[4])
		var kind: String = str(sp[5])
		var is_hazard := kind == "hazard_truck"
		var veh := Node3D.new()
		veh.name = "MkadVeh_%d_%s" % [i, kind]
		if axis == "x":
			veh.position = Vector3(start, 0.0, lane)
			veh.rotation.y = PI * 0.5 if dir > 0.0 else -PI * 0.5
		else:
			veh.position = Vector3(lane, 0.0, start)
			veh.rotation.y = 0.0 if dir > 0.0 else PI
		var sc: PackedScene = truck_sc if is_hazard else (bus_sc if kind == "bus" else taxi_sc)
		if sc != null:
			var inst := sc.instantiate() as Node3D
			inst.scale = Vector3.ONE * (0.78 if is_hazard else (0.86 if kind == "bus" else 0.92))
			veh.add_child(inst)
		var beacon: MeshInstance3D = null
		if is_hazard:
			beacon = MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = 0.24
			sph.height = 0.48
			beacon.mesh = sph
			beacon.material_override = mat_beacon
			beacon.position = Vector3(0.0, 2.55, 0.85)
			veh.add_child(beacon)
		holder.add_child(veh)
		_mkad_vehicles.append({
			"node": veh,
			"beacon": beacon,
			"axis": axis,
			"dir": dir,
			"lane": lane,
			"spd": speed,
			"hazard": is_hazard,
			"respawn_cd": 0.0,
			"idx": i
		})


func _spawn_vdnh_shuttles() -> void:
	if not is_instance_valid(grid):
		return
	var step := float(grid.STEP)
	var half := float(grid.HALF_WORLD)
	var bus_scene: PackedScene = load("res://assets/models/moscow_electrobus.glb") as PackedScene if ResourceLoader.exists("res://assets/models/moscow_electrobus.glb") else null
	var taxi_scene: PackedScene = load("res://assets/models/moscow_taxi.glb") as PackedScene if ResourceLoader.exists("res://assets/models/moscow_taxi.glb") else null
	# Exhibition electrobus shuttles & park taxis cruising the 4 perimeter boulevards of VDNKh
	var specs := [
		["bus", 11.8, "x",  1.0, 5.4, 0.12],
		["taxi", 13.0, "x", -1.0, 7.2, 0.58],
		["bus", 33.2, "x", -1.0, 5.2, 0.35],
		["taxi", 34.1, "x",  1.0, 7.0, 0.80],
		["bus", 12.2, "z",  1.0, 5.0, 0.25],
		["bus", 33.4, "z", -1.0, 5.0, 0.72],
	]
	for si in specs.size():
		var sp: Array = specs[si]
		var kind := str(sp[0])
		var lane := float(sp[1]) * step - half
		var axis := str(sp[2])
		var dir := float(sp[3])
		var speed := float(sp[4])
		var phase := float(sp[5])
		var veh := Node3D.new()
		veh.name = "VdnhShuttle_%s_%d" % [kind, si]
		var sc: PackedScene = bus_scene if kind == "bus" else taxi_scene
		if sc != null:
			var mdl := sc.instantiate() as Node3D
			mdl.scale = Vector3.ONE * (0.95 if kind == "bus" else 0.88)
			veh.add_child(mdl)
		else:
			var fallback := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.15, 1.35, 3.1) if kind == "bus" else Vector3(0.85, 0.75, 1.8)
			fallback.mesh = bm
			fallback.position.y = bm.size.y * 0.5
			veh.add_child(fallback)
		var yaw := (PI * 0.5 if dir > 0.0 else -PI * 0.5) if axis == "x" else (0.0 if dir > 0.0 else PI)
		veh.rotation.y = yaw
		var t_pos := lerpf(-half - 5.0, half + 5.0, phase)
		veh.position = Vector3(t_pos, 0.06, lane) if axis == "x" else Vector3(lane, 0.06, t_pos)
		add_child(veh)
		_mkad_vehicles.append({
			"node": veh,
			"kind": kind,
			"axis": axis,
			"lane": lane,
			"dir": dir,
			"spd": speed,
			"idx": si,
			"hazard": false,
			"respawn_cd": 0.0,
			"beacon": null,
		})

func _advance_mkad_traffic(dt: float) -> void:
	if _mkad_vehicles.is_empty():
		return
	_mkad_t += dt
	var lim := 50.0
	for v: Dictionary in _mkad_vehicles:
		var node: Node3D = v.node
		if not is_instance_valid(node):
			continue
		if float(v.respawn_cd) > 0.0:
			v.respawn_cd = float(v.respawn_cd) - dt
			node.visible = false
			if float(v.respawn_cd) <= 0.0:
				var dir_r: float = float(v.dir)
				var start_coord := -lim if dir_r > 0.0 else lim
				if str(v.axis) == "x":
					node.position = Vector3(start_coord, 0.0, float(v.lane))
				else:
					node.position = Vector3(float(v.lane), 0.0, start_coord)
			continue
		var dir: float = float(v.dir)
		var spd: float = float(v.spd)
		if str(v.axis) == "x":
			node.position.x += dir * spd * dt
			if node.position.x > lim:
				node.position.x = -lim
			elif node.position.x < -lim:
				node.position.x = lim
		else:
			node.position.z += dir * spd * dt
			if node.position.z > lim:
				node.position.z = -lim
			elif node.position.z < -lim:
				node.position.z = lim
		node.position.y = absf(sin(_mkad_t * 9.0 + float(v.idx) * 1.7)) * 0.012
		var pos := node.position
		node.visible = _is_visible(pos)
		if not bool(v.hazard):
			continue
		var bcn: MeshInstance3D = v.beacon
		if is_instance_valid(bcn):
			var pulse := 0.75 + 0.45 * absf(sin(_mkad_t * 7.5 + float(v.idx)))
			bcn.scale = Vector3.ONE * pulse
		if not is_instance_valid(combat):
			continue
		var hit := false
		for u: Dictionary in combat.units.values():
			if float(u.get("hp", 0.0)) <= 0.0 or str(u.get("kind", "")) == "drone":
				continue
			var up := Vector3(u.pos)
			var dx := up.x - pos.x
			var dz := up.z - pos.z
			if dx * dx + dz * dz <= 7.02: # ~2.65m contact radius
				hit = true
				break
		if hit:
			_detonate_mkad_truck(v)


func _detonate_mkad_truck(v: Dictionary) -> void:
	var node: Node3D = v.node
	var pos := node.position
	var yaw := node.rotation.y
	v.respawn_cd = 26.0
	node.visible = false
	# Kill all ground units caught in the blast radius (4.6m) alongside the colliding vehicle
	if is_instance_valid(combat):
		var victim_ids: Array[int] = []
		for uid in combat.units.keys():
			var u: Dictionary = combat.units[uid]
			if float(u.get("hp", 0.0)) <= 0.0 or str(u.get("kind", "")) == "drone":
				continue
			var up := Vector3(u.pos)
			var dx := up.x - pos.x
			var dz := up.z - pos.z
			if dx * dx + dz * dz <= 21.16: # 4.6m blast radius
				victim_ids.append(int(uid))
		for uid in victim_ids:
			if combat.units.has(uid):
				var u: Dictionary = combat.units[uid]
				var lethal := float(u.get("max_hp", 500.0)) * 2.0 + 500.0
				combat._damage("unit", u, lethal, -1)
	if is_instance_valid(effects):
		effects.burst(pos + Vector3.UP * 0.6, true)
		effects.spawn_wreck(pos, yaw, true)
		effects.shockwave_impulse(pos, 8.0, 2.0)
	if is_instance_valid(sound) and sound.has_method("play_burst"):
		sound.play_burst(true, pos)
	if _is_visible(pos):
		_say(pos + Vector3.UP * 0.9, "ФУРА ВЗОРВАЛАСЬ!", Color("#ff6a3d"), true)
		if is_instance_valid(hud) and hud.has_method("add_feed"):
			hud.add_feed("ДТП на МКАД — фура взорвалась вместе с техникой!", Color("#ff8a52"), "blast")

func _spawn_agent(kind: String) -> void:
	var c := _pick_free_cell()
	var wp: Vector3 = grid.cell_center(c)
	var root := Node3D.new()
	root.name = "Ambient_%s_%d" % [kind, agents.size()]
	root.position = wp
	var yaw := _rng.randf_range(0.0, TAU)
	root.rotation.y = yaw
	add_child(root)

	var ag: Dictionary = {
		"kind": kind,
		"root": root,
		"body": null,
		"lidar": null,
		"flag": null,
		"hazard": null,
		"wheels": [],
		"leg_l": null,
		"leg_r": null,
		"arm_l": null,
		"arm_r": null,
		"head": null,
		"birds": [],
		"pos": wp,
		"yaw": yaw,
		"target": wp,
		"path": PackedVector3Array(),
		"path_idx": 0,
		"repath_cd": 0.0,
		"stuck_t": 0.0,
		"pause_t": 0.0,
		"state": "calm",
		"flee_t": 0.0,
		"turbo_t": 0.0,
		"respawn_cd": 0.0,
		"fly_t": 0.0,
		"phase": _rng.randf_range(0.0, TAU),
		"click_streak": 0,
		"last_click_ms": 0,
		"order_no": _order_seq
	}
	_order_seq += 1

	match kind:
		"peace_rover":
			_build_peace_rover(root, ag)
		"rat":
			var body := Node3D.new()
			root.add_child(body)
			_part(body, Vector3(0.0, 0.06, 0.0), Vector3(0.14, 0.09, 0.28), Color("#595654"))
			_part(body, Vector3(0.0, 0.07, 0.16), Vector3(0.08, 0.06, 0.09), Color("#6b6560"))
			_part(body, Vector3(0.0, 0.05, -0.22), Vector3(0.03, 0.025, 0.20), Color("#d48a8a"))
			ag.body = body
		"pigeons":
			_build_pigeons(root, ag)
		_:
			_build_civilian(root, kind, ag)

	ag.path = _plan_wander_path(wp, yaw)
	ag.path_idx = 0
	if not (ag.path as PackedVector3Array).is_empty():
		ag.target = (ag.path as PackedVector3Array)[-1]
	else:
		ag.target = wp
	agents.append(ag)


func _build_peace_rover(root: Node3D, ag: Dictionary) -> void:
	var body := Node3D.new()
	root.add_child(body)
	var mdl := _load_glb("res://assets/models/delivery_rover.glb")
	if mdl != null:
		body.add_child(mdl)
		var ldr := mdl.find_child("Lidar", true, false) as Node3D
		var flg := mdl.find_child("Flag", true, false) as Node3D
		var hz := mdl.find_child("Hazard", true, false) as Node3D
		if is_instance_valid(hz):
			hz.visible = false
		var wheels: Array[Node3D] = []
		for wi in 6:
			var wn := mdl.find_child("Wheel_%d" % wi, true, false) as Node3D
			if is_instance_valid(wn):
				wheels.append(wn)
		ag.body = body
		ag.lidar = ldr
		ag.flag = flg
		ag.hazard = hz
		ag.wheels = wheels
		return
	var s := 0.62
	for side: int in [-1, 1]:
		for wz: float in [-0.46 * s, 0.0, 0.48 * s]:
			_part(body, Vector3(side * 0.42 * s, 0.17 * s, wz), Vector3(0.15 * s, 0.34 * s, 0.34 * s), Color("#23272b"), false, "cyl", Vector3(0.0, 0.0, PI * 0.5))
	_part(body, Vector3(0.0, 0.24 * s, 0.0), Vector3(0.70 * s, 0.11 * s, 1.08 * s), Color("#262b30"))
	_part(body, Vector3(0.0, 0.46 * s, -0.24 * s), Vector3(0.78 * s, 0.44 * s, 0.65 * s), Color("#f2f4f7"))
	_part(body, Vector3(0.0, 0.56 * s, -0.24 * s), Vector3(0.80 * s, 0.09 * s, 0.66 * s), Color("#ffd344"), true)
	_part(body, Vector3(0.0, 0.44 * s, 0.29 * s), Vector3(0.78 * s, 0.41 * s, 0.52 * s), Color("#1d2227"))
	_part(body, Vector3(0.0, 0.70 * s, 0.24 * s), Vector3(0.24 * s, 0.12 * s, 0.26 * s), Color("#252c33"))
	_part(body, Vector3(0.38 * s, 0.90 * s, -0.05 * s), Vector3(0.03 * s, 0.86 * s, 0.03 * s), Color("#161a1d"))
	for sx: int in [-1, 1]:
		_part(body, Vector3(sx * 0.16 * s, 0.44 * s, 0.56 * s), Vector3(0.055 * s, 0.20 * s, 0.03 * s), Color("#fff3c2"), true)
	var lidar := _part(body, Vector3(0.0, 0.81 * s, 0.24 * s), Vector3(0.17 * s, 0.10 * s, 0.17 * s), Color("#ffe36e"), true, "cyl")
	var flag := Node3D.new()
	flag.position = Vector3(0.38 * s, 1.25 * s, -0.05 * s)
	_part(flag, Vector3(0.0, 0.0, -0.10 * s), Vector3(0.025 * s, 0.21 * s, 0.20 * s), Color("#ff881a"), true)
	body.add_child(flag)
	var hazard := Node3D.new()
	_part(hazard, Vector3(-0.34 * s, 0.68 * s, -0.54 * s), Vector3(0.09 * s, 0.09 * s, 0.06 * s), Color("#ffaa00"), true)
	_part(hazard, Vector3(0.34 * s, 0.68 * s, -0.54 * s), Vector3(0.09 * s, 0.09 * s, 0.06 * s), Color("#ffaa00"), true)
	hazard.visible = false
	body.add_child(hazard)
	ag.body = body
	ag.lidar = lidar
	ag.flag = flag
	ag.hazard = hazard


func _build_civilian(root: Node3D, kind: String, ag: Dictionary) -> void:
	var body := Node3D.new()
	root.add_child(body)
	var path := "res://assets/models/civ_%s.glb" % kind
	var mdl := _load_glb(path)
	if mdl != null:
		body.add_child(mdl)
		ag.body = body
		ag.leg_l = mdl.find_child("LegL", true, false) as Node3D
		ag.leg_r = mdl.find_child("LegR", true, false) as Node3D
		ag.arm_l = mdl.find_child("ArmL", true, false) as Node3D
		ag.arm_r = mdl.find_child("ArmR", true, false) as Node3D
		ag.head = mdl.find_child("Head", true, false) as Node3D
		return
	var coat := Color("#3d5a63")
	var pants := Color("#232c33")
	var hat_col := Color("#8b2c4c")
	var hat_sz := Vector3(0.24, 0.14, 0.24)
	if kind == "hipster":
		coat = Color("#2a3640")
		pants = Color("#1e242b")
		hat_col = Color("#3a2820")
		hat_sz = Vector3(0.23, 0.08, 0.25)
	elif kind == "janitor":
		coat = Color("#ff6e1a")
		pants = Color("#283038")
		hat_col = Color("#2d3e4f")
	elif kind == "metro_worker":
		coat = Color("#ff7c1a")
		pants = Color("#252d36")
		hat_col = Color("#ffd33d")
	for sx: int in [-1, 1]:
		_part(body, Vector3(sx * 0.08, 0.20, 0.0), Vector3(0.11, 0.40, 0.12), pants)
	_part(body, Vector3(0.0, 0.56, 0.0), Vector3(0.30, 0.36, 0.20), coat)
	if kind == "janitor" or kind == "metro_worker":
		_part(body, Vector3(0.0, 0.55, 0.0), Vector3(0.31, 0.07, 0.21), Color("#d6f266"), true)
	_part(body, Vector3(0.0, 0.84, 0.0), Vector3(0.20, 0.20, 0.20), Color("#dbb89c"))
	_part(body, Vector3(0.0, 0.94, 0.0), hat_sz, hat_col)
	if kind == "babushka":
		_part(body, Vector3(0.0, 0.40, -0.34), Vector3(0.24, 0.30, 0.20), Color("#9c3d48"))
		_part(body, Vector3(0.0, 0.10, -0.34), Vector3(0.28, 0.14, 0.14), Color("#252a2e"))
	elif kind == "hipster":
		_part(body, Vector3(0.0, 0.72, 0.04), Vector3(0.28, 0.10, 0.22), Color("#e39a42"))
		_part(body, Vector3(0.16, 0.58, 0.18), Vector3(0.10, 0.14, 0.10), Color("#f2efe8"))
		_part(body, Vector3(0.16, 0.65, 0.18), Vector3(0.11, 0.03, 0.11), Color("#b990e8"))
	elif kind == "janitor":
		_part(body, Vector3(-0.20, 0.56, 0.16), Vector3(0.04, 0.95, 0.04), Color("#b68652"), false, "box", Vector3(0.24, 0.0, 0.0))
	elif kind == "metro_worker":
		_part(body, Vector3(0.0, 0.95, 0.13), Vector3(0.08, 0.06, 0.04), Color("#ffffff"), true)
		_part(body, Vector3(0.19, 0.44, 0.14), Vector3(0.10, 0.14, 0.10), Color("#ffe066"), true)
	ag.body = body


func _build_pigeons(root: Node3D, ag: Dictionary) -> void:
	var p_scene: PackedScene = load("res://assets/models/moscow_pigeon.glb") as PackedScene if ResourceLoader.exists("res://assets/models/moscow_pigeon.glb") else null
	var flock: Array[Dictionary] = []
	for i in 4:
		var ang := float(i) * TAU / 4.0 + _rng.randf_range(-0.3, 0.3)
		var rad := _rng.randf_range(0.24, 0.68)
		var bird := Node3D.new()
		bird.position = Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		bird.rotation.y = _rng.randf_range(0.0, TAU)
		var lw: Node3D = null
		var rw: Node3D = null
		if p_scene != null:
			var mdl := p_scene.instantiate() as Node3D
			mdl.scale = Vector3.ONE * _rng.randf_range(1.15, 1.32)
			bird.add_child(mdl)
			lw = mdl.find_child("WingL", true, false) as Node3D
			rw = mdl.find_child("WingR", true, false) as Node3D
		else:
			_part(bird, Vector3(0.0, 0.07, 0.0), Vector3(0.10, 0.09, 0.18), Color("#8c969e"))
			lw = _part(bird, Vector3(-0.08, 0.08, 0.0), Vector3(0.12, 0.02, 0.11), Color("#adb6bd"))
			rw = _part(bird, Vector3(0.08, 0.08, 0.0), Vector3(0.12, 0.02, 0.11), Color("#adb6bd"))
		root.add_child(bird)
		flock.append({"node": bird, "lw": lw, "rw": rw, "base": bird.position, "phase": _rng.randf_range(0.0, TAU)})
	ag.birds = flock


func _spawn_pond_swan(is_cygnet: bool) -> void:
	if _pond_cells.is_empty():
		return
	var wc := _pond_cells[_rng.randi() % _pond_cells.size()]
	var wp: Vector3 = grid.cell_center(wc) + Vector3(_rng.randf_range(-0.45, 0.45), _pond_surface_y, _rng.randf_range(-0.45, 0.45))
	var root := Node3D.new()
	root.name = "Ambient_pond_swan_%d" % agents.size()
	root.position = wp
	var yaw := _rng.randf_range(0.0, TAU)
	root.rotation.y = yaw
	add_child(root)

	var body := Node3D.new()
	var sc := _rng.randf_range(0.62, 0.72) if is_cygnet else _rng.randf_range(0.95, 1.08)
	body.scale = Vector3.ONE * sc
	root.add_child(body)
	if _swan_scene == null and ResourceLoader.exists("res://assets/models/pond_swan.glb"):
		_swan_scene = load("res://assets/models/pond_swan.glb") as PackedScene
	var neck: Node3D = null
	var wl: Node3D = null
	var wr: Node3D = null
	if _swan_scene != null:
		var mdl := _swan_scene.instantiate() as Node3D
		body.add_child(mdl)
		neck = mdl.find_child("NeckPivot", true, false) as Node3D
		wl = mdl.find_child("WingL", true, false) as Node3D
		wr = mdl.find_child("WingR", true, false) as Node3D
	else:
		_part(body, Vector3(0.0, 0.10, 0.0), Vector3(0.32, 0.18, 0.56), Color("#faf6ed"))

	if _wake_mesh == null:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.34
		tm.outer_radius = 0.41
		tm.rings = 16
		tm.ring_segments = 4
		var wmat := StandardMaterial3D.new()
		wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wmat.albedo_color = Color(0.86, 0.96, 1.0, 0.34)
		tm.material = wmat
		_wake_mesh = tm
	var wake1 := MeshInstance3D.new()
	wake1.mesh = _wake_mesh
	wake1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake1.position = Vector3(0.0, 0.015, -0.05)
	wake1.scale = Vector3(1.0, 0.14, 1.35)
	root.add_child(wake1)
	var wake2 := MeshInstance3D.new()
	wake2.mesh = _wake_mesh
	wake2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake2.position = Vector3(0.0, 0.01, -0.18)
	wake2.scale = Vector3(1.3, 0.14, 1.65)
	root.add_child(wake2)

	var ag: Dictionary = {
		"kind": "pond_swan",
		"root": root,
		"body": body,
		"neck": neck,
		"wing_l": wl,
		"wing_r": wr,
		"wake1": wake1,
		"wake2": wake2,
		"is_cygnet": is_cygnet,
		"pos": wp,
		"yaw": yaw,
		"target": _next_pond_point(wp, yaw),
		"state": "calm",
		"flee_t": 0.0,
		"flap_t": 0.0,
		"dip_cd": _rng.randf_range(2.0, 8.0),
		"dip_t": 0.0,
		"respawn_cd": 0.0,
		"phase": _rng.randf_range(0.0, TAU),
		"click_streak": 0,
		"last_click_ms": 0
	}
	agents.append(ag)


func _next_pond_point(from_pos: Vector3, _yaw: float) -> Vector3:
	if _pond_cells.is_empty():
		return from_pos
	for _att in 8:
		var wc := _pond_cells[_rng.randi() % _pond_cells.size()]
		var wp: Vector3 = grid.cell_center(wc) + Vector3(_rng.randf_range(-0.55, 0.55), _pond_surface_y, _rng.randf_range(-0.55, 0.55))
		if wp.distance_to(from_pos) >= 3.2:
			return wp
	var fb := _pond_cells[_rng.randi() % _pond_cells.size()]
	return grid.cell_center(fb) + Vector3(0.0, _pond_surface_y, 0.0)


func _tick_pond_swan(ag: Dictionary, dt: float, _vis: bool) -> void:
	var root := ag.root as Node3D
	var body := ag.get("body") as Node3D
	var neck := ag.get("neck") as Node3D
	var wl := ag.get("wing_l") as Node3D
	var wr := ag.get("wing_r") as Node3D
	var wake1 := ag.get("wake1") as MeshInstance3D
	var wake2 := ag.get("wake2") as MeshInstance3D

	var fleeing := false
	if float(ag.flee_t) > 0.0:
		ag.flee_t = maxf(0.0, float(ag.flee_t) - dt)
		fleeing = float(ag.flee_t) > 0.0
		if not fleeing:
			ag.state = "calm"
	if float(ag.flap_t) > 0.0:
		ag.flap_t = maxf(0.0, float(ag.flap_t) - dt)

	var pos := Vector3(ag.pos)
	var to_tgt := Vector3(ag.target) - pos
	to_tgt.y = 0.0
	if to_tgt.length() < 0.85:
		ag.target = _next_pond_point(pos, float(ag.yaw))
		to_tgt = Vector3(ag.target) - pos
		to_tgt.y = 0.0

	var desired_yaw := atan2(to_tgt.x, to_tgt.z) if to_tgt.length_squared() > 0.002 else float(ag.yaw)
	var prev_yaw := float(ag.yaw)
	ag.yaw = lerp_angle(prev_yaw, desired_yaw, clampf(dt * (3.6 if fleeing else 1.5), 0.0, 1.0))
	var yaw_delta := angle_difference(prev_yaw, float(ag.yaw))

	var spd := 2.45 if fleeing else (0.62 if bool(ag.get("is_cygnet", false)) else 0.78)
	var forward := Vector3(sin(float(ag.yaw)), 0.0, cos(float(ag.yaw)))
	var next_pos := pos + forward * spd * dt
	next_pos.y = _pond_surface_y
	var next_cell: Vector2i = grid.world_to_cell(next_pos)
	if grid.is_inside(next_cell) and int(grid.kind_at(next_cell)) == int(grid.Tile.WATER):
		pos = next_pos
	else:
		ag.yaw = float(ag.yaw) + 1.8
		ag.target = _next_pond_point(pos, float(ag.yaw))
	ag.pos = pos
	root.position = pos
	root.rotation.y = float(ag.yaw)

	var ph := float(ag.phase)
	if is_instance_valid(body):
		body.position.y = sin(ph * 0.65) * 0.022 + (0.015 if fleeing else 0.0)
		body.rotation.x = sin(ph * 0.45) * 0.035 - (0.06 if fleeing else 0.0)
		body.rotation.z = clampf(-yaw_delta * 2.2, -0.18, 0.18)

	# Periodic foraging neck dip + alert head glance
	ag.dip_cd = float(ag.dip_cd) - dt
	if float(ag.dip_cd) <= 0.0:
		ag.dip_cd = _rng.randf_range(6.5, 11.5)
		ag.dip_t = 1.45
	if float(ag.dip_t) > 0.0:
		ag.dip_t = maxf(0.0, float(ag.dip_t) - dt)
	if is_instance_valid(neck):
		var dip_u := sin(clampf(float(ag.dip_t) / 1.45, 0.0, 1.0) * PI)
		neck.rotation.x = dip_u * 0.58 + sin(ph * 0.55) * 0.05
		neck.rotation.y = sin(ph * 0.38) * 0.22

	# Subtle resting wing ruffle or excited/startled flapping
	if is_instance_valid(wl) and is_instance_valid(wr):
		var flap_amp := 0.55 if float(ag.flap_t) > 0.0 else 0.035
		var flap_freq := 14.0 if float(ag.flap_t) > 0.0 else 0.9
		var wing_lift := absf(sin(ph * flap_freq * 0.16)) * flap_amp
		wl.rotation.z = -wing_lift
		wr.rotation.z = wing_lift

	# Animated trailing water ripples
	if is_instance_valid(wake1) and is_instance_valid(wake2):
		var w1 := fmod(ph * 0.25, 1.0)
		var w2 := fmod(ph * 0.25 + 0.5, 1.0)
		wake1.scale = Vector3(0.75 + w1 * 0.95, 0.14, 1.0 + w1 * 1.25)
		wake1.position.z = -0.05 - w1 * 0.45
		wake2.scale = Vector3(0.75 + w2 * 0.95, 0.14, 1.0 + w2 * 1.25)
		wake2.position.z = -0.05 - w2 * 0.45


func _water_surface_y_for_map(mid: String) -> float:
	if mid.begins_with("metro_"):
		return -0.24
	return -999.0


func _collect_water_basins(pool: Array[Vector2i]) -> Array:
	var lookup := {}
	for c: Vector2i in pool:
		lookup[c] = true
	var visited := {}
	var basins: Array = []
	for seed: Vector2i in pool:
		if visited.has(seed):
			continue
		var comp: Array[Vector2i] = []
		var q: Array[Vector2i] = [seed]
		visited[seed] = true
		while not q.is_empty():
			var cur: Vector2i = q.pop_back()
			comp.append(cur)
			for off: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var nxt := cur + off
				if lookup.has(nxt) and not visited.has(nxt):
					visited[nxt] = true
					q.append(nxt)
		if comp.size() >= 6:
			basins.append(comp)
	basins.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size())
	return basins


func _spawn_water_crocodiles() -> void:
	if not is_instance_valid(grid) or not grid.is_underground:
		return
	var mid := str(grid.map_id)
	var surface_y := _water_surface_y_for_map(mid)
	if surface_y < -900.0:
		return
	var p_rect: Rect2i = grid.park_rect if (mid in ["patriki", "ostankino"] and grid.get("park_rect") != null) else Rect2i()
	var safe_water: Array[Vector2i] = []
	var all_water: Array[Vector2i] = []
	var cells_n: int = int(grid.CELLS)
	for cy in range(1, cells_n - 1):
		for cx in range(1, cells_n - 1):
			var wc := Vector2i(cx, cy)
			if int(grid.kind_at(wc)) != int(grid.Tile.WATER):
				continue
			if p_rect.has_area() and not p_rect.has_point(wc):
				continue
			all_water.append(wc)
			var n_ok := int(grid.kind_at(wc + Vector2i.UP)) == int(grid.Tile.WATER)
			var s_ok := int(grid.kind_at(wc + Vector2i.DOWN)) == int(grid.Tile.WATER)
			if n_ok and s_ok:
				safe_water.append(wc)
	var basins := _collect_water_basins(safe_water)
	if basins.is_empty() and all_water.size() >= 10:
		basins = _collect_water_basins(all_water)
	if basins.is_empty():
		return
	var croc_count := 1 if (mid in ["patriki", "ostankino"]) else (3 if mid == "metro_mayakovskaya" else 2)
	for ci in croc_count:
		var basin: Array = basins[ci % basins.size()]
		_spawn_water_croc(basin, surface_y)


func _next_croc_point(basin: Array, from_pos: Vector3, surface_y: float) -> Vector3:
	if basin.is_empty():
		return from_pos
	for _att in 10:
		var wc: Vector2i = basin[_rng.randi() % basin.size()]
		var wp: Vector3 = grid.cell_center(wc) + Vector3(_rng.randf_range(-0.35, 0.35), surface_y, _rng.randf_range(-0.35, 0.35))
		if wp.distance_to(from_pos) >= 4.5:
			return wp
	var fb: Vector2i = basin[_rng.randi() % basin.size()]
	return grid.cell_center(fb) + Vector3(0.0, surface_y, 0.0)


func _spawn_water_croc(basin: Array, surface_y: float) -> void:
	if basin.is_empty():
		return
	var start_cell: Vector2i = basin[_rng.randi() % basin.size()]
	var wp: Vector3 = grid.cell_center(start_cell) + Vector3(_rng.randf_range(-0.30, 0.30), surface_y, _rng.randf_range(-0.30, 0.30))
	var root := Node3D.new()
	root.name = "Ambient_water_croc_%d" % agents.size()
	root.position = wp
	var yaw := _rng.randf_range(0.0, TAU)
	root.rotation.y = yaw
	add_child(root)

	var body := Node3D.new()
	var sc := _rng.randf_range(1.24, 1.38) if (is_instance_valid(grid) and bool(grid.is_underground)) else _rng.randf_range(0.95, 1.10)
	body.scale = Vector3.ONE * sc
	root.add_child(body)
	if _croc_scene == null and ResourceLoader.exists("res://assets/models/water_crocodile.glb"):
		_croc_scene = load("res://assets/models/water_crocodile.glb") as PackedScene
	var head: Node3D = null
	var jaw: Node3D = null
	var tail_mid: Node3D = null
	var tail_tip: Node3D = null
	if _croc_scene != null:
		var mdl := _croc_scene.instantiate() as Node3D
		body.add_child(mdl)
		head = mdl.find_child("HeadPivot", true, false) as Node3D
		jaw = mdl.find_child("JawPivot", true, false) as Node3D
		tail_mid = mdl.find_child("TailMid", true, false) as Node3D
		tail_tip = mdl.find_child("TailTip", true, false) as Node3D
	else:
		_part(body, Vector3(0.0, 0.06, 0.0), Vector3(0.46, 0.24, 1.80), Color("#3b6938"))

	if _wake_mesh == null:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.34
		tm.outer_radius = 0.41
		tm.rings = 16
		tm.ring_segments = 4
		var wmat := StandardMaterial3D.new()
		wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wmat.albedo_color = Color(0.86, 0.96, 1.0, 0.34)
		tm.material = wmat
		_wake_mesh = tm
	# Eerie glowing yellow-green predator eyes so crocs stand out in the dark flooded metro collector
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.058
	eye_mesh.height = 0.116
	var eye_mat := StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color("#dcff42")
	var eye_parent: Node3D = head if is_instance_valid(head) else body
	var eye_pos_base := Vector3(0.0, 0.16, 0.24) if is_instance_valid(head) else Vector3(0.0, 0.22, 0.68)
	for ex: float in [-0.11, 0.11]:
		var eye := MeshInstance3D.new()
		eye.mesh = eye_mesh
		eye.material_override = eye_mat
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.position = eye_pos_base + Vector3(ex, 0.0, 0.0)
		eye_parent.add_child(eye)

	var wake1 := MeshInstance3D.new()
	wake1.mesh = _wake_mesh
	wake1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake1.position = Vector3(0.0, 0.015, -0.15)
	wake1.scale = Vector3(1.25, 0.14, 2.25)
	root.add_child(wake1)
	var wake2 := MeshInstance3D.new()
	wake2.mesh = _wake_mesh
	wake2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake2.position = Vector3(0.0, 0.01, -0.45)
	wake2.scale = Vector3(1.65, 0.14, 2.75)
	root.add_child(wake2)

	var ag: Dictionary = {
		"kind": "water_croc",
		"root": root,
		"body": body,
		"head": head,
		"jaw": jaw,
		"tail_mid": tail_mid,
		"tail_tip": tail_tip,
		"wake1": wake1,
		"wake2": wake2,
		"basin": basin,
		"surface_y": surface_y,
		"pos": wp,
		"yaw": yaw,
		"target": _next_croc_point(basin, wp, surface_y),
		"state": "calm",
		"flee_t": 0.0,
		"chomp_t": 0.0,
		"chomp_cd": _rng.randf_range(3.5, 8.0),
		"dive_t": 0.0,
		"respawn_cd": 0.0,
		"phase": _rng.randf_range(0.0, TAU),
		"click_streak": 0,
		"last_click_ms": 0
	}
	agents.append(ag)


func _tick_water_croc(ag: Dictionary, dt: float, _vis: bool) -> void:
	var root := ag.root as Node3D
	var body := ag.get("body") as Node3D
	var head := ag.get("head") as Node3D
	var jaw := ag.get("jaw") as Node3D
	var tail_mid := ag.get("tail_mid") as Node3D
	var tail_tip := ag.get("tail_tip") as Node3D
	var wake1 := ag.get("wake1") as MeshInstance3D
	var wake2 := ag.get("wake2") as MeshInstance3D
	var basin: Array = ag.get("basin", [])
	var surface_y := float(ag.get("surface_y", -0.24))

	var fleeing := false
	if float(ag.flee_t) > 0.0:
		ag.flee_t = maxf(0.0, float(ag.flee_t) - dt)
		fleeing = float(ag.flee_t) > 0.0
		if not fleeing:
			ag.state = "calm"

	var pos := Vector3(ag.pos)
	var to_tgt := Vector3(ag.target) - pos
	to_tgt.y = 0.0
	if to_tgt.length() < 0.95:
		ag.target = _next_croc_point(basin, pos, surface_y)
		to_tgt = Vector3(ag.target) - pos
		to_tgt.y = 0.0

	var desired_yaw := atan2(to_tgt.x, to_tgt.z) if to_tgt.length_squared() > 0.002 else float(ag.yaw)
	ag.yaw = lerp_angle(float(ag.yaw), desired_yaw, clampf(dt * (3.4 if fleeing else 1.2), 0.0, 1.0))

	var spd := 2.35 if fleeing else 0.68
	var forward := Vector3(sin(float(ag.yaw)), 0.0, cos(float(ag.yaw)))
	var next_pos := pos + forward * spd * dt
	next_pos.y = surface_y
	var next_cell: Vector2i = grid.world_to_cell(next_pos)
	var nose_cell: Vector2i = grid.world_to_cell(next_pos + forward * 1.15)
	var next_ok: bool = bool(grid.is_inside(next_cell)) and int(grid.kind_at(next_cell)) == int(grid.Tile.WATER)
	var nose_ok: bool = bool(grid.is_inside(nose_cell)) and int(grid.kind_at(nose_cell)) == int(grid.Tile.WATER)
	if next_ok and nose_ok:
		pos = next_pos
	else:
		ag.yaw = float(ag.yaw) + 1.65
		ag.target = _next_croc_point(basin, pos, surface_y)
	ag.pos = pos
	root.position = pos
	root.rotation.y = float(ag.yaw)

	# Occasional predator lunge with water splash in the flooded canal
	var lcd := float(ag.get("lunge_cd", _rng.randf_range(9.0, 16.0))) - dt
	if lcd <= 0.0 and not fleeing:
		lcd = _rng.randf_range(11.0, 19.0)
		ag.flee_t = 1.35
		ag.chomp_t = 0.85
		if _vis and is_instance_valid(effects):
			effects.spawn_water_splash(Vector3(pos.x, surface_y + 0.14, pos.z), false)
	ag["lunge_cd"] = lcd

	var ph := float(ag.phase)
	if is_instance_valid(body):
		body.position.y = sin(ph * 0.22) * 0.035 - (0.10 if fleeing else 0.0)
	if is_instance_valid(head):
		head.rotation.y = -sin(ph * 0.85) * 0.08
	if is_instance_valid(tail_mid):
		tail_mid.rotation.y = sin(ph * 0.85) * (0.42 if fleeing else 0.24)
	if is_instance_valid(tail_tip):
		tail_tip.rotation.y = sin(ph * 0.85 - 1.05) * (0.52 if fleeing else 0.30)

	# Periodic jaw snap / yawn (and immediate snap when clicked or startled)
	ag.chomp_cd = float(ag.chomp_cd) - dt
	if float(ag.chomp_cd) <= 0.0:
		ag.chomp_cd = _rng.randf_range(5.0, 11.0)
		ag.chomp_t = maxf(float(ag.chomp_t), 0.75)
	if float(ag.chomp_t) > 0.0:
		ag.chomp_t = maxf(0.0, float(ag.chomp_t) - dt)
	if is_instance_valid(jaw):
		var chomp_u := clampf(float(ag.chomp_t) / 0.75, 0.0, 1.0)
		jaw.rotation.x = sin(chomp_u * PI) * 0.42

	if is_instance_valid(wake1) and is_instance_valid(wake2):
		var w1 := fmod(ph * 0.22, 1.0)
		var w2 := fmod(ph * 0.22 + 0.5, 1.0)
		wake1.scale = Vector3(1.1 + w1 * 0.95, 0.14, 1.85 + w1 * 1.45)
		wake1.position.z = -0.15 - w1 * 0.55
		wake2.scale = Vector3(1.1 + w2 * 0.95, 0.14, 1.85 + w2 * 1.45)
		wake2.position.z = -0.15 - w2 * 0.55
	ag["bubble_cd"] = float(ag.get("bubble_cd", 0.35)) - dt
	if float(ag.bubble_cd) <= 0.0:
		ag["bubble_cd"] = 0.22 if fleeing else _rng.randf_range(0.55, 0.90)
		if is_instance_valid(effects) and _is_visible(pos):
			effects.spawn_water_bubbles(Vector3(pos.x, surface_y + 0.04, pos.z) - forward * 0.45, 3 if fleeing else 2)


func _is_safe_ground(cell: Vector2i, require_water_margin: bool = false) -> bool:
	if not grid.is_inside(cell) or not grid.is_walkable(cell):
		return false
	if not require_water_margin:
		return true
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var nc := cell + Vector2i(dx, dy)
			if grid.is_inside(nc) and int(grid.kind_at(nc)) == int(grid.Tile.WATER):
				return false
	return true


func _is_safe_pos(pos: Vector3) -> bool:
	var center: Vector2i = grid.world_to_cell(pos)
	if not _is_safe_ground(center):
		return false
	for off: Vector3 in [Vector3(0.36, 0.0, 0.0), Vector3(-0.36, 0.0, 0.0), Vector3(0.0, 0.0, 0.36), Vector3(0.0, 0.0, -0.36)]:
		var edge: Vector2i = grid.world_to_cell(pos + off)
		if not _is_safe_ground(edge):
			return false
	return true


func _nearest_walkable_cell(from_pos: Vector3) -> Vector2i:
	var c: Vector2i = grid.world_to_cell(from_pos)
	if _is_safe_ground(c):
		return c
	var best := c
	var best_d := 999999.0
	for r in range(1, 4):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var nc := c + Vector2i(dx, dz)
				if _is_safe_ground(nc):
					var d := Vector3(grid.cell_center(nc)).distance_squared_to(from_pos)
					if d < best_d:
						best_d = d
						best = nc
		if best_d < 999999.0:
			return best
	return c


func _trim_path(from_pos: Vector3, pts: PackedVector3Array) -> PackedVector3Array:
	if pts.size() <= 1:
		return pts
	var flat_d := Vector2(pts[0].x - from_pos.x, pts[0].z - from_pos.z).length()
	if flat_d < 0.72:
		return pts.slice(1)
	return pts


func _plan_wander_path(from_pos: Vector3, yaw: float) -> PackedVector3Array:
	if _spawn_pool.is_empty():
		return PackedVector3Array()
	var start_cell := _nearest_walkable_cell(from_pos)
	if not _is_safe_ground(start_cell):
		return PackedVector3Array()
	var start_wp: Vector3 = grid.cell_center(start_cell)
	var fwd := Vector2(sin(yaw), cos(yaw))
	var best_pts := PackedVector3Array()
	for attempt in 12:
		var cand := _spawn_pool[_rng.randi() % _spawn_pool.size()]
		var dest_wp: Vector3 = grid.cell_center(cand)
		var delta := Vector2(dest_wp.x - from_pos.x, dest_wp.z - from_pos.z)
		var dist := delta.length()
		if attempt < 8 and (dist < 8.0 or dist > 30.0):
			continue
		if attempt < 4 and dist > 0.5 and delta.normalized().dot(fwd) < 0.15:
			continue
		var pts: PackedVector3Array = grid.find_path(start_wp, dest_wp)
		if pts.size() >= 2:
			return _trim_path(from_pos, pts)
		elif pts.size() == 1 and best_pts.is_empty():
			best_pts = pts
	for _fb in 6:
		var cand := _spawn_pool[_rng.randi() % _spawn_pool.size()]
		var pts: PackedVector3Array = grid.find_path(start_wp, grid.cell_center(cand))
		if not pts.is_empty():
			return _trim_path(from_pos, pts)
	return best_pts


func _plan_flee_path(from_pos: Vector3, threat_pos: Vector3, cur_yaw: float) -> PackedVector3Array:
	var start_cell := _nearest_walkable_cell(from_pos)
	if not _is_safe_ground(start_cell):
		return PackedVector3Array()
	var start_wp: Vector3 = grid.cell_center(start_cell)
	var away := Vector2(from_pos.x - threat_pos.x, from_pos.z - threat_pos.z)
	if away.length_squared() < 0.01:
		away = Vector2(sin(cur_yaw), cos(cur_yaw))
	else:
		away = away.normalized()
	var fwd := Vector2(sin(cur_yaw), cos(cur_yaw))
	var candidates: Array[Dictionary] = []
	for dir_i in 8:
		var ang := float(dir_i) * TAU / 8.0
		var dir_v := Vector2(cos(ang), sin(ang))
		for steps_out: int in [6, 9]:
			var nc := start_cell + Vector2i(roundi(dir_v.x * steps_out), roundi(dir_v.y * steps_out))
			if not _is_safe_ground(nc, true):
				continue
			var wp: Vector3 = grid.cell_center(nc)
			var to_c := Vector2(wp.x - threat_pos.x, wp.z - threat_pos.z)
			var move_d := Vector2(wp.x - from_pos.x, wp.z - from_pos.z).normalized()
			var score := to_c.length() + move_d.dot(away) * 6.5 + move_d.dot(fwd) * 1.5
			candidates.append({"cell": nc, "score": score})
	if not _spawn_pool.is_empty():
		for _si in 6:
			var pc := _spawn_pool[_rng.randi() % _spawn_pool.size()]
			if not _is_safe_ground(pc, true):
				continue
			var wp: Vector3 = grid.cell_center(pc)
			var move_d := Vector2(wp.x - from_pos.x, wp.z - from_pos.z)
			if move_d.length_squared() < 16.0:
				continue
			var score := Vector2(wp.x - threat_pos.x, wp.z - threat_pos.z).length() + move_d.normalized().dot(away) * 5.0
			candidates.append({"cell": pc, "score": score})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.score) > float(b.score))

	var fallback_pts := PackedVector3Array()
	var thr_dist := Vector2(from_pos.x - threat_pos.x, from_pos.z - threat_pos.z).length()
	var checked := 0
	for cand: Dictionary in candidates:
		if checked >= 6:
			break
		checked += 1
		var dest_wp: Vector3 = grid.cell_center(cand.cell as Vector2i)
		var pts: PackedVector3Array = _trim_path(from_pos, grid.find_path(start_wp, dest_wp))
		if pts.is_empty():
			continue
		if fallback_pts.is_empty():
			fallback_pts = pts
		var first_d := Vector2(pts[0].x - threat_pos.x, pts[0].z - threat_pos.z).length()
		if first_d >= thr_dist - 0.8 or thr_dist > 5.5:
			return pts
	return fallback_pts if not fallback_pts.is_empty() else _plan_wander_path(from_pos, cur_yaw)


func _next_wander_point(from_pos: Vector3, yaw: float) -> Vector3:
	for attempt in 10:
		var a := yaw + _rng.randf_range(-1.1, 1.1) if attempt < 4 else _rng.randf_range(0.0, TAU)
		var dist := _rng.randf_range(3.5, 9.0)
		var cand := from_pos + Vector3(sin(a), 0.0, cos(a)) * dist
		var cell: Vector2i = grid.world_to_cell(cand)
		if not _is_safe_ground(cell, true):
			continue
		var path_ok := true
		for s in range(1, 6):
			var probe: Vector3 = from_pos.lerp(cand, float(s) / 5.0)
			if not _is_safe_pos(probe):
				path_ok = false
				break
		if path_ok:
			return grid.cell_center(cell)
	return grid.cell_center(_pick_free_cell())


func _is_visible(pos: Vector3) -> bool:
	return not is_instance_valid(fog) or bool(fog.world_visible(pos))


func _say(pos: Vector3, text: String, col: Color, force: bool = false) -> void:
	if not is_instance_valid(tactics) or not _is_visible(pos):
		return
	if not force and _popup_cd > 0.0:
		return
	if not force:
		_popup_cd = 4.8
	tactics.add_popup(pos + Vector3.UP * 0.75, text, col)


func advance(dt: float) -> void:
	_popup_cd = maxf(0.0, _popup_cd - dt)
	_advance_mkad_traffic(dt)
	_advance_kremlin_chimes(dt)
	_advance_metro_ghost_train(dt)
	for ag: Dictionary in agents:
		var kind: String = str(ag.kind)
		var root: Node3D = ag.root
		if not is_instance_valid(root):
			continue
		if float(ag.respawn_cd) > 0.0:
			ag.respawn_cd = float(ag.respawn_cd) - dt
			root.visible = false
			if float(ag.respawn_cd) <= 0.0:
				_respawn_agent(ag)
			continue

		var pos: Vector3 = ag.pos
		var vis := _is_visible(pos)
		root.visible = vis
		ag.phase = float(ag.phase) + dt * (12.0 if str(ag.state) != "calm" else 5.5)

		if kind == "pigeons":
			_tick_pigeons(ag, dt, vis)
			continue
		if kind == "pond_swan":
			_tick_pond_swan(ag, dt, vis)
			continue
		if kind == "water_croc":
			_tick_water_croc(ag, dt, vis)
			continue

		if float(ag.turbo_t) > 0.0:
			ag.turbo_t = maxf(0.0, float(ag.turbo_t) - dt)

		var nearest_dist := 9999.0
		var threat_pos := Vector3.ZERO
		var threat_heavy := false
		if is_instance_valid(combat):
			for u: Dictionary in combat.units.values():
				var up: Vector3 = Vector3(u.pos)
				var d := pos.distance_to(up)
				if d < nearest_dist:
					nearest_dist = d
					threat_pos = up
					threat_heavy = str(u.kind) in HEAVY_VEHICLES

		if threat_heavy:
			var trample_r := 1.20 if kind == "peace_rover" else (0.75 if kind == "rat" else 1.05)
			if nearest_dist <= trample_r:
				if kind == "peace_rover":
					_destroy_rover(ag, threat_pos)
				elif kind == "rat":
					ag.respawn_cd = 25.0
					root.visible = false
				else:
					_blast_civilian(ag, threat_pos, false)
				continue

		var flee_r := 5.2 if kind == "rat" else 6.8
		ag.repath_cd = maxf(0.0, float(ag.get("repath_cd", 0.0)) - dt)
		var cur_path: PackedVector3Array = ag.get("path", PackedVector3Array())
		var p_idx: int = int(ag.get("path_idx", 0))
		if nearest_dist < flee_r:
			var was_calm := str(ag.state) == "calm"
			ag.state = "flee"
			ag.flee_t = 4.5
			if was_calm and vis:
				_emit_flee_line(ag, false)
			var need_flee_path := was_calm or cur_path.is_empty() or p_idx >= cur_path.size()
			if not need_flee_path and float(ag.repath_cd) <= 0.0 and nearest_dist < 5.5:
				var next_wp := cur_path[p_idx]
				var cur_thr := Vector2(pos.x - threat_pos.x, pos.z - threat_pos.z).length()
				var wp_thr := Vector2(next_wp.x - threat_pos.x, next_wp.z - threat_pos.z).length()
				if wp_thr < cur_thr - 0.65:
					need_flee_path = true
			if need_flee_path:
				cur_path = _plan_flee_path(pos, threat_pos, float(ag.yaw))
				p_idx = 0
				ag.path = cur_path
				ag.path_idx = 0
				ag.repath_cd = 1.25
		elif float(ag.flee_t) > 0.0:
			ag.flee_t = maxf(0.0, float(ag.flee_t) - dt)
			if float(ag.flee_t) <= 0.0:
				ag.state = "calm"
				cur_path = _plan_wander_path(pos, float(ag.yaw))
				p_idx = 0
				ag.path = cur_path
				ag.path_idx = 0
				ag.repath_cd = 0.6

		if cur_path.is_empty() or p_idx >= cur_path.size():
			if str(ag.state) == "flee" and nearest_dist < 14.0:
				cur_path = _plan_flee_path(pos, threat_pos, float(ag.yaw))
			else:
				cur_path = _plan_wander_path(pos, float(ag.yaw))
			p_idx = 0
			ag.path = cur_path
			ag.path_idx = 0
			ag.repath_cd = 1.0

		var wp := Vector3(ag.target)
		while not cur_path.is_empty() and p_idx < cur_path.size():
			wp = cur_path[p_idx]
			if Vector2(wp.x - pos.x, wp.z - pos.z).length() < 0.55:
				p_idx += 1
				ag.path_idx = p_idx
			else:
				break
		if p_idx >= cur_path.size() and not cur_path.is_empty():
			cur_path = PackedVector3Array()
			ag.path = cur_path
			ag.path_idx = 0

		var speed := 1.35
		if kind == "peace_rover":
			speed = 5.4 if float(ag.turbo_t) > 0.0 else (4.1 if str(ag.state) == "flee" else 2.1)
		elif kind == "rat":
			speed = 4.4 if str(ag.state) == "flee" else 2.2
		elif str(ag.state) == "flee":
			speed = 4.5 if float(ag.turbo_t) > 0.0 else 3.6

		var prev_yaw := float(ag.yaw)
		var yaw_delta := 0.0
		var move_speed := 0.0
		if float(ag.get("pause_t", 0.0)) > 0.0:
			ag.pause_t = maxf(0.0, float(ag.get("pause_t", 0.0)) - dt)
		else:
			var desired_dir := wp - pos
			desired_dir.y = 0.0
			move_speed = speed
			if desired_dir.length_squared() > 0.002:
				desired_dir = desired_dir.normalized()
				var target_yaw := atan2(desired_dir.x, desired_dir.z)
				var diff := angle_difference(prev_yaw, target_yaw)
				var max_turn := 5.4 if (str(ag.state) == "flee" or float(ag.turbo_t) > 0.0) else 3.2
				if kind != "peace_rover":
					max_turn = 7.5 if str(ag.state) == "flee" else 5.5
				var step_yaw := clampf(diff, -max_turn * dt, max_turn * dt)
				ag.yaw = wrapf(prev_yaw + step_yaw, -PI, PI)
				yaw_delta = step_yaw
				if kind == "peace_rover":
					var post_diff := absf(angle_difference(float(ag.yaw), target_yaw))
					var turn_factor := 0.0 if post_diff > 1.25 else clampf(cos(post_diff), 0.18, 1.0)
					move_speed *= turn_factor

			var step_dir := Vector3(sin(float(ag.yaw)), 0.0, cos(float(ag.yaw)))
			var next_pos := pos + step_dir * move_speed * dt
			var mid_pos := pos.lerp(next_pos, 0.5)
			if move_speed <= 0.001:
				pass
			elif _is_safe_pos(next_pos) and _is_safe_pos(mid_pos):
				pos = next_pos
				ag.stuck_t = 0.0
			elif not bool(grid.is_walkable(grid.world_to_cell(pos))):
				var safe_wp: Vector3 = grid.cell_center(_nearest_walkable_cell(pos))
				var esc := safe_wp - pos
				esc.y = 0.0
				if esc.length_squared() > 0.001:
					pos += esc.normalized() * minf(esc.length(), speed * dt)
				ag.path = PackedVector3Array()
				ag.path_idx = 0
			else:
				ag.stuck_t = float(ag.get("stuck_t", 0.0)) + dt
				ag.path = PackedVector3Array()
				ag.path_idx = 0
				ag.repath_cd = 0.0
				if float(ag.stuck_t) > 2.0:
					ag.stuck_t = 0.0
					ag.pause_t = 0.45

		ag.pos = pos
		root.position = pos
		root.rotation.y = float(ag.yaw)

		var body: Node3D = ag.get("body")
		if is_instance_valid(body):
			if kind == "peace_rover":
				var ldr: Node3D = ag.get("lidar")
				if is_instance_valid(ldr):
					ldr.rotation.y += dt * (7.5 if str(ag.state) == "flee" else 3.5)
				var flg: Node3D = ag.get("flag")
				if is_instance_valid(flg):
					flg.rotation.y = sin(float(ag.phase)) * 0.24
				var hz: Node3D = ag.get("hazard")
				if is_instance_valid(hz):
					hz.visible = (str(ag.state) == "flee" or float(ag.turbo_t) > 0.0) and fmod(float(ag.phase), 2.0) < 1.0
				for w_node: Node3D in (ag.get("wheels", []) as Array):
					if is_instance_valid(w_node):
						w_node.rotation.x += move_speed * dt / 0.105
				body.position.y = absf(sin(float(ag.phase))) * (0.012 if str(ag.state) == "flee" else 0.005)
				var turn_rate := yaw_delta / maxf(0.001, dt)
				body.rotation.z = clampf(-turn_rate * 0.028, -0.10, 0.10)
				body.rotation.x = clampf(move_speed * 0.012 if str(ag.state) == "flee" else 0.0, 0.0, 0.06)
			elif kind == "rat":
				body.rotation.y = sin(float(ag.phase) * 1.6) * 0.22
			else:
				var fleeing_c := str(ag.state) == "flee"
				var ph_c := float(ag.phase)
				var walk_mix := clampf(move_speed / 1.35, 0.0, 1.0)
				var stride := (0.82 if fleeing_c else 0.44) * walk_mix
				var ll := ag.get("leg_l") as Node3D
				var lr := ag.get("leg_r") as Node3D
				var al := ag.get("arm_l") as Node3D
				var ar := ag.get("arm_r") as Node3D
				var hd := ag.get("head") as Node3D
				if is_instance_valid(ll):
					ll.rotation.x = sin(ph_c) * stride
				if is_instance_valid(lr):
					lr.rotation.x = -sin(ph_c) * stride
				if is_instance_valid(al):
					al.rotation.x = -sin(ph_c) * stride * 0.65
				if is_instance_valid(ar):
					ar.rotation.x = sin(ph_c) * stride * 0.36
				if is_instance_valid(hd):
					hd.rotation.y = sin(ph_c * 0.42) * (0.26 if fleeing_c else 0.14)
				body.position.y = -absf(sin(ph_c)) * (0.020 if fleeing_c else 0.010) * walk_mix
				body.rotation.x = (0.12 if fleeing_c else 0.03) * walk_mix
				body.rotation.z = cos(ph_c) * (0.05 if fleeing_c else 0.02) * walk_mix


func _tick_pigeons(ag: Dictionary, dt: float, vis: bool) -> void:
	var flock: Array = ag.birds
	var pos: Vector3 = ag.pos
	if str(ag.state) == "flying":
		ag.fly_t = float(ag.fly_t) + dt
		var ft: float = float(ag.fly_t)
		for b: Dictionary in flock:
			var bn: Node3D = b.node
			if not is_instance_valid(bn):
				continue
			var prev_p := bn.position
			var ang: float = float(b.phase) + ft * 1.15
			var rad: float = 0.6 + ft * 3.6
			var next_p := Vector3(b.base) + Vector3(cos(ang) * rad, ft * 2.4 + ft * ft * 0.45, sin(ang) * rad)
			var vel := next_p - prev_p
			bn.position = next_p
			if vel.length_squared() > 0.0001:
				bn.rotation.y = atan2(vel.x, vel.z)
				bn.rotation.x = -0.26
				bn.rotation.z = -0.22
			var flap_p: float = float(b.phase) + ft * 18.0
			var lw: Node3D = b.lw
			var rw: Node3D = b.rw
			if is_instance_valid(lw):
				lw.rotation.z = sin(flap_p) * 0.68
			if is_instance_valid(rw):
				rw.rotation.z = -sin(flap_p) * 0.68
		if ft >= 3.8:
			ag.respawn_cd = 22.0
			(ag.root as Node3D).visible = false
		return

	for b: Dictionary in flock:
		var bn: Node3D = b.node
		if is_instance_valid(bn):
			var peck := sin(float(ag.phase) * 1.4 + float(b.phase))
			bn.position = Vector3(b.base) + Vector3(0.0, maxf(0.0, peck) * 0.015, 0.0)
			bn.rotation.x = maxf(0.0, peck) * 0.26
			bn.rotation.z = 0.0
			var lw: Node3D = b.lw
			var rw: Node3D = b.rw
			if is_instance_valid(lw):
				lw.rotation.z = 0.85
			if is_instance_valid(rw):
				rw.rotation.z = -0.85
	if is_instance_valid(combat):
		for u: Dictionary in combat.units.values():
			if pos.distance_to(Vector3(u.pos)) < 5.5:
				_startle_pigeons(ag, vis)
				return


func _startle_pigeons(ag: Dictionary, vis: bool) -> void:
	if str(ag.state) == "flying":
		return
	ag.state = "flying"
	ag.fly_t = 0.0
	if vis:
		_say(ag.pos, "Курлык!", Color("#d8e3e8"), false)


func _emit_flee_line(ag: Dictionary, force: bool) -> void:
	var kind: String = str(ag.kind)
	if kind == "rat":
		_say(ag.pos, "Пи-пи!", Color("#d4b4a8"), force)
	elif kind == "peace_rover":
		var line: String = ROVER_FLEE_LINES[_rng.randi() % ROVER_FLEE_LINES.size()]
		_say(ag.pos, line, Color("#ffe07d"), force)
	else:
		var line: String
		var no_police: bool = kind == "metro_worker" or (is_instance_valid(grid) and bool(grid.get("is_underground")))
		if not no_police and _rng.randf() < 0.38:
			line = POLICE_LINE
		else:
			var pool: Array = CIV_FLEE_LINES.get(kind, CIV_FLEE_LINES["metro_worker"] if no_police else [POLICE_LINE])
			line = str(pool[_rng.randi() % pool.size()])
		_say(ag.pos, line, Color("#ffcf87"), force)


func _destroy_rover(ag: Dictionary, src_pos: Vector3) -> void:
	var p: Vector3 = ag.pos
	var dir := (p - src_pos).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector3.UP
	if is_instance_valid(effects):
		effects.spawn_armor_hit(p + Vector3.UP * 0.35, dir, true)
		effects.spawn_rubble_chip(p + Vector3.UP * 0.25)
	if is_instance_valid(sound):
		sound.play("hit_armor", -5.0 + sound.atten_for(p), 1.15, 0.12)
	if _is_visible(p):
		_say(p, TranslationServer.translate("ЗАКАЗ #%d НЕ ДОСТАВЛЕН!") % int(ag.order_no), Color("#ffd85e"), true)
		if is_instance_valid(hud) and hud.has_method("add_feed"):
			hud.add_feed(TranslationServer.translate("Заказ #%d не доставлен — ровер подбит!") % int(ag.order_no), Color("#ffd85e"), "blast")
	ag.respawn_cd = 42.0
	(ag.root as Node3D).visible = false


func _blast_civilian(ag: Dictionary, src_pos: Vector3, heavy: bool) -> void:
	var p: Vector3 = ag.pos
	var dir := (p - src_pos).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector3.UP
	if is_instance_valid(effects):
		effects.spawn_infantry_tumble(p, dir, 1)
		effects.dust(p, dir, false)
	if is_instance_valid(sound):
		sound.play_infantry_scream(p)
	if _is_visible(p):
		var kind := str(ag.kind)
		var is_under := is_instance_valid(grid) and bool(grid.get("is_underground"))
		var line := "Осторожнее на перегоне!" if (is_under or kind == "metro_worker") else (POLICE_LINE if _rng.randf() < 0.55 else "Вы за это ответите!")
		_say(p, line, Color("#ff9d82"), true)
	ag.respawn_cd = 40.0
	(ag.root as Node3D).visible = false


func _respawn_agent(ag: Dictionary) -> void:
	var c := _pick_free_cell()
	var wp: Vector3 = grid.cell_center(c)
	ag.pos = wp
	ag.yaw = _rng.randf_range(0.0, TAU)
	ag.path = _plan_wander_path(wp, float(ag.yaw))
	ag.path_idx = 0
	ag.repath_cd = 0.0
	ag.stuck_t = 0.0
	ag.pause_t = 0.0
	ag.target = (ag.path as PackedVector3Array)[-1] if not (ag.path as PackedVector3Array).is_empty() else wp
	ag.state = "calm"
	ag.flee_t = 0.0
	ag.turbo_t = 0.0
	ag.fly_t = 0.0
	ag.click_streak = 0
	var root: Node3D = ag.root
	root.position = wp
	root.rotation.y = float(ag.yaw)
	if str(ag.kind) == "pigeons":
		for b: Dictionary in ag.birds:
			var bn: Node3D = b.node
			if is_instance_valid(bn):
				bn.position = Vector3(b.base)
				(b.lw as Node3D).rotation.z = 0.0
				(b.rw as Node3D).rotation.z = 0.0
	var hz: Variant = ag.get("hazard")
	if hz != null and is_instance_valid(hz):
		(hz as Node3D).visible = false
	root.visible = _is_visible(wp)


func on_explosion(pos: Vector3, heavy: bool) -> void:
	var rover_r := 4.8 if heavy else 3.0
	for ag: Dictionary in agents:
		if float(ag.respawn_cd) > 0.0:
			continue
		var kind: String = str(ag.kind)
		var d := Vector3(ag.pos).distance_to(pos)
		if kind == "pigeons":
			if d <= 12.0:
				_startle_pigeons(ag, _is_visible(ag.pos))
		elif kind == "pond_swan":
			if d <= 14.0:
				ag.state = "flee"
				ag.flee_t = maxf(float(ag.flee_t), 4.5)
				ag.flap_t = maxf(float(ag.flap_t), 2.2)
				ag.target = _next_pond_point(Vector3(ag.pos), float(ag.yaw))
				if _is_visible(ag.pos):
					_say(ag.pos, SWAN_STARTLE_LINES[_rng.randi() % SWAN_STARTLE_LINES.size()], Color("#d8f0ff"), false)
		elif kind == "water_croc":
			if d <= 15.0:
				ag.state = "flee"
				ag.flee_t = maxf(float(ag.flee_t), 5.0)
				ag.chomp_t = maxf(float(ag.chomp_t), 0.8)
				ag.target = _next_croc_point(ag.get("basin", []) as Array, Vector3(ag.pos), float(ag.get("surface_y", -0.24)))
				if is_instance_valid(effects) and _is_visible(ag.pos):
					effects.spawn_water_splash(Vector3(ag.pos.x, float(ag.get("surface_y", -0.24)) + 0.14, ag.pos.z), heavy)
				if is_instance_valid(sound) and _is_visible(ag.pos):
					sound.play_water_splash(heavy, Vector3(ag.pos))
				if _is_visible(ag.pos):
					_say(ag.pos, CROC_STARTLE_LINES[_rng.randi() % CROC_STARTLE_LINES.size()], Color("#98f5a8"), false)
		elif kind == "peace_rover":
			if d <= rover_r:
				_destroy_rover(ag, pos)
			elif d <= 11.5:
				_flee_from(ag, pos, 5.0)
				_emit_flee_line(ag, false)
		elif kind == "rat":
			if d <= 10.0:
				_flee_from(ag, pos, 4.5)
		else:
			if heavy and d <= 3.6:
				_blast_civilian(ag, pos, true)
			elif d <= 11.5:
				_flee_from(ag, pos, 5.0)
				_emit_flee_line(ag, false)


func _flee_from(ag: Dictionary, src_pos: Vector3, dur: float) -> void:
	ag.state = "flee"
	ag.flee_t = maxf(float(ag.flee_t), dur)
	var pts: PackedVector3Array = _plan_flee_path(Vector3(ag.pos), src_pos, float(ag.yaw))
	ag.path = pts
	ag.path_idx = 0
	ag.repath_cd = 1.25


func try_click(world_pos: Vector3) -> bool:
	var best: Dictionary = {}
	var best_d := 2.35
	for ag: Dictionary in agents:
		if float(ag.respawn_cd) > 0.0:
			continue
		var ak: String = str(ag.kind)
		if ak == "pigeons" and str(ag.state) == "flying":
			continue
		if not _is_visible(ag.pos):
			continue
		var limit := 2.35 if ak == "water_croc" else (2.05 if ak == "pond_swan" else 1.65)
		var d := Vector2(float(ag.pos.x) - world_pos.x, float(ag.pos.z) - world_pos.z).length()
		if d <= limit and d < best_d:
			best_d = d
			best = ag
	if best.is_empty():
		return false

	var kind: String = str(best.kind)
	if kind == "water_croc":
		best.state = "flee"
		best.flee_t = 3.5
		best.chomp_t = 0.9
		best.target = _next_croc_point(best.get("basin", []) as Array, Vector3(best.pos), float(best.get("surface_y", -0.24)))
		if is_instance_valid(effects) and _is_visible(best.pos):
			effects.spawn_water_splash(Vector3(best.pos.x, float(best.get("surface_y", -0.24)) + 0.14, best.pos.z), false)
		if is_instance_valid(sound):
			sound.play_water_splash(false, Vector3(best.pos))
			sound.play("grunt", -6.5)
		_say(best.pos, CROC_CALM_LINES[_rng.randi() % CROC_CALM_LINES.size()], Color("#98f5a8"), true)
		return true
	if kind == "pond_swan":
		best.state = "flee"
		best.flee_t = 3.6
		best.flap_t = 2.0
		best.target = _next_pond_point(Vector3(best.pos), float(best.yaw))
		if is_instance_valid(sound):
			sound.play("honk", -5.5)
		_say(best.pos, SWAN_CALM_LINES[_rng.randi() % SWAN_CALM_LINES.size()], Color("#fff4c4"), true)
		return true
	if kind == "pigeons":
		_startle_pigeons(best, true)
		if is_instance_valid(sound):
			sound.play("click", -8.5)
		return true
	if kind == "rat":
		_flee_from(best, world_pos, 4.0)
		_say(best.pos, "Пи-пи!", Color("#d4b4a8"), true)
		if is_instance_valid(sound):
			sound.play("click", -9.0)
		return true

	var now := Time.get_ticks_msec()
	if now - int(best.last_click_ms) < 5000:
		best.click_streak = int(best.click_streak) + 1
	else:
		best.click_streak = 1
	best.last_click_ms = now
	var streak := int(best.click_streak)

	if streak >= 5:
		best.click_streak = 0
		best.turbo_t = 5.0
		_flee_from(best, world_pos, 5.0)
		if is_instance_valid(sound):
			sound.play("alert", -7.0)
		if kind == "peace_rover":
			_say(best.pos, "5 кликов! С вас 500 руб. за ложный вызов!", Color("#ffd85e"), true)
		elif kind == "metro_worker" or (is_instance_valid(grid) and bool(grid.get("is_underground"))):
			_say(best.pos, "Закрытая зона! Освободите тоннель!", Color("#ff9d82"), true)
		else:
			_say(best.pos, "ВСЁ! Я сейчас реально полицию вызову!", Color("#ff9d82"), true)
		return true

	if is_instance_valid(sound):
		sound.play("click", -7.0)
	if kind == "peace_rover":
		var pool := ROVER_CALM_LINES
		var txt: String = pool[(streak - 1 + _rng.randi()) % pool.size()]
		_say(best.pos, txt, Color("#ffe8a3"), true)
	else:
		var no_police := kind == "metro_worker" or (is_instance_valid(grid) and bool(grid.get("is_underground")))
		if not no_police and streak >= 3:
			_say(best.pos, POLICE_LINE, Color("#ffd494"), true)
		else:
			var pool: Array = CIV_CALM_LINES.get(kind, CIV_CALM_LINES["metro_worker"] if no_police else [POLICE_LINE])
			var txt: String = str(pool[(streak - 1 + _rng.randi()) % pool.size()])
			_say(best.pos, txt, Color("#e6ecea"), true)
	return true


func _advance_kremlin_chimes(dt: float) -> void:
	if _kremlin_chime_cd < 0.0:
		return
	_kremlin_chime_cd -= dt
	if _kremlin_chime_cd <= 0.0:
		_kremlin_chime_cd = 55.0
		if is_instance_valid(sound) and sound.has_method("play"):
			sound.play("kremlin_chimes", -6.5, 1.0)
		if _kremlin_chime_first:
			_kremlin_chime_first = false
			if is_instance_valid(hud) and hud.has_method("add_feed"):
				hud.add_feed("Бой курантов на Спасской башне — штурм Кремля!", Color("#ffd86b"), "info")


func _setup_metro_ghost_train() -> void:
	if not is_instance_valid(grid):
		return
	var step := float(grid.STEP)
	var half := float(grid.HALF_WORLD)
	var mid := str(grid.map_id)
	# Glide spectrally along the deep rail / flooded collector axis
	_ghost_z = (25.5 if mid == "metro_mayakovskaya" else 23.5) * step - half
	_ghost_dir = 1.0
	_ghost_active = false
	_ghost_cd = 11.5

	var train := Node3D.new()
	train.name = "MetroPhantomTrain"
	train.visible = false

	var body_mat := StandardMaterial3D.new()
	body_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	body_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	body_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	body_mat.albedo_color = Color(0.26, 0.78, 1.0, 0.34)
	var win_mat := StandardMaterial3D.new()
	win_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	win_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	win_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	win_mat.albedo_color = Color(0.76, 0.96, 1.0, 0.72)
	var head_sh := Shader.new()
	head_sh.code = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded, fog_disabled, shadows_disabled;
uniform vec3 beam_color = vec3(0.68, 0.95, 1.0);
uniform float intensity = 0.34;
uniform float half_height = 4.75;
uniform float invert_dir = 0.0;
varying float h_t;
void vertex() {
	float t = clamp((VERTEX.y + half_height) / max(0.001, half_height * 2.0), 0.0, 1.0);
	h_t = mix(t, 1.0 - t, invert_dir);
}
void fragment() {
	float fresnel = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.1);
	float along = smoothstep(0.0, 0.14, h_t) * pow(clamp(1.0 - h_t, 0.0, 1.0), 1.85);
	ALBEDO = beam_color;
	ALPHA = fresnel * along * intensity;
}
"""
	var head_mat := ShaderMaterial.new()
	head_mat.shader = head_sh
	head_mat.set_shader_parameter("beam_color", Vector3(0.68, 0.95, 1.0))
	head_mat.set_shader_parameter("intensity", 0.34)
	head_mat.set_shader_parameter("half_height", 4.75)
	head_mat.set_shader_parameter("invert_dir", 0.0)

	var car_mesh := BoxMesh.new()
	car_mesh.size = Vector3(6.4, 2.25, 1.75)
	var win_mesh := BoxMesh.new()
	win_mesh.size = Vector3(5.6, 0.62, 1.82)
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 1.65
	beam_mesh.bottom_radius = 0.16
	beam_mesh.height = 9.5
	beam_mesh.radial_segments = 24
	beam_mesh.rings = 4
	beam_mesh.cap_top = false
	beam_mesh.cap_bottom = false

	# 3-car ghostly spectral subway train
	for ci in 3:
		var ox := (float(ci) - 1.0) * 6.9
		var car := MeshInstance3D.new()
		car.mesh = car_mesh
		car.material_override = body_mat
		car.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		car.position = Vector3(ox, 1.45, 0.0)
		train.add_child(car)
		var win := MeshInstance3D.new()
		win.mesh = win_mesh
		win.material_override = win_mat
		win.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		win.position = Vector3(ox, 1.72, 0.0)
		train.add_child(win)

	# Cold spectral twin headlight cone (+X front)
	var hcone := MeshInstance3D.new()
	hcone.mesh = beam_mesh
	hcone.material_override = head_mat
	hcone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hcone.position = Vector3(14.8, 1.35, 0.0)
	hcone.rotation = Vector3(0.0, 0.0, -PI * 0.5)
	train.add_child(hcone)

	# Third-rail spark glow strips under cars
	var spk_mesh := BoxMesh.new()
	spk_mesh.size = Vector3(1.1, 0.35, 0.35)
	for si in 4:
		var spk := MeshInstance3D.new()
		spk.name = "RailSpark_%d" % si
		spk.mesh = spk_mesh
		spk.material_override = win_mat
		spk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spk.position = Vector3(-7.0 + float(si) * 4.8, 0.30, 0.95)
		train.add_child(spk)

	add_child(train)
	_ghost_train = train


func _advance_metro_ghost_train(dt: float) -> void:
	if not is_instance_valid(_ghost_train):
		return
	if not _ghost_active:
		if _ghost_cd < 0.0:
			return
		_ghost_cd -= dt
		if _ghost_cd <= 0.0:
			_ghost_active = true
			_ghost_dir = 1.0 if _rng.randf() < 0.5 else -1.0
			_ghost_train.position = Vector3(-56.0 if _ghost_dir > 0.0 else 56.0, 0.15, _ghost_z)
			_ghost_train.rotation.y = 0.0 if _ghost_dir > 0.0 else PI
			_ghost_train.visible = true
			if is_instance_valid(sound) and sound.has_method("play"):
				sound.play("ghost_train", -7.5, _rng.randf_range(0.92, 1.05))
			if _ghost_first:
				_ghost_first = false
				if is_instance_valid(hud) and hud.has_method("add_feed"):
					hud.add_feed("По тоннелю пролетел фантомный состав — контактный рельс искрит!", Color("#6ee8ff"), "info")
		return

	_ghost_train.position.x += _ghost_dir * 32.0 * dt
	_ghost_train.position.y = 0.15 + sin(_mkad_t * 24.0) * 0.04
	# Flicker electric third-rail sparks under the spectral wheels
	for si in 4:
		var spk := _ghost_train.get_node_or_null("RailSpark_%d" % si) as Node3D
		if spk != null:
			var flash := _rng.randf() < 0.42
			spk.visible = flash
			if flash:
				spk.scale = Vector3(_rng.randf_range(0.7, 2.1), _rng.randf_range(0.6, 1.8), _rng.randf_range(0.7, 1.6))
	if absf(_ghost_train.position.x) > 58.0:
		_ghost_active = false
		_ghost_train.visible = false
		_ghost_cd = _rng.randf_range(26.0, 38.0)
