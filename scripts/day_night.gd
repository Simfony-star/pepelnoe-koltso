extends Node

# Smooth 24-hour Moscow Day/Night controller for gl_compatibility WebGL2.
# Drives Sun/Moon directional light, ProceduralSkyMaterial, WorldEnvironment,
# Moskva River water reflections, FogOfWar night readability, city window/streetlamp
# illumination, and 3D depth-projected vehicle headlights.

const VehicleLights := preload("res://scripts/vehicle_lights.gd")

signal phase_changed(hour: float, night_amount: float)

const CYCLE_SECONDS := 720.0 # 12 minutes per full 24h cycle

static var current_night := 0.0
static var current_hour := 15.2

var hour := 15.2
var _last_sky_hour := -99.0
var _apply_accum := 0.0
var _is_web := OS.has_feature("web")
var paused := false
var underground_mode := false
var underground_theme := ""
var sun: DirectionalLight3D
var bounce: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var pano_sky: PanoramaSkyMaterial
var _sky_day_tex: Texture2D
var _sky_storm_tex: Texture2D
var _using_storm_hdri := false
var water_mat: ShaderMaterial
var city_lamp_mat: ShaderMaterial
var paving_mat: ShaderMaterial
var weathered_mats: Array[ShaderMaterial] = []
var decal_mats: Array[ShaderMaterial] = []
var fxaa_mat: ShaderMaterial
var god_rays_mat: ShaderMaterial
var _rain_amount := 0.0
var lamp_pool_node: Node3D
var fog_node: Node

# Keyframes sorted by hour (0..24) — tuned for Filmic RA3 contrast: warm golden daylight,
# rich cool indigo shadows, crisp building highlights, and luminous moonlit nights.
const KEYS := [
	{
		"h": 0.0,
		"sky_top": Color("#183264"), "sky_hor": Color("#365c96"), "gnd_hor": Color("#2c3b54"),
		"sun_col": Color("#bcd6ff"), "sun_e": 1.00, "pitch": -0.64, "yaw": 0.55,
		"amb_col": Color("#7b9cd6"), "amb_e": 0.72, "exp": 1.10, "glow": 0.56, "sat": 1.06,
		"w_deep": Color("#133154"), "w_sky": Color("#2d5e91"), "w_bank": Color("#0c2038"), "glint": Color("#8ab4f0"),
		"night": 1.0
	},
	{
		"h": 4.6,
		"sky_top": Color("#203b70"), "sky_hor": Color("#4f5e88"), "gnd_hor": Color("#343a4d"),
		"sun_col": Color("#c2d6ff"), "sun_e": 0.96, "pitch": -0.52, "yaw": 0.85,
		"amb_col": Color("#829cd4"), "amb_e": 0.70, "exp": 1.08, "glow": 0.52, "sat": 1.06,
		"w_deep": Color("#163659"), "w_sky": Color("#365c8a"), "w_bank": Color("#0f2238"), "glint": Color("#92aee0"),
		"night": 0.84
	},
	{
		"h": 5.5,
		"sky_top": Color("#325e9e"), "sky_hor": Color("#e8c2a6"), "gnd_hor": Color("#5c544e"),
		"sun_col": Color("#ffd4b0"), "sun_e": 1.06, "pitch": -0.36, "yaw": -2.10,
		"amb_col": Color("#6e86c4"), "amb_e": 0.62, "exp": 1.06, "glow": 0.50, "sat": 1.09,
		"w_deep": Color("#1a4468"), "w_sky": Color("#567d9e"), "w_bank": Color("#12293e"), "glint": Color("#e6be98"),
		"night": 0.46
	},
	{
		"h": 7.0,
		"sky_top": Color("#3a6db8"), "sky_hor": Color("#d8d4cc"), "gnd_hor": Color("#68625a"),
		"sun_col": Color("#ffe6c4"), "sun_e": 1.26, "pitch": -0.44, "yaw": -1.75,
		"amb_col": Color("#638ad1"), "amb_e": 0.56, "exp": 1.04, "glow": 0.46, "sat": 1.10,
		"w_deep": Color("#1b4f75"), "w_sky": Color("#4388b0"), "w_bank": Color("#112e42"), "glint": Color("#dce4e8"),
		"night": 0.08
	},
	{
		"h": 11.5,
		"sky_top": Color("#3b72bf"), "sky_hor": Color("#b8d2ea"), "gnd_hor": Color("#66645f"),
		"sun_col": Color("#fff4de"), "sun_e": 1.42, "pitch": -0.60, "yaw": -1.02,
		"amb_col": Color("#5880cf"), "amb_e": 0.54, "exp": 1.04, "glow": 0.46, "sat": 1.11,
		"w_deep": Color("#1c5882"), "w_sky": Color("#4292bd"), "w_bank": Color("#12344c"), "glint": Color("#d2e8f5"),
		"night": 0.0
	},
	{
		"h": 16.2,
		"sky_top": Color("#3a6eb8"), "sky_hor": Color("#c2d4e6"), "gnd_hor": Color("#69645d"),
		"sun_col": Color("#ffebd0"), "sun_e": 1.40, "pitch": -0.53, "yaw": -0.70,
		"amb_col": Color("#567bc9"), "amb_e": 0.54, "exp": 1.04, "glow": 0.48, "sat": 1.11,
		"w_deep": Color("#1b547d"), "w_sky": Color("#3e8bb5"), "w_bank": Color("#113248"), "glint": Color("#dce6ed"),
		"night": 0.0
	},
	{
		"h": 18.8,
		"sky_top": Color("#2f5494"), "sky_hor": Color("#e6ba93"), "gnd_hor": Color("#5c534c"),
		"sun_col": Color("#ffce99"), "sun_e": 1.18, "pitch": -0.38, "yaw": -0.25,
		"amb_col": Color("#5d74bf"), "amb_e": 0.60, "exp": 1.06, "glow": 0.54, "sat": 1.10,
		"w_deep": Color("#184062"), "w_sky": Color("#4e7394"), "w_bank": Color("#10263b"), "glint": Color("#ebd0a8"),
		"night": 0.34
	},
	{
		"h": 20.1,
		"sky_top": Color("#203b72"), "sky_hor": Color("#6e78a6"), "gnd_hor": Color("#3a3d52"),
		"sun_col": Color("#c5d0eb"), "sun_e": 0.96, "pitch": -0.46, "yaw": 0.08,
		"amb_col": Color("#7490c9"), "amb_e": 0.70, "exp": 1.08, "glow": 0.54, "sat": 1.07,
		"w_deep": Color("#143254"), "w_sky": Color("#375782"), "w_bank": Color("#0d2036"), "glint": Color("#9db4d9"),
		"night": 0.76
	},
	{
		"h": 21.4,
		"sky_top": Color("#193366"), "sky_hor": Color("#385e99"), "gnd_hor": Color("#2d3c54"),
		"sun_col": Color("#bcd6ff"), "sun_e": 1.00, "pitch": -0.60, "yaw": 0.35,
		"amb_col": Color("#7b9cd6"), "amb_e": 0.72, "exp": 1.10, "glow": 0.56, "sat": 1.06,
		"w_deep": Color("#133154"), "w_sky": Color("#2d5e91"), "w_bank": Color("#0c2038"), "glint": Color("#8ab4f0"),
		"night": 1.0
	}
]


func setup(sun_node: DirectionalLight3D, world_env: WorldEnvironment, scenery: Node3D, fog: Node = null) -> void:
	sun = sun_node
	if is_instance_valid(sun_node) and sun_node.get_parent() != null:
		bounce = sun_node.get_parent().get_node_or_null("BounceLight") as DirectionalLight3D
	fog_node = fog
	if is_instance_valid(world_env):
		env = world_env.environment
		if ResourceLoader.exists("res://assets/textures/moscow_sky_day.hdr"):
			_sky_day_tex = load("res://assets/textures/moscow_sky_day.hdr") as Texture2D
		if ResourceLoader.exists("res://assets/textures/moscow_sky_storm.hdr"):
			_sky_storm_tex = load("res://assets/textures/moscow_sky_storm.hdr") as Texture2D
		if env != null and env.sky != null:
			pano_sky = env.sky.sky_material as PanoramaSkyMaterial
			sky_mat = env.sky.sky_material as ProceduralSkyMaterial
			_using_storm_hdri = (pano_sky != null and _sky_storm_tex != null and pano_sky.panorama == _sky_storm_tex)
	weathered_mats.clear()
	decal_mats.clear()
	paving_mat = null
	if is_instance_valid(scenery):
		var river := scenery.get_node_or_null("Москва-река") as MeshInstance3D
		if river != null:
			water_mat = river.material_override as ShaderMaterial
		var ground_mesh := scenery.get_node_or_null("Улицы и площади") as MeshInstance3D
		if ground_mesh != null:
			paving_mat = ground_mesh.material_override as ShaderMaterial
		var city_lamps := scenery.get_node_or_null("District_city_lamp") as MultiMeshInstance3D
		if city_lamps != null and city_lamps.multimesh != null and city_lamps.multimesh.mesh != null:
			var cmesh := city_lamps.multimesh.mesh
			city_lamp_mat = (cmesh as PrimitiveMesh).material as ShaderMaterial if cmesh is PrimitiveMesh else cmesh.surface_get_material(0) as ShaderMaterial
		lamp_pool_node = scenery.get_node_or_null("District_lamp_pool") as Node3D
		var seen_wm := {}
		for child: Node in scenery.get_children():
			var mesh_res: Mesh = null
			var mat_cand: Material = null
			if child is MultiMeshInstance3D and (child as MultiMeshInstance3D).multimesh != null:
				mesh_res = (child as MultiMeshInstance3D).multimesh.mesh
			elif child is MeshInstance3D:
				mat_cand = (child as MeshInstance3D).material_override
				mesh_res = (child as MeshInstance3D).mesh
			if mat_cand is ShaderMaterial and (mat_cand as ShaderMaterial).shader != null and (mat_cand as ShaderMaterial).shader.resource_path.ends_with("weathered.gdshader"):
				if not seen_wm.has(mat_cand):
					seen_wm[mat_cand] = true
					weathered_mats.append(mat_cand as ShaderMaterial)
			if mesh_res != null:
				for si in mesh_res.get_surface_count():
					var sm := mesh_res.surface_get_material(si)
					if sm is ShaderMaterial and (sm as ShaderMaterial).shader != null and (sm as ShaderMaterial).shader.resource_path.ends_with("weathered.gdshader"):
						if not seen_wm.has(sm):
							seen_wm[sm] = true
							weathered_mats.append(sm as ShaderMaterial)
		var decal_holder := scenery.get_node_or_null("WallArtDecals")
		if is_instance_valid(decal_holder):
			var seen_dm := {}
			for d_child: Node in decal_holder.get_children():
				if not (d_child is MeshInstance3D):
					continue
				var dm := (d_child as MeshInstance3D).material_override as ShaderMaterial
				if dm != null and dm.shader != null:
					var sp := dm.shader.resource_path
					if (sp.ends_with("wall_decal.gdshader") or sp.ends_with("ground_decal.gdshader")) and not seen_dm.has(dm):
						seen_dm[dm] = true
						decal_mats.append(dm)
	_apply(hour, true)


func bind_god_rays(mat: ShaderMaterial) -> void:
	bind_post_fx(fxaa_mat, mat)


func sync_post_bloom() -> void:
	var has_hw_glow := (env != null and env.glow_enabled)
	if underground_mode:
		if env != null:
			env.glow_intensity = 0.40 if has_hw_glow else 0.56
		if fxaa_mat != null:
			fxaa_mat.set_shader_parameter("bloom_intensity", 0.34 if has_hw_glow else 0.50)
			fxaa_mat.set_shader_parameter("bloom_threshold", 0.68 if has_hw_glow else 0.56)
		return
	var s := _sample(hour)
	var nf: float = s.night
	if env != null:
		env.glow_intensity = clampf(float(s.glow) * (0.62 if has_hw_glow else 1.0), 0.24, 0.38 if has_hw_glow else 0.60)
	if fxaa_mat != null:
		var bt := Color(s.sun_col).lerp(Color("#fff9ee"), 0.55)
		if has_hw_glow:
			fxaa_mat.set_shader_parameter("bloom_intensity", clampf(lerpf(0.32, 0.35, nf) * (1.0 - _rain_amount * 0.12), 0.30, 0.36))
			fxaa_mat.set_shader_parameter("bloom_threshold", lerpf(0.80, 0.72, nf))
		else:
			fxaa_mat.set_shader_parameter("bloom_intensity", lerpf(0.40, 0.46, nf) * (1.0 - _rain_amount * 0.20))
			fxaa_mat.set_shader_parameter("bloom_threshold", lerpf(0.72, 0.64, nf))
		fxaa_mat.set_shader_parameter("bloom_tint", Vector3(bt.r, bt.g, bt.b))


func bind_post_fx(fxaa: ShaderMaterial, rays: ShaderMaterial) -> void:
	fxaa_mat = fxaa
	god_rays_mat = rays
	if underground_mode:
		if god_rays_mat != null:
			god_rays_mat.set_shader_parameter("ray_intensity", 0.0)
		sync_post_bloom()
	elif fxaa_mat != null or god_rays_mat != null:
		_apply(hour)


func set_weather_rain(r: float) -> void:
	_rain_amount = clampf(r, 0.0, 1.0)
	if not underground_mode:
		_apply(hour)


func _exit_tree() -> void:
	weathered_mats.clear()
	decal_mats.clear()
	paving_mat = null
	fxaa_mat = null
	god_rays_mat = null
	water_mat = null
	city_lamp_mat = null


func bind_fog(fog: Node) -> void:
	fog_node = fog
	if is_instance_valid(fog_node) and fog_node.has_method("set_night"):
		fog_node.set_night(current_night)


func _process(delta: float) -> void:
	if underground_mode:
		return
	if not paused:
		hour = fposmod(hour + (24.0 / CYCLE_SECONDS) * delta, 24.0)
	_apply_accum += delta
	if _apply_accum < 0.35:
		return
	_apply_accum = 0.0
	_apply(hour, false)


func set_underground(enabled: bool, theme: String = "metro_komsomolskaya") -> void:
	underground_mode = enabled
	underground_theme = theme
	if not enabled:
		_apply(hour)
		return
	paused = true
	current_night = 0.96
	var is_mayak := theme == "metro_mayakovskaya"
	var is_d6 := theme == "metro_d6"
	var is_gost := theme == "metro_gost74"
	if is_instance_valid(sun):
		sun.light_color = Color("#78e8d8") if is_d6 else (Color("#e8dfa8") if is_gost else (Color("#c8def7") if is_mayak else Color("#ffe0b2")))
		sun.light_energy = 0.34
		sun.rotation = Vector3(-1.05, -0.55, 0.0)
		sun.shadow_opacity = 0.30
	if is_instance_valid(bounce):
		bounce.light_color = Color("#4a7e7c") if is_d6 else (Color("#647254") if is_gost else (Color("#7090b0") if is_mayak else Color("#988874")))
		bounce.light_energy = 0.32
	if env != null:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("#080d12")
		env.ambient_light_color = Color("#30565c") if is_d6 else (Color("#3e4836") if is_gost else (Color("#405670") if is_mayak else Color("#485062")))
		env.ambient_light_energy = 0.56
		env.tonemap_exposure = 1.15
		env.glow_intensity = 0.66
		env.adjustment_contrast = 1.02
		env.adjustment_saturation = 1.08
	if is_instance_valid(fog_node) and fog_node.has_method("set_night"):
		fog_node.set_night(0.96)
	if paving_mat != null:
		paving_mat.set_shader_parameter("cloud_strength", 0.0)
	for wm: ShaderMaterial in weathered_mats:
		if wm != null:
			wm.set_shader_parameter("cloud_strength", 0.0)
			wm.set_shader_parameter("sheen_strength", 0.35)
	for dm: ShaderMaterial in decal_mats:
		if dm != null:
			dm.set_shader_parameter("cloud_strength", 0.0)
			if dm.shader != null and dm.shader.resource_path.ends_with("wall_decal.gdshader"):
				dm.set_shader_parameter("night_glow", 0.80)
	if city_lamp_mat != null:
		city_lamp_mat.set_shader_parameter("night_glow", 0.96)
	if is_instance_valid(lamp_pool_node):
		lamp_pool_node.visible = true
	if god_rays_mat != null:
		god_rays_mat.set_shader_parameter("ray_intensity", 0.0)
	sync_post_bloom()
	VehicleLights.set_night(0.96)
	phase_changed.emit(22.0, 0.96)


func apply_biome_preset(map_id: String) -> void:
	if underground_mode:
		return
	var presets := {
		"patriki": 15.2,
		"arbat": 18.9,
		"moscow_city": 22.6,
		"zil_factory": 15.8,
		"mkad_highway": 7.4,
		"vdnh_park": 14.6,
		"ostankino": 23.1,
		"msu_hills": 21.8,
		"kremlin_finale": 19.4
	}
	if presets.has(map_id):
		hour = float(presets[map_id])
		_last_sky_hour = -99.0
		_apply(hour, true)


func trigger_golden_dawn() -> void:
	if underground_mode:
		return
	_rain_amount = 0.0
	hour = 6.25
	_last_sky_hour = -99.0
	_apply(hour, true)


func advance_phase() -> void:
	if underground_mode:
		return
	# Jump cleanly to the next distinctive phase: Afternoon -> Sunset -> Midnight -> Sunrise -> Afternoon
	var targets := [6.8, 13.5, 18.9, 23.2]
	for t: float in targets:
		if hour < t - 0.6:
			hour = t
			_apply(hour, true)
			return
	hour = targets[0]
	_apply(hour, true)


func formatted_time() -> String:
	if underground_mode:
		if underground_theme == "metro_d6": return "-85 м"
		if underground_theme == "metro_gost74": return "-64 м"
		return "-33 м" if underground_theme == "metro_mayakovskaya" else "-42 м"
	var total_mins := int(floor(fposmod(hour, 24.0) * 60.0))
	return "%02d:%02d" % [total_mins / 60, (total_mins % 60) / 5 * 5]


func phase_name() -> String:
	var raw := "Закат"
	if underground_mode:
		raw = "Подземка"
	elif hour >= 20.5 or hour < 5.0:
		raw = "Ночь"
	elif hour < 8.2:
		raw = "Рассвет"
	elif hour < 17.8:
		raw = "День"
	return String(TranslationServer.translate(raw))


func _sample(h: float) -> Dictionary:
	var count := KEYS.size()
	var a: Dictionary = KEYS[count - 1]
	var b: Dictionary = KEYS[0]
	var t := 0.0
	if h >= float(KEYS[count - 1].h):
		var span := 24.0 - float(a.h) + float(b.h)
		t = (h - float(a.h)) / maxf(0.001, span)
	else:
		for i in count:
			if h < float(KEYS[i].h):
				b = KEYS[i]
				a = KEYS[i - 1] if i > 0 else KEYS[count - 1]
				var ah := float(a.h) - (24.0 if i == 0 else 0.0)
				t = (h - ah) / maxf(0.001, float(b.h) - ah)
				break
	var u := t * t * (3.0 - 2.0 * t)
	return {
		"sky_top": Color(a.sky_top).lerp(b.sky_top, u),
		"sky_hor": Color(a.sky_hor).lerp(b.sky_hor, u),
		"gnd_hor": Color(a.gnd_hor).lerp(b.gnd_hor, u),
		"sun_col": Color(a.sun_col).lerp(b.sun_col, u),
		"sun_e": lerpf(float(a.sun_e), float(b.sun_e), u),
		"pitch": lerpf(float(a.pitch), float(b.pitch), u),
		"yaw": lerp_angle(float(a.yaw), float(b.yaw), u),
		"amb_col": Color(a.amb_col).lerp(b.amb_col, u),
		"amb_e": lerpf(float(a.amb_e), float(b.amb_e), u),
		"exp": lerpf(float(a.exp), float(b.exp), u),
		"glow": lerpf(float(a.glow), float(b.glow), u),
		"sat": lerpf(float(a.sat), float(b.sat), u),
		"w_deep": Color(a.w_deep).lerp(b.w_deep, u),
		"w_sky": Color(a.w_sky).lerp(b.w_sky, u),
		"w_bank": Color(a.w_bank).lerp(b.w_bank, u),
		"glint": Color(a.glint).lerp(b.glint, u),
		"night": lerpf(float(a.night), float(b.night), u)
	}


func _apply(h: float, force_sky: bool = false) -> void:
	var s := _sample(h)
	var nf: float = s.night
	current_night = nf
	current_hour = h

	if is_instance_valid(sun):
		sun.light_color = s.sun_col
		sun.light_energy = s.sun_e
		sun.rotation = Vector3(s.pitch, s.yaw, 0.0)
		sun.shadow_opacity = lerpf(0.78, 0.42, nf)

	if is_instance_valid(bounce):
		bounce.rotation = Vector3(-0.42, float(s.yaw) + PI, 0.0)
		bounce.light_color = Color(s.amb_col).lerp(Color("#6b99e6"), 0.40)
		bounce.light_energy = lerpf(0.28, 0.24, nf)

	# Updating SkyMaterial triggers a synchronous cubemap radiance re-bake
	# in gl_compatibility/WebGL2. Only re-bake on explicit preset/phase changes on Web.
	var sky_due := force_sky or (not _is_web and absf(h - _last_sky_hour) >= 2.0)
	if pano_sky != null and sky_due:
		_last_sky_hour = h
		var want_storm := (nf >= 0.52) or (_rain_amount >= 0.65)
		var target_tex := _sky_storm_tex if (want_storm and _sky_storm_tex != null) else _sky_day_tex
		if target_tex != null and pano_sky.panorama != target_tex:
			pano_sky.panorama = target_tex
		_using_storm_hdri = want_storm
		pano_sky.energy_multiplier = lerpf(1.00, 0.76, nf) * (1.0 - _rain_amount * 0.16)
	elif sky_mat != null and sky_due:
		_last_sky_hour = h
		sky_mat.sky_top_color = s.sky_top
		sky_mat.sky_horizon_color = s.sky_hor
		sky_mat.ground_horizon_color = s.gnd_hor
		sky_mat.ground_bottom_color = Color(s.gnd_hor).darkened(0.35)
		sky_mat.energy_multiplier = lerpf(0.92, 0.68, nf)

	if env != null:
		env.ambient_light_color = s.amb_col
		env.ambient_light_energy = s.amb_e
		env.tonemap_exposure = clampf(float(s.exp), 1.00, 1.14)
		env.adjustment_contrast = 1.05
		env.adjustment_saturation = clampf(float(s.sat), 1.05, 1.13)
		if _is_web:
			if env.fog_enabled:
				env.fog_enabled = false
		else:
			if not env.fog_enabled:
				env.fog_enabled = true
				env.fog_mode = Environment.FOG_MODE_DEPTH
			env.fog_light_color = Color(s.sky_hor).lerp(Color(s.amb_col), 0.35)
			env.fog_light_energy = lerpf(0.95, 0.65, nf)
			env.fog_depth_begin = lerpf(56.0, 44.0, _rain_amount)
			env.fog_depth_end = lerpf(162.0, 118.0, _rain_amount)
			env.fog_density = clampf(lerpf(0.24, 0.36, nf) + _rain_amount * 0.20, 0.18, 0.58)

	var sun_vec := Basis.from_euler(Vector3(float(s.pitch), float(s.yaw), 0.0)).z.normalized()
	var cloud_str := lerpf(1.0, 0.16, nf) * (1.0 - _rain_amount * 0.55)
	var sheen_str := lerpf(1.0, 0.25, nf) * (1.0 - _rain_amount * 0.45)
	var sc: Color = s.sun_col
	if paving_mat != null:
		paving_mat.set_shader_parameter("cloud_strength", cloud_str)
		paving_mat.set_shader_parameter("night_factor", nf)
	for wm: ShaderMaterial in weathered_mats:
		if wm != null:
			wm.set_shader_parameter("sun_dir", sun_vec)
			wm.set_shader_parameter("sun_tint", Vector3(sc.r, sc.g, sc.b))
			wm.set_shader_parameter("cloud_strength", cloud_str)
			wm.set_shader_parameter("sheen_strength", sheen_str)
			wm.set_shader_parameter("night_factor", nf)
	for dm: ShaderMaterial in decal_mats:
		if dm != null:
			dm.set_shader_parameter("cloud_strength", cloud_str)
			if dm.shader != null and dm.shader.resource_path.ends_with("wall_decal.gdshader"):
				dm.set_shader_parameter("night_glow", nf)
	if god_rays_mat != null:
		var golden_boost := clampf(1.0 - absf(h - 17.8) / 2.6, 0.0, 1.0) * 0.04
		var ray_int := (0.24 + golden_boost * 1.5) * (1.0 - smoothstep(0.25, 0.75, nf)) * (1.0 - smoothstep(0.15, 0.55, _rain_amount))
		var r_col := Color(s.sun_col).lerp(Color("#fff8e8"), 0.35)
		god_rays_mat.set_shader_parameter("ray_dir", Vector2(cos(float(s.yaw) + 0.9), 0.78).normalized())
		god_rays_mat.set_shader_parameter("ray_color", Vector3(r_col.r, r_col.g, r_col.b))
		god_rays_mat.set_shader_parameter("ray_intensity", ray_int)
	sync_post_bloom()

	if water_mat != null:
		var glint_c: Color = s.glint
		water_mat.set_shader_parameter("deep_water", s.w_deep)
		water_mat.set_shader_parameter("sky_water", s.w_sky)
		water_mat.set_shader_parameter("bank_water", s.w_bank)
		water_mat.set_shader_parameter("sun_glint_color", Vector3(glint_c.r, glint_c.g, glint_c.b))
		water_mat.set_shader_parameter("night_factor", nf)

	if city_lamp_mat != null:
		city_lamp_mat.set_shader_parameter("night_glow", nf)
	if is_instance_valid(lamp_pool_node):
		lamp_pool_node.visible = nf > 0.14

	if is_instance_valid(fog_node) and fog_node.has_method("set_night"):
		fog_node.set_night(nf)

	VehicleLights.set_night(nf)
	phase_changed.emit(h, nf)
