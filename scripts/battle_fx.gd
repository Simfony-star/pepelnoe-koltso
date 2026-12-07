extends Node3D

const RA3_ADD := preload("res://scripts/ra3_fx_add.gdshader")
const RA3_SMOKE := preload("res://scripts/ra3_smoke.gdshader")
const HEAT_SHOCK := preload("res://scripts/heat_shock.gdshader")
const SCORCH_SHADER := preload("res://scripts/scorch_mark.gdshader")
const BLOOD_SHADER := preload("res://scripts/blood_decal.gdshader")
const TREAD_SHADER := preload("res://scripts/tread_mark.gdshader")
const LIGHT_POOL_SHADER := preload("res://scripts/light_pool.gdshader")

const LIMIT := 560
const DEBRIS_LIMIT := 36
const SCORCH_LIMIT := 64
const BLOOD_LIMIT := 12
const TREAD_LIMIT := 44
const WIND_DRIFT := Vector3(0.44, 0.0, 0.18)
const HOT := Color("#fff6c4")
const FLAME := Color("#ff7d26")
const EMBER := Color("#d93214")
const SMOKE := Color("#5b615d")
const SOOT := Color("#1f2224")
const GUN_SMOKE := Color("#ccc8be")
const CINDER := Color("#8a735e")
const COAL := Color("#2a302f")
const DUST := Color("#9d947c")
const LITHIUM := Color("#b8f752")
const CYAN_CORE := Color("#e8f7ff")
const CYAN_EDGE := Color("#2a94ff")
const BLOOD_BRIGHT := Color("#8c2d2e")
const BLOOD_DARK := Color("#4f1c1d")
const BLOOD_MIST := Color("#6b3634")

class Fleck:
	var node:MeshInstance3D
	var mode:String
	var tint:Color
	var lit:bool
	var p:=Vector3.ZERO
	var prev_p:=Vector3.ZERO
	var end:=Vector3.ZERO
	var v:=Vector3.ZERO
	var size:=0.1
	var age:=0.0
	var life:=0.3
	var phase:=0.0
	var impact:=false
	var glow:=0.0

class DebrisPiece:
	var body:RigidBody3D
	var age:=0.0
	var life:=3.5

var available:Array[Fleck]=[]
var live:Array[Fleck]=[]
var debris:Array[DebrisPiece]=[]
var scorches:Array[MeshInstance3D]=[]
var blood_decals:Array[MeshInstance3D]=[]
var blood_ages:Array[float]=[]
var tread_marks:Array[MeshInstance3D]=[]
var tread_ages:Array[float]=[]
var wrecks:Array[Dictionary]=[]
var blast_lights:Array[Dictionary]=[]
var pending_pops:Array[Dictionary]=[]
var rad_shells:Array[Dictionary]=[]
var meshes:={}
var surfaces:={}
var _ban_frame_mats:Array[StandardMaterial3D]=[]
var debris_phys_mat:PhysicsMaterial
var rng:=RandomNumberGenerator.new()
var on_shake:=Callable()
var _is_web:bool=OS.has_feature("web")
var quality_level:int=1

func _ready()->void:
	rng.seed=3854792
	debris_phys_mat=PhysicsMaterial.new()
	debris_phys_mat.bounce=0.38
	debris_phys_mat.friction=0.78
	for form in ["box", "orb", "dome", "quad", "chip", "ring", "scorch"]:
		_mesh(form)
	_init_ban_shockwave_mats()
	# Pre-allocate Fleck MeshInstance3D pool so combat never stalls calling MeshInstance3D.new()/add_child().
	for _i in 220:
		var f:=Fleck.new()
		f.node=MeshInstance3D.new()
		f.node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.node.visible=false
		add_child(f.node)
		available.append(f)
	# Pre-allocate blast OmniLight3D pool on desktop only; on WebGL2/ANGLE dynamic OmniLight3D
	# forces synchronous USE_OMNI_LIGHTS shader variant compilation on every touched material!
	if not _is_web:
		for i in 3:
			var l:=OmniLight3D.new()
			l.name="BlastLight_%d"%i
			l.light_color=Color("#ffa454")
			l.omni_attenuation=1.55
			l.omni_range=3.0
			l.light_energy=0.01
			l.position=Vector3(0.0, 2.0, 0.0)
			l.visible=false
			add_child(l)
			blast_lights.append({"light":l,"left":0.0,"max":0.06,"energy":0.01})

func prewarm_shader_batch(center:Vector3, stage:int)->bool:
	# Stage shader compilation one small group per frame so cold ANGLE/WebGL2 caches
	# never block the browser main thread across a single giant frame.
	match stage:
		0:
			if not _is_web:
				_flash_light(center + Vector3.UP * 2.0, 0.02, 4.0, 2.0)
			var specs := [
				["orb", HOT, true, 12],
				["orb", HOT, true, 6],
				["box", COAL, false, 12],
				["box", COAL, false, 6],
				["ring", HOT, true, 6],
				["chip", COAL, false, 12],
			]
			for idx in specs.size():
				var sp: Array = specs[idx]
				var f := _spawn("prewarm", str(sp[0]), center + Vector3(float(idx) * 0.6, 0.65, 0.0), sp[1] as Color, bool(sp[2]), 5.0, 0.65)
				if f:
					f.node.material_override = _surface(sp[1] as Color, bool(sp[2]), int(sp[3]))
			var emb_pw := _spawn("prewarm", "box", center + Vector3(-0.6, 0.65, 0.0), FLAME, true, 5.0, 0.65)
			if emb_pw:
				emb_pw.node.material_override = _wreck_ember_mat(4)
			return true
		1:
			var sc_pw := _spawn("prewarm", "scorch", center + Vector3(0.6, 0.04, 0.6), COAL, false, 5.0, 0.75)
			if sc_pw:
				sc_pw.node.material_override = _scorch_mat()
			var bl_pw := _spawn("prewarm", "scorch", center + Vector3(-0.6, 0.044, 0.6), BLOOD_DARK, false, 5.0, 0.75)
			if bl_pw:
				bl_pw.node.material_override = _blood_mat()
			return true
		2:
			var tr_pw := _spawn("prewarm", "scorch", center + Vector3(-1.2, 0.036, 0.6), Color("#1e1a18"), false, 5.0, 0.75)
			if tr_pw:
				tr_pw.node.material_override = _tread_mat(0, false)
			var tr_pwh := _spawn("prewarm", "scorch", center + Vector3(-1.8, 0.038, 0.6), Color("#1e1a18"), false, 5.0, 0.75)
			if tr_pwh:
				tr_pwh.node.material_override = _tread_mat(0, true)
			if not _ban_frame_mats.is_empty():
				var bw_pw := _spawn("prewarm", "scorch", center + Vector3(0.0, 0.14, 0.6), HOT, true, 5.0, 0.75)
				if bw_pw:
					bw_pw.node.material_override = _ban_frame_mats[0]
			return true
		3:
			for m_idx in 5:
				var form_name := "dome" if (m_idx == 0 or m_idx == 2) else "quad"
				var f := _spawn("prewarm", form_name, center + Vector3(float(m_idx) * 0.7, 0.85, -0.6), HOT, true, 5.0, 0.75)
				if f:
					f.node.material_override = _ra3_add(m_idx, 1, HOT, FLAME, 1.5)
			return true
		4:
			var fs_lit := _spawn("prewarm", "orb", center + Vector3(-0.7, 0.85, -0.6), SMOKE, false, 5.0, 0.75)
			if fs_lit:
				fs_lit.node.material_override = _ra3_smoke(1, SMOKE, 1.0)
			var fs_dust := _spawn("prewarm", "orb", center + Vector3(-1.4, 0.85, -0.6), DUST, false, 5.0, 0.75)
			if fs_dust:
				fs_dust.node.material_override = _ra3_smoke(1, DUST, 0.0)
			var lp_pw := _spawn("prewarm", "scorch", center + Vector3(1.2, 0.048, -0.6), FLAME, true, 5.0, 0.90)
			if lp_pw:
				lp_pw.node.material_override = _light_pool_mat(0, FLAME, 0.8)
			return true
		5:
			if _is_web:
				return false
			for hs_mode in 2:
				var hf := _spawn("prewarm", "quad", center + Vector3(float(hs_mode) * 0.7, 0.85, -1.2), HOT, true, 5.0, 0.75)
				if hf:
					hf.node.material_override = _heat_shock_mat(hs_mode, 2, 0.028 if hs_mode == 0 else 0.012, HOT)
			return true
	return false

func prewarm_shaders(center:Vector3)->void:
	for s in 6:
		prewarm_shader_batch(center, s)

func _init_ban_shockwave_mats()->void:
	_ban_frame_mats.clear()
	if not ResourceLoader.exists("res://assets/textures/fx_ban_stamp_sheet.png"):
		return
	var tex:=load("res://assets/textures/fx_ban_stamp_sheet.png") as Texture2D
	if tex==null:
		return
	for i in 8:
		var mat:=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.albedo_texture=tex
		mat.albedo_color=Color(1.0, 1.0, 1.0, 0.95)
		mat.uv1_scale=Vector3(0.125, 1.0, 1.0)
		mat.uv1_offset=Vector3(float(i)*0.125, 0.0, 0.0)
		_ban_frame_mats.append(mat)

func spawn_ban_shockwave(pos:Vector3, radius:float=4.2)->void:
	if _ban_frame_mats.is_empty():
		return
	var f:=_spawn("ban_wave", "scorch", Vector3(pos.x, pos.y+0.14, pos.z), HOT, true, 0.48, radius*2.0)
	if f:
		f.phase=rng.randf_range(-0.35, 0.35)
		f.node.material_override=_ban_frame_mats[0]
		f.node.rotation=Vector3(0.0, f.phase, 0.0)

func spawn_water_splash(pos: Vector3, heavy: bool = false) -> void:
	if not _camera_near(pos, pos + Vector3.UP):
		return
	var surf := Vector3(pos.x, maxf(pos.y, -0.06), pos.z)
	var ring := _spawn("wave", "ring", surf + Vector3.UP * 0.04, Color("#bceeff"), true, 0.52 if heavy else 0.38, 4.4 if heavy else 2.4)
	if ring:
		ring.node.material_override = _surface(Color("#bceeff"), true, 9)
	var mist := _spawn("dust", "orb", surf + Vector3.UP * 0.22, Color("#d4f4ff"), false, 0.65 if heavy else 0.45, 1.35 if heavy else 0.78)
	if mist:
		mist.v = Vector3.UP * (2.2 if heavy else 1.2)
		mist.glow = 0.65
		mist.node.material_override = _ra3_smoke(0, Color("#d4f4ff"), 0.65)
	var drop_count := 12 if heavy else 6
	for i in drop_count:
		var ang := TAU * float(i) / float(drop_count) + rng.randf_range(-0.22, 0.22)
		var spd := rng.randf_range(1.2, 2.8) if heavy else rng.randf_range(0.7, 1.7)
		var dp := _spawn("water_drop", "orb", surf + Vector3(cos(ang) * 0.22, 0.12, sin(ang) * 0.22), Color("#e2f8ff"), true, rng.randf_range(0.42, 0.68), rng.randf_range(0.14, 0.26))
		if dp:
			dp.v = Vector3(cos(ang) * spd, rng.randf_range(4.2, 6.8) if heavy else rng.randf_range(2.6, 4.4), sin(ang) * spd)
			dp.node.material_override = _surface(Color("#e2f8ff"), true, 9)

func spawn_water_bubbles(pos: Vector3, count: int = 3) -> void:
	if not _camera_near(pos, pos + Vector3.UP):
		return
	for _i in clampi(count, 1, 6):
		var jitter := Vector3(rng.randf_range(-0.42, 0.42), rng.randf_range(0.0, 0.06), rng.randf_range(-0.42, 0.42))
		var bb := _spawn("water_bubble", "orb", pos + jitter, Color("#dcf7ff"), true, rng.randf_range(0.55, 0.90), rng.randf_range(0.09, 0.16))
		if bb:
			bb.v = Vector3(rng.randf_range(-0.14, 0.14), rng.randf_range(0.55, 0.95), rng.randf_range(-0.14, 0.14))
			bb.phase = rng.randf() * TAU
			bb.node.material_override = _surface(Color("#dcf7ff"), true, 9)

func _mesh(form:String)->PrimitiveMesh:
	if meshes.has(form):return meshes[form]
	var shape:PrimitiveMesh
	match form:
		"orb":
			var sphere:=SphereMesh.new()
			sphere.radius=0.5
			sphere.height=1.0
			sphere.radial_segments=12
			sphere.rings=6
			shape=sphere
		"dome":
			var dome:=SphereMesh.new()
			dome.radius=0.5
			dome.height=1.0
			dome.radial_segments=18
			dome.rings=10
			shape=dome
		"quad":
			var plane:=PlaneMesh.new()
			plane.size=Vector2.ONE
			shape=plane
		"chip":
			var wedge:=PrismMesh.new()
			wedge.size=Vector3.ONE
			shape=wedge
		"ring":
			var ring:=TorusMesh.new()
			ring.inner_radius=0.435
			ring.outer_radius=0.5
			ring.rings=30
			ring.ring_segments=6
			shape=ring
		"scorch":
			var decal:=PlaneMesh.new()
			decal.size=Vector2.ONE
			shape=decal
		_:
			var box:=BoxMesh.new()
			box.size=Vector3.ONE
			shape=box
	meshes[form]=shape
	return shape

func _ra3_add(fx_mode:int, step:int, core:Color, edge:Color, intensity:float=1.65)->ShaderMaterial:
	var s:=clampi(step, 0, 7)
	var key:="ra3a/%d/%d/%s/%s/%.1f"%[fx_mode, s, core.to_html(false), edge.to_html(false), intensity]
	if surfaces.has(key):return surfaces[key]
	var m:=ShaderMaterial.new()
	m.shader=RA3_ADD
	m.render_priority=16 if fx_mode == 2 else (14 if fx_mode == 3 else 12)
	m.set_shader_parameter("fx_mode", fx_mode)
	m.set_shader_parameter("progress", float(s) / 7.0)
	m.set_shader_parameter("core_col", core)
	m.set_shader_parameter("edge_col", edge)
	m.set_shader_parameter("intensity", intensity)
	surfaces[key]=m
	return m

func _ra3_smoke(step:int, col:Color, glow:float=0.0)->ShaderMaterial:
	var s:=clampi(step, 0, 7)
	var gq:=1 if glow > 0.35 else 0
	var key:="ra3s/%d/%s/%d"%[s, col.to_html(false), gq]
	if surfaces.has(key):return surfaces[key]
	var m:=ShaderMaterial.new()
	m.shader=RA3_SMOKE
	m.render_priority=10
	m.set_shader_parameter("progress", float(s) / 7.0)
	m.set_shader_parameter("smoke_col", col)
	m.set_shader_parameter("under_glow", Color("#ff6a1a"))
	m.set_shader_parameter("glow_strength", 1.15 if gq == 1 else 0.0)
	surfaces[key]=m
	return m

func _heat_shock_mat(distort_mode:int, step:int, strength:float, tint:Color)->ShaderMaterial:
	var s:=clampi(step, 0, 7)
	var key:="hs/%d/%d/%.3f/%s"%[distort_mode, s, strength, tint.to_html(false)]
	if surfaces.has(key):return surfaces[key]
	var m:=ShaderMaterial.new()
	m.shader=HEAT_SHOCK
	m.render_priority=18 if distort_mode == 0 else 17
	m.set_shader_parameter("distort_mode", distort_mode)
	m.set_shader_parameter("progress", float(s) / 7.0)
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("tint", tint)
	surfaces[key]=m
	return m

func _scorch_mat()->ShaderMaterial:
	if surfaces.has("scorch_decal"):return surfaces["scorch_decal"]
	var m:=ShaderMaterial.new()
	m.shader=SCORCH_SHADER
	m.render_priority=4
	surfaces["scorch_decal"]=m
	return m

func _blood_mat()->ShaderMaterial:
	if surfaces.has("blood_decal"):return surfaces["blood_decal"]
	var m:=ShaderMaterial.new()
	m.shader=BLOOD_SHADER
	m.render_priority=5
	surfaces["blood_decal"]=m
	return m

func _spawn_blood_decal(p:Vector3, diameter:float)->void:
	var b_cap := 8 if _is_web else BLOOD_LIMIT
	var mark:MeshInstance3D
	if blood_decals.size()>=b_cap:
		mark=blood_decals.pop_front()
		if not blood_ages.is_empty():
			blood_ages.pop_front()
	else:
		mark=MeshInstance3D.new()
		mark.name="BloodDecal"
		mark.mesh=_mesh("scorch")
		mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mark)
	mark.material_override=_blood_mat()
	mark.position=Vector3(p.x, 0.044 + float(blood_decals.size() % 12) * 0.001, p.z)
	mark.rotation.y=rng.randf()*TAU
	var base_sc := Vector2(diameter, diameter*rng.randf_range(0.84, 1.16))
	mark.set_meta("base_scale", base_sc)
	mark.scale=Vector3(base_sc.x, 1.0, base_sc.y)
	mark.show()
	blood_decals.append(mark)
	blood_ages.append(0.0)

func spawn_blood(pos:Vector3, dir:Vector3, heavy:bool)->void:
	if not _camera_near(pos, pos + Vector3.UP * 1.5): return
	var base_dir := Vector3(dir.x, 0.0, dir.z)
	if base_dir.length_squared() > 0.01:
		base_dir = base_dir.normalized()
	else:
		base_dir = Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized()
	if heavy:
		for i in 3:
			var spread := Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6))
			var spray := (base_dir * rng.randf_range(0.4, 1.0) + spread).normalized()
			var vel := spray * rng.randf_range(1.2, 3.0) + Vector3.UP * rng.randf_range(1.3, 3.2)
			var col := BLOOD_BRIGHT if i % 2 == 0 else BLOOD_DARK
			_ball("blood", pos + Vector3.UP * rng.randf_range(0.45, 0.85), vel, col, rng.randf_range(0.032, 0.054), rng.randf_range(0.28, 0.48))
		for _j in 2:
			var svel := Vector3(rng.randf_range(-1.8, 1.8), rng.randf_range(1.4, 3.2), rng.randf_range(-1.8, 1.8))
			_ball("spark", pos + Vector3.UP * 0.6, svel, HOT if _j == 0 else DUST, rng.randf_range(0.040, 0.065), 0.24)
		var dpuff := _spawn("dust", "orb", pos + Vector3.UP * 0.48, DUST, false, 0.36, 0.28)
		if dpuff:
			dpuff.v = Vector3(0.0, 0.45, 0.0)
			dpuff.node.material_override = _ra3_smoke(0, DUST, 0.0)
		_spawn_blood_decal(pos + base_dir * 0.18, rng.randf_range(0.36, 0.56))
	else:
		for _k in 2:
			var lvel := (base_dir * 0.6 + Vector3(rng.randf_range(-0.7, 0.7), 0.0, rng.randf_range(-0.7, 0.7))).normalized() * rng.randf_range(1.1, 2.5) + Vector3.UP * rng.randf_range(1.0, 2.4)
			_ball("spark", pos + Vector3.UP * 0.65, lvel, DUST if _k == 0 else BLOOD_DARK, rng.randf_range(0.026, 0.042), 0.20)

func spawn_rubble_chip(center:Vector3)->void:
	if not _camera_near(center, center + Vector3.UP * 2.5): return
	var at := center + Vector3(rng.randf_range(-1.4, 1.4), rng.randf_range(1.0, 2.2), rng.randf_range(-1.4, 1.4))
	for i in 2:
		var ch := _spawn("chip", "chip", at, CINDER if i == 0 else COAL, false, rng.randf_range(0.55, 0.95), rng.randf_range(0.24, 0.42))
		if ch:
			ch.v = Vector3(rng.randf_range(-2.2, 2.2), rng.randf_range(1.8, 3.8), rng.randf_range(-2.2, 2.2))
		var dst := _spawn("dust", "orb", Vector3(at.x, 0.45, at.z), DUST, false, rng.randf_range(0.55, 0.88), rng.randf_range(0.55, 0.95))
		if dst:
			dst.v = Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(0.5, 1.2), rng.randf_range(-0.9, 0.9))
			dst.node.material_override = _ra3_smoke(0, DUST, 0.0)

func spawn_armor_hit(pos:Vector3, dir:Vector3, heavy:bool)->void:
	if not _camera_near(pos, pos + Vector3.UP * 1.5): return
	var base_dir := Vector3(-dir.x, 0.0, -dir.z)
	if base_dir.length_squared() > 0.01:
		base_dir = base_dir.normalized()
	else:
		base_dir = Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized()
	var cnt := 8 if heavy else 4
	for i in cnt:
		var spread := Vector3(rng.randf_range(-0.8, 0.8), 0.0, rng.randf_range(-0.8, 0.8))
		var spray := (base_dir * 0.7 + spread).normalized()
		var vel := spray * rng.randf_range(2.6, 6.2 if heavy else 4.2) + Vector3.UP * rng.randf_range(1.6, 4.6)
		_ball("spark", pos, vel, HOT if i % 2 == 0 else FLAME, rng.randf_range(0.055, 0.11 if heavy else 0.085), rng.randf_range(0.24, 0.50))
	for j in 2:
		var ch := _spawn("chip", "chip", pos, COAL if j == 0 else CINDER, false, rng.randf_range(0.45, 0.78), rng.randf_range(0.08, 0.15))
		if ch:
			ch.v = base_dir * rng.randf_range(1.5, 3.6) + Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(2.0, 4.2), rng.randf_range(-1.2, 1.2))
	_ball("flash", pos, Vector3.ZERO, HOT, 0.38 if heavy else 0.22, 0.10)
	if heavy:
		_shockwave(pos, 2.2, HOT, FLAME, 0.24)
		_starburst(pos, 1.35, HOT, FLAME, 0.16)
		_flash_light(pos + Vector3.UP * 0.35, 1.25, 3.4, 0.14, FLAME)

func spawn_foliage_blast(pos:Vector3, intensity:int = 1)->void:
	if not _camera_near(pos, pos + Vector3.UP * 2.0): return
	var cols := [Color("#5c4128"), Color("#4b6928"), Color("#789436"), Color("#b8742b")]
	var chips := clampi(intensity * 3, 3, 8)
	for i in chips:
		var at := pos + Vector3(rng.randf_range(-1.1, 1.1), rng.randf_range(0.4, 1.7), rng.randf_range(-1.1, 1.1))
		var ch := _spawn("chip", "chip", at, cols[i % cols.size()], false, rng.randf_range(0.55, 1.05), rng.randf_range(0.14, 0.28))
		if ch:
			ch.v = Vector3(rng.randf_range(-3.0, 3.0), rng.randf_range(2.4, 5.2), rng.randf_range(-3.0, 3.0))
	var puffs := mini(2, maxi(1, intensity))
	for k in puffs:
		var dst := _spawn("dust", "orb", pos + Vector3(rng.randf_range(-0.6, 0.6), 0.35 + float(k) * 0.25, rng.randf_range(-0.6, 0.6)), DUST, false, rng.randf_range(0.5, 0.8), rng.randf_range(0.55, 0.90))
		if dst:
			dst.v = Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(0.6, 1.3), rng.randf_range(-0.7, 0.7))
			dst.node.material_override = _ra3_smoke(0, DUST, 0.0)

func spawn_promotion(pos:Vector3)->void:
	if not _camera_near(pos, pos + Vector3.UP * 2.0): return
	var gold := Color("#ffd95e")
	_starburst(pos + Vector3.UP * 1.1, 3.2, HOT, gold, 0.45)
	_shockwave(pos, 4.4, HOT, gold, 0.55)
	_flash_light(pos + Vector3.UP * 1.4, 2.8, 7.5, 0.35, gold)
	for i in 10:
		var ang := TAU * float(i) / 10.0 + rng.randf_range(-0.2, 0.2)
		var v := Vector3(cos(ang) * rng.randf_range(1.2, 2.8), rng.randf_range(2.8, 5.4), sin(ang) * rng.randf_range(1.2, 2.8))
		_ball("spark", pos + Vector3.UP * 0.6, v, Color("#ffe37d"), rng.randf_range(0.06, 0.11), rng.randf_range(0.35, 0.65))

func spawn_crate_pickup(pos:Vector3, kind:String = "credits")->void:
	if not _camera_near(pos, pos + Vector3.UP * 2.0): return
	var col := Color("#ffd152")
	if kind == "heal":
		col = Color("#3ce882")
	elif kind == "rank":
		col = Color("#4dd2ff")
	_line(pos + Vector3.UP * 0.1, pos + Vector3.UP * 5.2, col, 0.16, 0.42)
	_shockwave(Vector3(pos.x, 0.14, pos.z), 3.4, HOT, col, 0.42)
	_starburst(pos + Vector3.UP * 0.85, 2.2, HOT, col, 0.34)
	_flash_light(pos + Vector3.UP * 1.1, 2.4, 6.2, 0.28, col)
	for i in 10:
		var ang := TAU * float(i) / 10.0 + rng.randf_range(-0.2, 0.2)
		var v := Vector3(cos(ang) * rng.randf_range(1.0, 2.6), rng.randf_range(2.6, 5.2), sin(ang) * rng.randf_range(1.0, 2.6))
		_ball("spark", pos + Vector3.UP * 0.45, v, col.lerp(HOT, 0.35), rng.randf_range(0.06, 0.10), rng.randf_range(0.32, 0.58))

func spawn_drill_sparks(pos:Vector3)->void:
	if not _camera_near(pos, pos + Vector3.UP): return
	_sparks(pos, 3, false)
	dust(pos, Vector3(0.0, 0.22, 0.0), false)

func spawn_tread_mark(pos:Vector3, yaw:float, heavy:bool = false)->void:
	if not _camera_near(pos, pos + Vector3.UP): return
	var t_cap := 20 if _is_web else TREAD_LIMIT
	var mark:MeshInstance3D
	if tread_marks.size() >= t_cap:
		mark = tread_marks.pop_front()
		if tread_ages.size() > 0:
			tread_ages.pop_front()
	else:
		mark = MeshInstance3D.new()
		mark.name = "TreadMark"
		mark.mesh = _mesh("scorch")
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mark)
	mark.material_override = _tread_mat(0, heavy)
	mark.set_meta("heavy_track", heavy)
	mark.position = Vector3(pos.x, 0.036 + float(tread_marks.size() % 8) * 0.0008, pos.z)
	mark.rotation.y = yaw
	mark.scale = Vector3(1.52 if heavy else 1.24, 1.0, 1.65 if heavy else 1.45)
	mark.show()
	tread_marks.append(mark)
	tread_ages.append(0.0)

func _tread_mat(step:int, heavy:bool)->ShaderMaterial:
	var q_step:int = clampi(step, 0, 5)
	var key := "tread_%d_%d" % [1 if heavy else 0, q_step]
	if surfaces.has(key):
		return surfaces[key]
	var m := ShaderMaterial.new()
	m.shader = TREAD_SHADER
	m.render_priority = 3
	m.set_shader_parameter("heavy_track", 1.0 if heavy else 0.0)
	m.set_shader_parameter("fade", clampf(1.0 - float(q_step) * 0.17, 0.08, 1.0))
	surfaces[key] = m
	return m

func _wreck_ember_mat(step:int)->StandardMaterial3D:
	var q:int=clampi(step, 0, 4)
	var key:="wreck_ember/%d"%q
	if surfaces.has(key):return surfaces[key]
	var m:=StandardMaterial3D.new()
	var t:float=float(q)/4.0
	var col:Color=Color("#2a120a").lerp(Color("#ff6218"), t)
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color=col
	m.emission_enabled=true
	m.emission=col
	m.emission_energy_multiplier=0.35+t*2.15
	surfaces[key]=m
	return m

func _surface(c:Color,lit:bool,opacity:int=12)->StandardMaterial3D:
	var q_op:int=12 if opacity>=12 else clampi(int(round(float(opacity)/3.0))*3,3,9)
	var key:=c.to_html(false)+("/e" if lit else "/m")+str(q_op)
	if surfaces.has(key):return surfaces[key]
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(c,clampf(q_op/12.0,0.0,1.0))
	m.roughness=0.95
	if lit:
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		m.emission_enabled=true
		m.emission=c
		m.emission_energy_multiplier=1.45
	if q_op<12:
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	surfaces[key]=m
	return m

func _spawn(mode:String,form:String,p:Vector3,tint:Color,lit:bool,life:float,size_:float)->Fleck:
	var cap := 240 if _is_web else LIMIT
	var f:Fleck
	if not available.is_empty():
		f=available.pop_back()
	elif live.size()<cap:
		f=Fleck.new()
		f.node=MeshInstance3D.new()
		f.node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(f.node)
	else:
		return null
	f.mode=mode
	f.p=p
	f.prev_p=p
	f.end=p
	f.v=Vector3.ZERO
	f.age=0.0
	f.life=life
	f.size=size_
	f.tint=tint
	f.lit=lit
	f.phase=rng.randf()*TAU
	f.impact=false
	f.glow=0.0
	f.node.mesh=_mesh(form)
	f.node.material_override=_surface(tint,lit)
	f.node.transform=Transform3D(Basis.from_scale(Vector3.ONE*size_),p)
	f.node.visible=true
	live.append(f)
	return f

func _light_pool_mat(step:int, tint:Color, peak:float)->ShaderMaterial:
	var s:=clampi(step, 0, 7)
	var qp:=snappedf(clampf(peak, 0.2, 1.8), 0.2)
	var key:="lp/%d/%s/%.1f"%[s, tint.to_html(false), qp]
	if surfaces.has(key):return surfaces[key]
	var m:=ShaderMaterial.new()
	m.shader=LIGHT_POOL_SHADER
	m.render_priority=6
	m.set_shader_parameter("light_col", tint)
	m.set_shader_parameter("intensity", qp * (1.0 - float(s) / 8.0))
	surfaces[key]=m
	return m

func _flash_light(pos:Vector3, energy:float, radius:float, duration:float, tint:Color = Color("#ffa454"))->void:
	if quality_level <= 0:
		return
	if energy >= 0.15 and _camera_near(pos, pos + Vector3.UP):
		var lp:=_spawn("light_pool", "scorch", Vector3(pos.x, 0.048, pos.z), tint, true, clampf(duration * 1.15, 0.12, 0.65), clampf(radius * 1.30, 2.4, 14.5))
		if lp:
			lp.glow = clampf(energy * (0.44 if _is_web else 0.26), 0.25, 1.50)
			lp.node.material_override = _light_pool_mat(0, tint, lp.glow)
	if _is_web:
		return
	var slot:Dictionary={}
	for entry in blast_lights:
		if float(entry.left)<=0.0:
			slot=entry
			break
	if slot.is_empty():
		if blast_lights.size()<3:
			var l:=OmniLight3D.new()
			l.name="BlastLight_%d"%blast_lights.size()
			l.light_color=tint
			l.omni_attenuation=1.55
			add_child(l)
			slot={"light":l,"left":0.0,"max":duration,"energy":energy}
			blast_lights.append(slot)
		else:
			slot=blast_lights[0]
	var light:OmniLight3D=slot.light
	light.light_color=tint
	light.position=pos
	light.omni_range=radius
	light.light_energy=energy
	light.show()
	slot.left=duration
	slot.max=duration
	slot.energy=energy

func _spawn_scorch(p:Vector3, diameter:float)->void:
	var s_cap := 32 if _is_web else SCORCH_LIMIT
	var mark:MeshInstance3D
	if scorches.size()>=s_cap:
		mark=scorches.pop_front()
	else:
		mark=MeshInstance3D.new()
		mark.name="Scorch"
		mark.mesh=_mesh("scorch")
		mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mark)
	mark.material_override=_scorch_mat()
	mark.position=Vector3(p.x, 0.040 + float(scorches.size() % 12) * 0.001, p.z)
	mark.rotation.y=rng.randf()*TAU
	var span:=diameter*1.25
	mark.scale=Vector3(span, 1.0, span*rng.randf_range(0.88, 1.12))
	mark.show()
	scorches.append(mark)

func _spawn_debris(origin:Vector3, count:int, heavy:bool)->void:
	if quality_level <= 0:
		return
	if _is_web:
		var web_cnt := mini(count, (6 if heavy else 3) if quality_level >= 2 else (4 if heavy else 2))
		for i in web_cnt:
			var c:Color = Color("#f5c618") if (heavy and i == 0) else ([COAL, CINDER, Color("#5c4b3f"), Color("#495553")][i % 4])
			var ch := _spawn("chip", "chip", origin + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.2, 0.7), rng.randf_range(-0.6, 0.6)), c, false, rng.randf_range(0.65, 1.15), rng.randf_range(0.20, 0.36) if heavy else rng.randf_range(0.14, 0.24))
			if ch:
				var dir := Vector3(rng.randf_range(-1, 1), 0.0, rng.randf_range(-1, 1)).normalized()
				ch.v = dir * rng.randf_range(2.5, 6.2 if heavy else 4.0) + Vector3.UP * rng.randf_range(3.2, 6.8 if heavy else 4.8)
		return
	var phys_cnt := count if quality_level >= 2 else maxi(1, count / 2)
	for i in phys_cnt:
		if debris.size()>=DEBRIS_LIMIT:
			var oldest:DebrisPiece=debris.pop_front()
			if is_instance_valid(oldest.body):
				oldest.body.queue_free()
		var body:=RigidBody3D.new()
		body.collision_layer=0
		body.collision_mask=1 | 2
		body.mass=rng.randf_range(0.8,2.2) if heavy else rng.randf_range(0.4,1.1)
		body.physics_material_override=debris_phys_mat
		body.linear_damp=0.22
		body.angular_damp=0.35
		var is_bag := heavy and i == 0
		var is_cone := heavy and i == 1
		var sz:=Vector3(0.42, 0.44, 0.40) if is_bag else (Vector3(0.26, 0.42, 0.26) if is_cone else Vector3(
			rng.randf_range(0.18,0.44),
			rng.randf_range(0.10,0.28),
			rng.randf_range(0.18,0.46)
		)*(1.35 if heavy else 0.82))
		var col:=CollisionShape3D.new()
		var box_shape:=BoxShape3D.new()
		box_shape.size=sz
		col.shape=box_shape
		body.add_child(col)
		var mesh_inst:=MeshInstance3D.new()
		mesh_inst.mesh=_mesh("chip" if is_cone else ("box" if is_bag or i%3!=0 else "chip"))
		var c:Color=Color("#f5c618") if is_bag else (Color("#ff5b1f") if is_cone else [COAL,CINDER,Color("#5c4b3f"),Color("#495553")][i%4])
		mesh_inst.material_override=_surface(c,false,12)
		mesh_inst.scale=sz
		body.add_child(mesh_inst)
		if is_bag:
			var strap:=MeshInstance3D.new()
			strap.mesh=_mesh("box")
			strap.material_override=_surface(Color("#1f2326"),false,12)
			strap.scale=Vector3(0.44, 0.08, 0.42)
			body.add_child(strap)
		var spread:=Vector3(rng.randf_range(-1,1),rng.randf_range(0.2,0.8),rng.randf_range(-1,1))
		body.position=origin+spread*(0.9 if heavy else 0.35)
		add_child(body)
		var dir:=Vector3(rng.randf_range(-1,1),0,rng.randf_range(-1,1)).normalized()
		var horiz:=rng.randf_range(3.5,8.2) if heavy else rng.randf_range(2.2,5.2)
		var up:=rng.randf_range(5.5,10.5) if heavy else rng.randf_range(3.6,6.8)
		body.apply_impulse((dir*horiz+Vector3.UP*up)*body.mass)
		body.apply_torque_impulse(Vector3(rng.randf_range(-6,6),rng.randf_range(-6,6),rng.randf_range(-6,6)))
		var dp:=DebrisPiece.new()
		dp.body=body
		dp.life=rng.randf_range(3.2,5.0) if heavy else rng.randf_range(2.4,3.8)
		debris.append(dp)


func shockwave_impulse(origin:Vector3, radius:float, strength:float)->void:
	for dp in debris:
		if not is_instance_valid(dp.body): continue
		var delta:Vector3=dp.body.global_position-origin
		var dist:=delta.length()
		if dist<0.05 or dist>radius: continue
		var falloff:=1.0-dist/radius
		var dir:=(delta/dist+Vector3.UP*0.85).normalized()
		dp.body.apply_impulse(dir*strength*falloff*dp.body.mass)
		dp.body.apply_torque_impulse(Vector3(rng.randf_range(-5,5),rng.randf_range(-5,5),rng.randf_range(-5,5))*falloff)


func spawn_building_collapse(center:Vector3, extent:Vector2, tint:Color=Color("#9b7862"))->void:
	if not _camera_near(center,center+Vector3.UP*3.0):return
	if _is_web:
		var hw:=maxf(1.2, extent.x*0.42)
		var hd:=maxf(1.2, extent.y*0.42)
		for i in 8:
			var px:=rng.randf_range(-hw,hw)
			var pz:=rng.randf_range(-hd,hd)
			var c:Color=[tint,tint.darkened(0.25),CINDER,COAL][i%4]
			var ch:=_spawn("chip","box" if i%2==0 else "chip",center+Vector3(px,rng.randf_range(0.6,2.2),pz),c,false,rng.randf_range(0.8,1.3),rng.randf_range(0.32,0.58))
			if ch:
				ch.v=Vector3(px,0.0,pz).normalized()*rng.randf_range(2.0,5.2)+Vector3.UP*rng.randf_range(2.5,5.5)
		return
	var chunks:=clampi(roundi(extent.x*extent.y*0.42), 7, 11)
	var hw:=maxf(1.2, extent.x*0.42)
	var hd:=maxf(1.2, extent.y*0.42)
	for i in chunks:
		if debris.size()>=DEBRIS_LIMIT:
			var oldest:DebrisPiece=debris.pop_front()
			if is_instance_valid(oldest.body):oldest.body.queue_free()
		var body:=RigidBody3D.new()
		body.collision_layer=0
		body.collision_mask=1 | 2
		body.mass=rng.randf_range(1.6,3.8)
		body.physics_material_override=debris_phys_mat
		body.linear_damp=0.25
		body.angular_damp=0.40
		var is_beam:=(i%4==0)
		var sz:=Vector3(rng.randf_range(0.18,0.28),rng.randf_range(0.18,0.28),rng.randf_range(1.0,1.8)) if is_beam else Vector3(rng.randf_range(0.45,0.95),rng.randf_range(0.28,0.62),rng.randf_range(0.45,0.90))
		var col:=CollisionShape3D.new()
		var shape:=BoxShape3D.new()
		shape.size=sz
		col.shape=shape
		body.add_child(col)
		var mi:=MeshInstance3D.new()
		mi.mesh=_mesh("box" if i%3!=0 else "chip")
		var c:Color=[tint,tint.darkened(0.25),CINDER,COAL][i%4]
		mi.material_override=_surface(c,false,12)
		mi.scale=sz
		body.add_child(mi)
		var px:=rng.randf_range(-hw,hw)
		var pz:=rng.randf_range(-hd,hd)
		var py:=rng.randf_range(0.65,2.9)
		body.position=center+Vector3(px,py,pz)
		add_child(body)
		var out:=Vector3(px,0.0,pz)
		if out.length_squared()<0.04:out=Vector3(rng.randf_range(-1,1),0,rng.randf_range(-1,1))
		out=out.normalized()
		body.apply_impulse((out*rng.randf_range(2.4,6.4)+Vector3.UP*rng.randf_range(2.2,5.8))*body.mass)
		body.apply_torque_impulse(Vector3(rng.randf_range(-7,7),rng.randf_range(-7,7),rng.randf_range(-7,7)))
		var dp:=DebrisPiece.new()
		dp.body=body
		dp.life=rng.randf_range(4.5,6.8)
		debris.append(dp)
	shockwave_impulse(center, 11.0, 9.0)


func spawn_artillery_shell(target:Vector3)->void:
	var start:=target+Vector3(rng.randf_range(-6.0,6.0),24.0,rng.randf_range(-6.0,6.0))
	var node:=Node3D.new()
	node.name="RadiatorShell"
	var rib_mat:=_surface(Color("#d8dde0"),false,12)
	var pipe_mat:=_surface(Color("#475154"),false,12)
	for rx:float in [-0.27, -0.09, 0.09, 0.27]:
		var rib:=MeshInstance3D.new()
		rib.mesh=_mesh("box")
		rib.material_override=rib_mat
		rib.scale=Vector3(0.11, 0.72, 0.28)
		rib.position=Vector3(rx, 0.0, 0.0)
		rib.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(rib)
	for py:float in [-0.26, 0.26]:
		var bar:=MeshInstance3D.new()
		bar.mesh=_mesh("box")
		bar.material_override=pipe_mat
		bar.scale=Vector3(0.76, 0.09, 0.12)
		bar.position=Vector3(0.0, py, 0.0)
		bar.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(bar)
	var glow_orb:=MeshInstance3D.new()
	glow_orb.mesh=_mesh("orb")
	glow_orb.material_override=_surface(FLAME,true,12)
	glow_orb.scale=Vector3.ONE*0.42
	glow_orb.position=Vector3(0.0, 0.44, 0.0)
	glow_orb.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(glow_orb)
	node.position=start
	add_child(node)
	rad_shells.append({"node":node,"start":start,"end":target,"age":0.0,"life":0.44,"smoke_cd":0.0,"spin":Vector3(rng.randf_range(7.0,11.0),rng.randf_range(8.0,14.0),rng.randf_range(6.0,10.0))})


func spawn_infantry_tumble(pos:Vector3, blast_dir:Vector3, faction:int)->void:
	spawn_blood(pos, blast_dir, true)
	if not _camera_near(pos,pos+Vector3.UP):return
	if _is_web:
		var push:=blast_dir.normalized() if blast_dir.length_squared()>0.01 else Vector3(rng.randf_range(-1,1),0,rng.randf_range(-1,1)).normalized()
		var fcol:=Color("#ff1f5a") if faction==2 else (Color("#2f82ff") if faction==0 else Color("#eb9338"))
		for j in 2:
			var ch:=_spawn("chip","chip",pos+Vector3.UP*0.65,fcol if j==0 else Color("#34444a"),false,0.75,0.18 if j==0 else 0.14)
			if ch:
				ch.v=push*rng.randf_range(2.0,4.4)+Vector3(rng.randf_range(-1.4,1.4),rng.randf_range(3.0,5.6),rng.randf_range(-1.4,1.4))
		return
	if debris.size()>=DEBRIS_LIMIT:
		var oldest:DebrisPiece=debris.pop_front()
		if is_instance_valid(oldest.body):oldest.body.queue_free()
	var body:=RigidBody3D.new()
	body.collision_layer=0
	body.collision_mask=1 | 2
	body.mass=0.65
	body.physics_material_override=debris_phys_mat
	body.linear_damp=0.16
	body.angular_damp=0.22
	var sz:=Vector3(0.36,0.20,0.58)
	var col:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=sz
	col.shape=shape
	body.add_child(col)
	var mi:=MeshInstance3D.new()
	mi.mesh=_mesh("box")
	mi.material_override=_surface(Color("#ff1f5a") if faction==2 else (Color("#2f82ff") if faction==0 else Color("#eb9338")),false,12)
	mi.scale=sz
	body.add_child(mi)
	var head:=MeshInstance3D.new()
	head.mesh=_mesh("box")
	head.material_override=_surface(Color("#c4a386"),false,12)
	head.scale=Vector3(0.20,0.18,0.20)
	head.position=Vector3(0.0,0.02,0.34)
	body.add_child(head)
	var helmet:=MeshInstance3D.new()
	helmet.mesh=_mesh("box")
	helmet.material_override=_surface(Color("#34444a"),false,12)
	helmet.scale=Vector3(0.23,0.10,0.23)
	helmet.position=Vector3(0.0,0.10,0.34)
	body.add_child(helmet)
	body.position=pos+Vector3.UP*0.58
	add_child(body)
	var push:=blast_dir.normalized() if blast_dir.length_squared()>0.01 else Vector3(rng.randf_range(-1,1),0,rng.randf_range(-1,1)).normalized()
	body.apply_impulse((push*rng.randf_range(4.4,8.2)+Vector3.UP*rng.randf_range(4.8,8.4))*body.mass)
	body.apply_torque_impulse(Vector3(rng.randf_range(-12,12),rng.randf_range(-12,12),rng.randf_range(-12,12)))
	var dp:=DebrisPiece.new()
	dp.body=body
	dp.life=4.0
	debris.append(dp)
	var gear_ch:=_spawn("chip","chip",pos+Vector3.UP*0.8,Color("#34444a"),false,0.72,0.15)
	if gear_ch:
		gear_ch.v=push*rng.randf_range(1.6,3.4)+Vector3(rng.randf_range(-1.5,1.5),rng.randf_range(3.2,5.6),rng.randf_range(-1.5,1.5))

func clear()->void:
	for rs:Dictionary in rad_shells:
		if is_instance_valid(rs.node):
			rs.node.queue_free()
	rad_shells.clear()
	for f in live:
		f.node.hide()
		available.append(f)
	live.clear()
	for dp in debris:
		if is_instance_valid(dp.body):
			dp.body.queue_free()
	debris.clear()
	for s in scorches:
		if is_instance_valid(s):
			s.queue_free()
	scorches.clear()
	for b_dec in blood_decals:
		if is_instance_valid(b_dec):
			b_dec.queue_free()
	blood_decals.clear()
	blood_ages.clear()
	for t_mark in tread_marks:
		if is_instance_valid(t_mark):
			t_mark.queue_free()
	tread_marks.clear()
	tread_ages.clear()
	for entry in blast_lights:
		entry.left=0.0
		if is_instance_valid(entry.light):
			entry.light.hide()
	pending_pops.clear()

func _camera_near(a:Vector3,b:Vector3)->bool:
	var cam:=get_viewport().get_camera_3d()
	return cam==null or cam.is_position_in_frustum(a) or cam.is_position_in_frustum(b) or cam.is_position_in_frustum((a+b)*0.5)

func _bar(node:MeshInstance3D,a:Vector3,b:Vector3,width:float)->void:
	var z:=(b-a).normalized()
	if z.length_squared()<0.5:return
	var x:=Vector3.UP.cross(z)
	if x.length_squared()<0.0001:x=Vector3.RIGHT
	x=x.normalized()
	node.transform=Transform3D(Basis(x,z.cross(x),z)*Basis.from_scale(Vector3(width,width,maxf(0.01,a.distance_to(b)))),(a+b)*0.5)

func _line(a:Vector3,b:Vector3,color:Color,width:float,life:float)->void:
	var f:=_spawn("line","line",a,color,true,life,width)
	if f:
		f.end=b
		_bar(f.node,a,b,width)

func _ball(mode:String,p:Vector3,v:Vector3,color:Color,size_:float,life:float)->void:
	var f:=_spawn(mode,"orb" if mode!="chip" else "chip",p,color,mode not in ["smoke","chip","column","dust","blood"],life,size_)
	if f:f.v=v

func _sparks(p:Vector3,amount:int,strong:bool)->void:
	for i in amount:
		var v:=Vector3(rng.randf_range(-1,1),rng.randf_range(0.25,1.35),rng.randf_range(-1,1))
		v*=rng.randf_range(1.4,4.8) if strong else rng.randf_range(0.6,2.1)
		var size_:=rng.randf_range(0.055,0.12) if strong else rng.randf_range(0.038,0.078)
		_ball("spark",p,v,HOT if i%2==0 else FLAME,size_,rng.randf_range(0.20,0.55))

func _spawn_embers(p:Vector3, count:int, radius:float, heavy:bool = false)->void:
	var n := mini(count, 2) if quality_level <= 0 else (count + 2 if quality_level >= 2 else count)
	for i in n:
		var ang := rng.randf() * TAU
		var r := rng.randf_range(0.18, radius)
		var origin := Vector3(p.x + cos(ang) * r * 0.35, rng.randf_range(0.25, 0.65), p.z + sin(ang) * r * 0.35)
		var col:Color = FLAME if i % 3 == 0 else (EMBER if i % 3 == 1 else Color("#ff4c14"))
		var max_life := 5.5 if heavy else 5.0
		var eb := _spawn("ember_bed", "orb", origin, col, true, rng.randf_range(2.8, max_life), rng.randf_range(0.065, 0.125))
		if eb:
			var hop := Vector3(cos(ang), 0.0, sin(ang)) * rng.randf_range(1.0, maxf(1.2, radius))
			eb.v = hop + Vector3.UP * rng.randf_range(1.4, 3.2)

func dust(p:Vector3, back_dir:Vector3, heavy:bool)->void:
	if not _camera_near(p,p+Vector3.UP):return
	var low_q := quality_level <= 0
	var v:=back_dir*rng.randf_range(0.45,0.95)+WIND_DRIFT*0.4+Vector3(rng.randf_range(-0.3,0.3),rng.randf_range(0.20,0.48),rng.randf_range(-0.3,0.3))
	var col:Color = DUST if rng.randf()<0.7 else Color("#6b7b56")
	var sz:float = rng.randf_range(0.30,0.52) if (heavy and low_q) else (rng.randf_range(0.42,0.76) if heavy else rng.randf_range(0.18,0.34))
	var lf:float = rng.randf_range(0.65,0.95) if (heavy and low_q) else (rng.randf_range(1.15,1.75) if heavy else rng.randf_range(0.48,0.82))
	var f:=_spawn("dust","orb",p+Vector3(rng.randf_range(-0.25,0.25),0.14,rng.randf_range(-0.25,0.25)),col,false,lf,sz)
	if f:
		f.v=v
		f.node.material_override=_ra3_smoke(0,col,0.0)

func damage_smoke(p:Vector3, critical:bool)->void:
	if not _camera_near(p,p+Vector3.UP*2.0):return
	var drift:=Vector3(rng.randf_range(0.25,0.65),rng.randf_range(0.95,1.65),rng.randf_range(-0.2,0.35))
	var col:=COAL if critical else SMOKE
	_ball("smoke",p+Vector3(rng.randf_range(-0.3,0.3),0.0,rng.randf_range(-0.3,0.3)),drift,col,
		rng.randf_range(0.42,0.74) if critical else rng.randf_range(0.30,0.55),
		rng.randf_range(1.0,1.65))
	if critical and rng.randf()<0.65:
		_ball("fireball",p+Vector3(rng.randf_range(-0.22,0.22),0.0,rng.randf_range(-0.22,0.22)),
			Vector3(rng.randf_range(-0.15,0.15),rng.randf_range(0.7,1.3),rng.randf_range(-0.15,0.15)),
			FLAME if rng.randf()<0.6 else HOT,rng.randf_range(0.22,0.40),rng.randf_range(0.22,0.42))
		if rng.randf()<0.35:
			_sparks(p,2,false)
		if rng.randf()<0.32:
			_heat_haze(p+Vector3.UP*0.5, 1.6, 1.35, 0.011)

func build_sparks(p:Vector3, extent:float)->void:
	if not _camera_near(p,p+Vector3.UP):return
	var at:=p+Vector3(rng.randf_range(-extent,extent),rng.randf_range(0.2,1.1),rng.randf_range(-extent,extent))
	_sparks(at,3,false)
	_ball("dust",Vector3(at.x,0.14,at.z),Vector3(rng.randf_range(-0.4,0.4),rng.randf_range(0.4,0.9),rng.randf_range(-0.4,0.4)),
		DUST,rng.randf_range(0.25,0.45),rng.randf_range(0.55,0.95))

func harvest_fx(p:Vector3)->void:
	if not _camera_near(p,p+Vector3.UP):return
	for i in 2:
		var v:=Vector3(rng.randf_range(-0.8,0.8),rng.randf_range(0.8,1.7),rng.randf_range(-0.8,0.8))
		_ball("spark",p+Vector3.UP*0.35,v,LITHIUM if i==0 else Color("#b5ff78"),rng.randf_range(0.05,0.09),rng.randf_range(0.25,0.48))

func _lightning(a:Vector3, b:Vector3, outer_col:Color, core_col:Color, segments:int, jitter:float, width:float, life:float)->void:
	var dir:=(b-a)
	var dist:=dir.length()
	if dist < 0.05: return
	var fwd:=dir / dist
	var side:=Vector3.UP.cross(fwd)
	if side.length_squared() < 0.01: side = Vector3.RIGHT
	side = side.normalized()
	var prev:=a
	for i in range(1, segments + 1):
		var u:=float(i) / float(segments)
		var pt:=a.lerp(b, u)
		if i < segments:
			pt += side * rng.randf_range(-jitter, jitter) + Vector3.UP * rng.randf_range(-jitter * 0.55, jitter * 0.75)
		_line(prev, pt, outer_col, width, life)
		_line(prev + Vector3.UP * 0.03, pt + Vector3.UP * 0.03, core_col, width * 0.42, life * 0.85)
		prev = pt

func _starburst(pos:Vector3, size_:float, core:Color, edge:Color, life:float)->void:
	var f:=_spawn("flare", "quad", pos, edge, true, life, size_)
	if f:
		f.end = Vector3(core.r, core.g, core.b)
		f.node.material_override = _ra3_add(3, 0, core, edge, 2.35)

func _shockwave(pos:Vector3, diameter:float, core:Color, edge:Color, life:float)->void:
	var f:=_spawn("shockwave", "quad", Vector3(pos.x, 0.16, pos.z), edge, true, life, diameter)
	if f:
		f.end = Vector3(core.r, core.g, core.b)
		f.node.material_override = _ra3_add(1, 0, core, edge, 2.2)

func _refract_shock(pos:Vector3, diameter:float, life:float, strength:float=0.036, tint:Color=Color("#ffe6b3"))->void:
	if _is_web or quality_level <= 0:
		return
	var f:=_spawn("refract_shock", "quad", Vector3(pos.x, 0.35, pos.z), tint, true, life, diameter)
	if f:
		f.glow = strength
		f.end = Vector3(tint.r, tint.g, tint.b)
		f.node.rotation = Vector3.ZERO
		f.node.material_override = _heat_shock_mat(0, 0, strength, tint)

func _heat_haze(pos:Vector3, size_:float, life:float, strength:float=0.014)->void:
	if _is_web or quality_level <= 0:
		return
	var f:=_spawn("heat_haze", "quad", pos, Color("#ffdfab"), true, life, size_)
	if f:
		f.glow = strength
		f.node.rotation = Vector3(0.72, 0.78, 0.0)
		f.node.material_override = _heat_shock_mat(1, 0, strength, Color("#ffdfab"))

func spawn_emp_dome(pos:Vector3, radius:float=11.5, tint:Color=CYAN_EDGE)->void:
	if not _camera_near(pos, pos + Vector3.UP * 4.0): return
	var is_pink := tint.r > 0.7
	var core_c := Color("#ffd6ea") if is_pink else CYAN_CORE
	var ring2_c := Color("#ff68a8") if is_pink else Color("#52a8ff")
	_flash_light(pos + Vector3.UP * 2.4, 3.6, radius * 1.4, 0.55, tint)
	var dome:=_spawn("emp_dome", "dome", Vector3(pos.x, 0.05, pos.z), tint, true, 0.88, radius * 2.15)
	if dome:
		dome.node.material_override = _ra3_add(2, 0, core_c, tint, 2.45)
	_shockwave(pos, radius * 2.15, core_c, tint, 0.68)
	_shockwave(pos + Vector3.UP * 0.08, radius * 1.55, Color("#ffffff"), ring2_c, 0.50)
	_refract_shock(pos, radius * 2.25, 0.72, 0.038, tint)
	_starburst(pos + Vector3.UP * 0.85, 5.2, core_c, tint, 0.36)
	for i in 6:
		var ang:=TAU * float(i) / 6.0 + rng.randf_range(-0.2, 0.2)
		var tip:=pos + Vector3(cos(ang) * radius * 0.72, rng.randf_range(0.3, 1.4), sin(ang) * radius * 0.72)
		_lightning(pos + Vector3.UP * 1.2, tip, tint, core_c, 5, 0.65, 0.13, 0.32)

func spawn_emp_sparks(pos:Vector3)->void:
	if not _camera_near(pos, pos + Vector3.UP): return
	var off:=Vector3(rng.randf_range(-0.65, 0.65), rng.randf_range(0.1, 0.9), rng.randf_range(-0.65, 0.65))
	_lightning(pos, pos + off, CYAN_EDGE, CYAN_CORE, 3, 0.18, 0.065, 0.16)
	_ball("spark", pos, Vector3(rng.randf_range(-1.8, 1.8), rng.randf_range(1.6, 3.2), rng.randf_range(-1.8, 1.8)), CYAN_CORE, 0.075, 0.22)

func spawn_artillery_beacon(pos:Vector3)->void:
	if not _camera_near(pos, pos + Vector3.UP * 5.0): return
	var ring:=_spawn("beacon_ring", "quad", Vector3(pos.x, 0.19, pos.z), Color("#ff4c29"), true, 1.65, 8.5)
	if ring:
		ring.node.material_override = _ra3_add(1, 0, Color("#ffe39e"), Color("#ff4422"), 1.8)
	_line(Vector3(pos.x, 0.2, pos.z), Vector3(pos.x, 12.0, pos.z), Color("#ff5e33"), 0.18, 1.45)
	_starburst(Vector3(pos.x, 0.35, pos.z), 2.8, HOT, Color("#ff4c29"), 0.55)

func fire(origin:Vector3,target:Vector3,weapon:String,faction:int)->void:
	if not _camera_near(origin,target):return
	var dir:=(target-origin).normalized()
	var dist:=origin.distance_to(target)
	if dist<0.03:return
	var start:=origin+dir*minf(0.18,dist*0.12)
	var arc:=Vector3.UP.cross(dir)
	if arc.length_squared()<0.01:arc=Vector3.RIGHT
	arc=arc.normalized()
	var signal_color:=Color("#ff1f5a") if faction==2 else (Color("#38a8ff") if faction==0 else Color("#ffbb55"))
	var core_color:=Color("#ff9ec4") if faction==2 else (CYAN_CORE if faction==0 else HOT)
	match weapon:
		"blade":
			_lightning(start, target, signal_color, core_color, 3, 0.16, 0.085, 0.16)
			var near:=target-dir*minf(0.45,dist*0.35)
			var p0:=near+arc*0.66+Vector3.UP*0.38
			var p1:=near+dir*0.26+arc*0.24+Vector3.UP*0.26
			var p2:=near+dir*0.36-arc*0.20+Vector3.UP*0.14
			var p3:=near-arc*0.64-Vector3.UP*0.02
			_line(p0,p1,signal_color,0.16,0.18)
			_line(p1,p2,core_color,0.13,0.18)
			_line(p2,p3,HOT,0.10,0.18)
			_starburst(target, 1.45, core_color, signal_color, 0.17)
			_shockwave(Vector3(target.x, 0.15, target.z), 1.55, core_color, signal_color, 0.18)
			_flash_light(target + Vector3.UP * 0.3, 1.05, 3.5, 0.14, signal_color)
			_sparks(target,11,false)
		"beam":
			# Signature RA3 Tesla / Prism crackling electric arc + razor core tracer!
			var segs:=clampi(roundi(dist * 0.72), 4, 7)
			_line(start, target, HOT, 0.12, 0.18)
			_lightning(start, target, signal_color, core_color, segs, 0.26, 0.15, 0.22)
			_lightning(start, target, core_color, signal_color, max(3, segs - 1), 0.16, 0.09, 0.18)
			_starburst(start, 1.50, core_color, signal_color, 0.16)
			_starburst(target, 1.95, core_color, signal_color, 0.21)
			_shockwave(Vector3(target.x, 0.16, target.z), 2.25, core_color, signal_color, 0.24)
			_flash_light(target + Vector3.UP * 0.3, 1.65, 5.6, 0.18, signal_color)
			_sparks(target,11,true)
		"repair","capture":
			var c:=Color("#76eb9f") if weapon=="repair" else Color("#ffd670")
			_lightning(start, target, c, Color("#f2fff8"), 3, 0.14, 0.055, 0.20)
			for j in 3:
				var f:=_spawn("transfer","orb",start.lerp(target,j*0.22),c,true,0.24,0.13)
				if f:f.end=target
		"flame":
			_starburst(start, 1.25, Color("#d4f4ff"), FLAME, 0.16)
			_flash_light(start.lerp(target, 0.55) + Vector3.UP * 0.4, 1.45, 4.6, 0.18, FLAME)
			var plume_cnt := 6 if _is_web else 10
			for i in plume_cnt:
				var frac:float=(i+1)/float(plume_cnt)
				var f:=_spawn("plume","dome",start,HOT if i<3 else (FLAME if i%2 else EMBER),true,0.20+frac*0.26,0.22+frac*0.66)
				if f:
					f.p=start.lerp(target,frac*0.26)
					f.end=start.lerp(target,frac)+arc*rng.randf_range(-0.32,0.32)*frac+Vector3.UP*(frac*0.24)
					f.node.material_override = _ra3_add(0, 0, HOT, EMBER, 2.25)
			_sparks(target, 7, false)
			_heat_haze(start.lerp(target, 0.65) + Vector3.UP * 0.4, 1.8, 0.65, 0.016)
			var sm:=_spawn("smoke","orb",target,COAL,false,0.65,0.52)
			if sm:
				sm.v=Vector3(0.15,1.05,0.04)
				sm.glow=1.0
				sm.node.material_override = _ra3_smoke(0, COAL, 1.0)
		_:
			var heavy:=weapon=="shell"
			var pulse:=weapon=="pulse"
			var mode:="shell" if heavy else ("transfer" if pulse else "tracer")
			var travel_t:=clampf(dist/(23.0 if heavy else 46.0),0.085,0.40)
			var tracer_col:=Color("#ff5288") if faction==2 else (Color("#80e2ff") if faction==0 else Color("#ffd36b"))
			var f:=_spawn(mode,"orb" if heavy or pulse else "line",start,signal_color if pulse else (HOT if heavy else tracer_col),true,
				travel_t,0.34 if heavy else (0.22 if pulse else 0.125))
			if f:
				f.end=target
				f.impact=true
				f.phase=0.0
			if heavy:
				var st_tr:=_spawn("shell_tracer","line",start,Color("#fff6cc"),true,travel_t,0.17)
				if st_tr:
					st_tr.end=target
					st_tr.prev_p=start
				_line(start, start + dir * minf(0.95, dist * 0.45), HOT, 0.24, 0.09)
				_line(start, start + dir * minf(0.65, dist * 0.35), FLAME, 0.34, 0.11)
				_starburst(start, 2.2, HOT, FLAME, 0.16)
				# Signature RA3 tank cannon muzzle pressure ring on the ground!
				_shockwave(Vector3(origin.x, 0.14, origin.z), 2.8, Color("#ffe3a8"), Color("#c79b65"), 0.28)
				_refract_shock(origin, 3.4, 0.30, 0.024, Color("#ffe6b3"))
				var ms:=_spawn("smoke","orb",start,GUN_SMOKE,false,0.95,0.68)
				if ms:
					ms.v=dir*1.1+Vector3.UP*0.55
					ms.glow=1.0
					ms.node.material_override = _ra3_smoke(0, GUN_SMOKE, 1.0)
				_flash_light(start,1.9,6.2,0.16,Color("#ffb048"))
				var side_dir:=Vector3(arc.x,0.0,arc.z)*(1.0 if rng.randf()<0.5 else -1.0)
				var cas:=_spawn("casing","box",origin+Vector3.UP*0.95+side_dir*0.4,Color("#e8c35a"),true,0.75,0.11)
				if cas:
					cas.v=side_dir*rng.randf_range(2.2,3.6)+Vector3.UP*rng.randf_range(3.4,5.0)-dir*0.8
			else:
				if pulse:
					var ptr:=_spawn("tracer","line",start,signal_color,true,travel_t,0.105)
					if ptr:
						ptr.end=target
				else:
					var core_tr:=_spawn("tracer","line",start,HOT,true,travel_t*0.92,0.075)
					if core_tr:
						core_tr.end=target
				_line(start, start + dir * minf(0.48, dist * 0.30), HOT, 0.12, 0.065)
				_starburst(start, 0.88, HOT, signal_color if pulse else tracer_col, 0.095)
				_ball("flash",start,Vector3.ZERO,signal_color if pulse else HOT,0.34,0.115)
				if quality_level >= 1:
					var gsm:=_spawn("smoke","orb",start,GUN_SMOKE,false,0.55,0.34)
					if gsm:
						gsm.v=dir*0.75+Vector3.UP*0.35
						gsm.node.material_override=_ra3_smoke(0,GUN_SMOKE,0.0)
				if pulse or rng.randf() < 0.45:
					_flash_light(start,0.85,3.4,0.09,FLAME)

func burst(p:Vector3,heavy:bool)->void:
	if not _camera_near(p,p+Vector3.UP):return
	if heavy:
		_heavy_burst(p)
		return
	if on_shake.is_valid():
		on_shake.call(0.48,p)
	var center:=p+Vector3.UP*0.36
	_flash_light(center+Vector3.UP*0.4,2.7,8.2,0.38,Color("#ff9438"))
	_spawn_scorch(p,rng.randf_range(2.0,2.8))
	_spawn_embers(p, 2 if _is_web else 5, 1.9, false)
	_spawn_debris(center,3,false)
	_starburst(center + Vector3.UP * 0.12, 3.2, HOT, FLAME, 0.24)
	_shockwave(p, 3.8, HOT, FLAME, 0.36)
	_refract_shock(p, 4.8, 0.38, 0.028, Color("#ffe6b3"))
	_heat_haze(p + Vector3.UP * 0.45, 2.0, 2.4, 0.012)
	var molten:=_spawn("molten", "quad", Vector3(p.x, 0.055, p.z), EMBER, true, 2.8, 2.15)
	if molten:
		molten.node.material_override = _ra3_add(4, 0, HOT, EMBER, 1.95)
	var fb_cnt := 3 if _is_web else 5
	for i in fb_cnt:
		var drift:=Vector3(rng.randf_range(-1,1),rng.randf_range(0.35,1.55),rng.randf_range(-1,1))
		var fb:=_spawn("fireball","dome",center+drift*0.20,FLAME if i%2 else HOT,true,rng.randf_range(0.34,0.58),rng.randf_range(0.68,1.20))
		if fb:
			fb.v=drift
			fb.node.material_override = _ra3_add(0, 0, HOT, EMBER, 2.25)
	var sm_cnt := 2 if (_is_web or quality_level <= 0) else 5
	for i in sm_cnt:
		var sdrift:=Vector3(rng.randf_range(-0.9,0.9),rng.randf_range(0.35,1.25),rng.randf_range(-0.9,0.9))
		var scol:Color = SOOT if i % 2 == 0 else COAL
		var sm:=_spawn("smoke","orb",center+sdrift*0.25,scol,false,rng.randf_range(2.4,3.6),rng.randf_range(0.85,1.35))
		if sm:
			sm.v=sdrift*0.42+Vector3.UP*0.85
			sm.glow=1.0
			sm.node.material_override = _ra3_smoke(0, scol, 1.0)
	_sparks(center, 6 if _is_web else 14, true)

func _heavy_burst(p:Vector3)->void:
	if on_shake.is_valid():
		on_shake.call(1.12,p)
	var center:=p+Vector3.UP*0.86
	_flash_light(center+Vector3.UP*0.6,4.4,15.0,0.72,Color("#ff8828"))
	_spawn_scorch(p,rng.randf_range(4.2,5.6))
	_spawn_embers(p, 4 if _is_web else 9, 3.2, true)
	_spawn_debris(center,8,true)
	shockwave_impulse(p, 12.5, 11.5)
	# Signature RA3 double shockwave + refractive lens + blazing starburst + molten crater + rising heat haze!
	_shockwave(p, 9.6, HOT, FLAME, 0.58)
	_shockwave(p + Vector3.UP * 0.08, 6.2, Color("#ffffff"), Color("#ff5924"), 0.40)
	_refract_shock(p, 12.0, 0.62, 0.044, Color("#ffe6b3"))
	_heat_haze(p + Vector3.UP * 0.75, 3.8, 4.4, 0.015)
	_starburst(center + Vector3.UP * 0.3, 6.6, HOT, FLAME, 0.34)
	var molten:=_spawn("molten", "quad", Vector3(p.x, 0.06, p.z), EMBER, true, 5.2, 4.5)
	if molten:
		molten.node.material_override = _ra3_add(4, 0, HOT, EMBER, 2.25)
	# Schedule staggered secondary ammo cook-off pops!
	var pop_cnt := 1 if _is_web else 3
	for k in pop_cnt:
		var ang:=rng.randf()*TAU
		pending_pops.append({
			"pos": p + Vector3(cos(ang) * rng.randf_range(0.8, 2.1), 0.4, sin(ang) * rng.randf_range(0.8, 2.1)),
			"delay": 0.14 + float(k) * 0.16
		})
	var offset:=rng.randf()*TAU
	var col_cnt := 4 if _is_web else (5 if quality_level <= 0 else 8)
	var tongue_cap := 3 if _is_web else 7
	var dust_cap := 2 if _is_web else 6
	var spark_per_ray := 1 if _is_web else 2
	for i in col_cnt:
		var ray:=Vector3(cos(offset+TAU*i/float(col_cnt)),0,sin(offset+TAU*i/float(col_cnt)))
		var origin:=center+ray*rng.randf_range(0.70,1.45)
		if i < tongue_cap:
			var tg:=_spawn("tongue","dome",origin,EMBER if i%3==0 else FLAME,true,rng.randf_range(0.56,0.92),rng.randf_range(1.45,2.15))
			if tg:
				tg.v=ray*rng.randf_range(0.55,1.55)+Vector3.UP*rng.randf_range(1.2,2.5)
				tg.node.material_override = _ra3_add(0, 0, HOT, EMBER, 2.3)
		var c_col:Color = SOOT if i%2==0 else COAL
		var col_s:=_spawn("column","orb",origin-Vector3.UP*0.15,c_col,false,rng.randf_range(3.4,5.2),rng.randf_range(1.55,2.35))
		if col_s:
			col_s.v=ray*rng.randf_range(0.35,0.85)+Vector3.UP*rng.randf_range(1.15,2.05)
			col_s.glow=1.0
			col_s.node.material_override = _ra3_smoke(0, c_col, 1.0)
		if i < dust_cap:
			var dst:=_spawn("dust","orb",p+ray*1.25+Vector3.UP*0.20,DUST,false,rng.randf_range(0.95,1.45),rng.randf_range(0.85,1.35))
			if dst:
				dst.v=ray*rng.randf_range(1.9,3.2)+Vector3.UP*0.28
				dst.node.material_override = _ra3_smoke(0, DUST, 0.0)
		for j in spark_per_ray:
			_ball("spark",origin,ray*rng.randf_range(3.8,7.4)+Vector3.UP*rng.randf_range(2.6,6.4),
				HOT if j==0 else FLAME,rng.randf_range(0.085,0.15),rng.randf_range(0.48,0.92))
	var crown:=_spawn("tongue","dome",center,HOT,true,0.82,2.25)
	if crown:
		crown.v=Vector3.UP*3.2
		crown.node.material_override = _ra3_add(0, 0, HOT, FLAME, 2.4)

func marker(p:Vector3,attack:bool)->void:
	var center:=Vector3(p.x,0.19,p.z)
	if attack:
		var acol:=Color("#ff4336")
		_spawn("mark","ring",center,acol,true,0.72,2.35)
		_spawn("mark","ring",center+Vector3.UP*0.03,HOT,true,0.50,1.35)
		for d:Vector3 in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
			_line(center+d*0.38,center+d*0.92,acol,0.095,0.52)
		_starburst(center+Vector3.UP*0.12, 1.05, HOT, acol, 0.22)
	else:
		var mcol:=Color("#4db2ff")
		_spawn("mark","ring",center,mcol,true,0.63,2.1)
		for d:Vector3 in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
			_line(center+d*0.45,center+d*0.75,mcol,0.07,0.42)

func spawn_wreck(pos:Vector3,yaw:float,heavy:bool=true)->void:
	if wrecks.size()>=14:
		var old:Dictionary=wrecks.pop_front()
		if is_instance_valid(old.node):old.node.queue_free()
	var root:=Node3D.new()
	root.position=Vector3(pos.x,0.0,pos.z)
	root.rotation=Vector3(rng.randf_range(-0.14,0.14),yaw+rng.randf_range(-0.25,0.25),rng.randf_range(-0.18,0.18))
	var mat:=_surface(COAL,false,12)
	var hull:=MeshInstance3D.new()
	hull.mesh=_mesh("box")
	hull.material_override=mat
	hull.scale=Vector3(1.45,0.44,1.95) if heavy else Vector3(1.1,0.34,1.5)
	hull.position.y=0.22
	root.add_child(hull)
	if heavy:
		for sx:float in [-0.74, 0.74]:
			var tr:=MeshInstance3D.new()
			tr.mesh=_mesh("box")
			tr.material_override=mat
			tr.scale=Vector3(0.24,0.34,1.88)
			tr.position=Vector3(sx,0.17,0.0)
			root.add_child(tr)
	var ember:=MeshInstance3D.new()
	ember.mesh=_mesh("box")
	ember.material_override=_wreck_ember_mat(4)
	ember.scale=Vector3(0.76,0.22,0.88) if heavy else Vector3(0.55,0.16,0.62)
	ember.position=Vector3(0.0,0.42,0.0)
	root.add_child(ember)
	add_child(root)
	wrecks.append({"node":root,"age":0.0,"life":20.0,"smoke_cd":0.1,"ember_node":ember,"ember_step":4})
	_spawn_embers(pos, 5 if heavy else 3, 1.5, heavy)
	# Physical pop-top cook-off: blow the tank's turret off as a real RigidBody3D on desktop!
	if not _is_web and heavy and _camera_near(pos, pos+Vector3.UP*2.0):
		if debris.size()>=DEBRIS_LIMIT:
			var oldest:DebrisPiece=debris.pop_front()
			if is_instance_valid(oldest.body):oldest.body.queue_free()
		var tbody:=RigidBody3D.new()
		tbody.collision_layer=0
		tbody.collision_mask=1 | 2
		tbody.mass=2.8
		tbody.physics_material_override=debris_phys_mat
		tbody.linear_damp=0.14
		tbody.angular_damp=0.22
		var tcol:=CollisionShape3D.new()
		var tshape:=BoxShape3D.new()
		tshape.size=Vector3(0.88,0.34,1.02)
		tcol.shape=tshape
		tbody.add_child(tcol)
		var tmesh:=MeshInstance3D.new()
		tmesh.mesh=_mesh("box")
		tmesh.material_override=_surface(Color("#252a2b"),false,12)
		tmesh.scale=Vector3(0.88,0.34,1.02)
		tbody.add_child(tmesh)
		var bmesh:=MeshInstance3D.new()
		bmesh.mesh=_mesh("box")
		bmesh.material_override=_surface(COAL,false,12)
		bmesh.scale=Vector3(0.14,0.14,1.15)
		bmesh.position=Vector3(0.0,0.02,0.82)
		tbody.add_child(bmesh)
		tbody.position=Vector3(pos.x,0.92,pos.z)
		tbody.rotation.y=yaw
		add_child(tbody)
		var toss:=Vector3(rng.randf_range(-1,1),0.0,rng.randf_range(-1,1)).normalized()
		tbody.apply_impulse((toss*rng.randf_range(3.2,6.8)+Vector3.UP*rng.randf_range(8.5,13.5))*tbody.mass)
		tbody.apply_torque_impulse(Vector3(rng.randf_range(-14,14),rng.randf_range(-10,10),rng.randf_range(-14,14)))
		var dp:=DebrisPiece.new()
		dp.body=tbody
		dp.life=8.5
		debris.append(dp)


func _process(dt:float)->void:
	for i in range(rad_shells.size()-1,-1,-1):
		var rs:Dictionary=rad_shells[i]
		rs.age=float(rs.age)+dt
		var t:=clampf(float(rs.age)/maxf(0.01,float(rs.life)),0.0,1.0)
		var rnode:Node3D=rs.node
		if t>=1.0:
			if is_instance_valid(rnode):rnode.queue_free()
			var end_p:Vector3=rs.end
			rad_shells.remove_at(i)
			_sparks(end_p,7,true)
			_starburst(end_p+Vector3.UP*0.18,2.4,HOT,FLAME,0.22)
			_shockwave(end_p,3.0,HOT,FLAME,0.32)
			continue
		if is_instance_valid(rnode):
			var p:Vector3=(rs.start as Vector3).lerp(rs.end as Vector3,t)
			p.y+=sin(t*PI)*1.8
			rnode.position=p
			rnode.rotation+=(rs.spin as Vector3)*dt
			rs.smoke_cd=float(rs.smoke_cd)-dt
			if float(rs.smoke_cd)<=0.0:
				rs.smoke_cd=0.045
				var tr:=_spawn("smoke","orb",p,SMOKE,false,0.42,0.26)
				if tr:
					tr.v=Vector3(rng.randf_range(-0.2,0.2),0.35,rng.randf_range(-0.2,0.2))
					tr.glow=1.0
					tr.node.material_override=_ra3_smoke(1,SMOKE,1.0)
	for i in range(pending_pops.size()-1,-1,-1):
		var pop:Dictionary=pending_pops[i]
		pop.delay=float(pop.delay)-dt
		if float(pop.delay)<=0.0:
			var pp:Vector3=pop.pos
			pending_pops.remove_at(i)
			_starburst(pp + Vector3.UP * 0.35, 3.2, HOT, FLAME, 0.22)
			_shockwave(pp, 3.8, HOT, FLAME, 0.30)
			var fb:=_spawn("fireball","dome",pp+Vector3.UP*0.35,FLAME,true,0.42,1.25)
			if fb:
				fb.v=Vector3(rng.randf_range(-0.6,0.6),1.6,rng.randf_range(-0.6,0.6))
				fb.node.material_override=_ra3_add(0,0,HOT,EMBER,1.9)
			var psm:=_spawn("smoke","orb",pp+Vector3.UP*0.45,SOOT,false,rng.randf_range(2.2,3.4),rng.randf_range(0.95,1.45))
			if psm:
				psm.v=Vector3(rng.randf_range(-0.4,0.4),1.1,rng.randf_range(-0.4,0.4))
				psm.glow=1.0
				psm.node.material_override=_ra3_smoke(0,SOOT,1.0)
			_spawn_embers(pp,2,1.2,false)
			_sparks(pp+Vector3.UP*0.3, 8, true)
	for i in range(wrecks.size()-1,-1,-1):
		var w:Dictionary=wrecks[i]
		w.age=float(w.age)+dt
		w.smoke_cd=float(w.smoke_cd)-dt
		if float(w.age)>=float(w.life):
			if is_instance_valid(w.node):w.node.queue_free()
			wrecks.remove_at(i)
			continue
		if is_instance_valid(w.node):
			var enode:MeshInstance3D=w.get("ember_node")
			if is_instance_valid(enode):
				var heat:float=clampf(1.0-float(w.age)/12.5,0.0,1.0)
				var flick:float=clampf(heat*(0.85+0.25*sin(float(w.age)*6.5+float(i))),0.0,1.0)
				var estep:int=clampi(int(round(flick*4.0)),0,4)
				if estep!=int(w.get("ember_step",-1)):
					w["ember_step"]=estep
					enode.material_override=_wreck_ember_mat(estep)
			if float(w.age)>float(w.life)-2.5:
				w.node.position.y-=dt*0.35
			elif float(w.smoke_cd)<=0.0:
				damage_smoke(w.node.position+Vector3.UP*0.55,float(w.age)<8.5)
				if float(w.age)<7.5 and rng.randf()<0.45:
					_sparks(w.node.position+Vector3.UP*0.42,3,false)
				w.smoke_cd=0.46
	for entry in blast_lights:
		if float(entry.left)>0.0:
			entry.left=maxf(0.0,float(entry.left)-dt)
			var l:OmniLight3D=entry.light
			l.light_energy=float(entry.energy)*pow(float(entry.left)/maxf(0.01,float(entry.max)),1.5)
			l.visible=float(entry.left)>0.0
	for i in range(debris.size()-1,-1,-1):
		var dp:=debris[i]
		dp.age+=dt
		if not is_instance_valid(dp.body):
			debris.remove_at(i)
			continue
		if dp.age>=dp.life:
			dp.body.queue_free()
			debris.remove_at(i)
		elif dp.age>dp.life-0.6:
			dp.body.collision_mask=0
			dp.body.position.y-=dt*0.75
	for bi in range(mini(blood_decals.size(), blood_ages.size())):
		var bmark := blood_decals[bi]
		if not is_instance_valid(bmark) or not bmark.visible:
			continue
		blood_ages[bi] += dt
		var b_age: float = blood_ages[bi]
		if b_age >= 11.0:
			bmark.hide()
		elif b_age > 8.0:
			var shrink := 1.0 - clampf((b_age - 8.0) / 3.0, 0.0, 1.0)
			var base_sc: Vector2 = bmark.get_meta("base_scale", Vector2(0.45, 0.45))
			bmark.scale = Vector3(base_sc.x * shrink, 1.0, base_sc.y * shrink)
	for i in range(tread_marks.size()):
		if i >= tread_ages.size():
			break
		var tmark: MeshInstance3D = tread_marks[i]
		if not is_instance_valid(tmark) or not tmark.visible:
			continue
		var t_age: float = tread_ages[i] + dt
		tread_ages[i] = t_age
		if t_age >= 10.0:
			tmark.hide()
		elif t_age > 6.0:
			var step := clampi(int(((t_age - 6.0) / 4.0) * 5.0) + 1, 1, 5)
			var is_hv := bool(tmark.get_meta("heavy_track", false))
			tmark.material_override = _tread_mat(step, is_hv)
	for i in range(live.size()-1,-1,-1):
		var f:=live[i]
		f.age+=dt
		if f.age>=f.life:
			var hit:=f.impact
			var heavy:=f.mode=="shell"
			var end:=f.end
			f.node.hide()
			live[i]=live[-1]
			live.pop_back()
			available.append(f)
			if hit:
				_sparks(end,7 if heavy else 3,heavy)
				if heavy:
					_flash_light(end + Vector3.UP * 0.3, 1.85, 6.0, 0.22, FLAME)
					_starburst(end + Vector3.UP * 0.15, 2.3, HOT, FLAME, 0.20)
					_shockwave(end, 2.9, HOT, FLAME, 0.30)
					_refract_shock(end, 3.4, 0.30, 0.024, Color("#ffe6b3"))
					var fb:=_spawn("fireball","dome",end+Vector3.UP*0.18,FLAME,true,0.36,0.92)
					if fb:
						fb.v=Vector3(0,1.1,0)
						fb.node.material_override=_ra3_add(0,0,HOT,EMBER,2.2)
					for si in 2:
						var sm:=_spawn("smoke","orb",end+Vector3(rng.randf_range(-0.35,0.35),0.18,rng.randf_range(-0.35,0.35)),SOOT,false,rng.randf_range(1.8,2.6),rng.randf_range(0.72,1.05))
						if sm:
							sm.v=Vector3(rng.randf_range(-0.3,0.3),0.85+float(si)*0.25,rng.randf_range(-0.3,0.3))
							sm.glow=1.0
							sm.node.material_override=_ra3_smoke(0,SOOT,1.0)
					_spawn_embers(end, 3, 1.4, false)
					if on_shake.is_valid():
						on_shake.call(0.18,end)
				else:
					var ld:=_spawn("dust","orb",end+Vector3.UP*0.12,DUST,false,0.34,rng.randf_range(0.22,0.34))
					if ld:
						ld.v=Vector3(rng.randf_range(-0.35,0.35),0.65,rng.randf_range(-0.35,0.35))
						ld.node.material_override=_ra3_smoke(0,DUST,0.0)
					_ball("flash",end+Vector3.UP*0.12,Vector3.ZERO,HOT,0.26,0.085)
					_ball("spark",end+Vector3.UP*0.12,Vector3(rng.randf_range(-2.2,2.2),rng.randf_range(2.2,4.4),rng.randf_range(-2.2,2.2)),HOT,0.075,0.28)
			continue
		var t:=clampf(f.age/maxf(0.001,f.life), 0.0, 1.0)
		var qstep:=clampi(int(t * 7.99), 0, 7)
		var where:=f.p+f.v*f.age
		var size_:Vector3=Vector3.ONE*f.size
		match f.mode:
			"prewarm":
				continue
			"line":
				_bar(f.node,f.p,f.end,f.size*(1.0-0.8*t))
				continue
			"tracer":
				var at:=f.p.lerp(f.end,t)
				var length:=clampf(f.p.distance_to(f.end)*0.36,0.55,2.60)
				var dir:=f.p.direction_to(f.end)
				_bar(f.node,at-dir*minf(length,f.p.distance_to(at)),at+dir*0.16,f.size*(1.0-0.25*t))
				continue
			"shell_tracer":
				where=f.p.lerp(f.end,t)
				var s_arc:=clampf(f.p.distance_to(f.end)*0.12, 0.35, 3.2)
				where.y+=sin(t*PI)*s_arc
				if f.prev_p.distance_squared_to(where)>0.0001:
					var tail_a:=where.lerp(f.prev_p, 2.2)
					_bar(f.node, tail_a, where, f.size*(1.0-0.35*t))
				f.prev_p=where
				continue
			"shell","transfer":
				where=f.p.lerp(f.end,t)
				if f.mode=="shell":
					var dist_arc:=clampf(f.p.distance_to(f.end)*0.12, 0.35, 3.2)
					where.y+=sin(t*PI)*dist_arc
					f.phase += dt
					var trail_cd := 0.055 if _is_web else (0.036 if quality_level <= 0 else 0.022)
					if f.phase >= trail_cd:
						f.phase = 0.0
						var tr:=_spawn("smoke","orb",where,GUN_SMOKE,false,0.78,0.24)
						if tr:
							tr.v=Vector3(rng.randf_range(-0.18,0.18),0.24,rng.randf_range(-0.18,0.18))
							tr.glow=0.0
							tr.node.material_override=_ra3_smoke(0,GUN_SMOKE,0.0)
				elif f.impact and not _is_web and quality_level >= 1:
					f.phase += dt
					if f.phase >= 0.036:
						f.phase = 0.0
						var pcol := Color("#dfe4ea")
						var ptr_s:=_spawn("smoke","orb",where,pcol,false,0.48,0.16)
						if ptr_s:
							ptr_s.v=Vector3(rng.randf_range(-0.12,0.12),0.18,rng.randf_range(-0.12,0.12))
							ptr_s.glow=0.0
							ptr_s.node.material_override=_ra3_smoke(0,pcol,0.0)
				size_*=1.0+sin(t*PI)*0.35
			"flash":
				size_*=(0.50+sin(t*PI)*0.85)*(1.0-t*0.85)
				f.node.material_override=_surface(f.tint,true,clampi(ceili((1.0-t)*12.0),1,12))
			"light_pool":
				var lp_step:=clampi(int(pow(t, 0.78) * 7.99), 0, 7)
				var lp_diam:=f.size * (0.80 + 0.26 * smoothstep(0.0, 0.35, t)) * (1.0 - 0.16 * t)
				size_=Vector3(lp_diam, 1.0, lp_diam)
				f.node.material_override=_light_pool_mat(lp_step, f.tint, f.glow)
				f.node.rotation=Vector3.ZERO
			"flare":
				var fc:=Color(f.end.x, f.end.y, f.end.z)
				var sc:=f.size * (0.45 + sin(minf(1.0, t * 2.2) * PI * 0.5) * 0.72) * (1.0 - t * 0.35)
				size_=Vector3(sc, 1.0, sc)
				f.node.material_override=_ra3_add(3, qstep, fc, f.tint, 2.0)
				f.node.rotation=Vector3(0.45, f.phase + t * 1.8, 0.0)
			"shockwave":
				var sc_c:=Color(f.end.x, f.end.y, f.end.z)
				var diam:=f.size * (0.14 + smoothstep(0.0, 1.0, t) * 0.92)
				size_=Vector3(diam, 1.0, diam)
				f.node.material_override=_ra3_add(1, qstep, sc_c, f.tint, 2.2)
				f.node.rotation=Vector3.ZERO
			"ban_wave":
				var diam:=f.size * (0.45 + smoothstep(0.0, 1.0, t) * 0.60)
				size_=Vector3(diam, 1.0, diam)
				if not _ban_frame_mats.is_empty():
					f.node.material_override=_ban_frame_mats[clampi(qstep, 0, _ban_frame_mats.size()-1)]
				f.node.rotation=Vector3(0.0, f.phase + t * 0.25, 0.0)
			"refract_shock":
				var rc:=Color(f.end.x, f.end.y, f.end.z)
				var diam:=f.size * (0.16 + smoothstep(0.0, 1.0, t) * 0.90)
				size_=Vector3(diam, 1.0, diam)
				f.node.material_override=_heat_shock_mat(0, qstep, f.glow, rc)
				f.node.rotation=Vector3.ZERO
			"heat_haze":
				where=f.p + Vector3.UP * (t * 1.15)
				var sc:=f.size * (0.72 + t * 0.55)
				size_=Vector3(sc, 1.0, sc)
				f.node.material_override=_heat_shock_mat(1, qstep, f.glow, f.tint)
				f.node.rotation=Vector3(0.72, 0.78, 0.0)
			"emp_dome":
				var diam:=f.size * (0.08 + pow(t, 0.55) * 0.96)
				size_=Vector3(diam, diam * 0.58, diam)
				f.node.material_override=_ra3_add(2, qstep, CYAN_CORE, CYAN_EDGE, 2.15)
				f.node.rotation=Vector3(0.0, t * 1.4, 0.0)
			"molten":
				var diam:=f.size * (0.85 + 0.18 * (1.0 - t))
				size_=Vector3(diam, 1.0, diam)
				f.node.material_override=_ra3_add(4, qstep, HOT, EMBER, 1.75)
				f.node.rotation=Vector3(0.0, f.phase, 0.0)
			"beacon_ring":
				var pulse_t:=fmod(t * 2.8, 1.0)
				var bq:=clampi(int(pulse_t * 7.99), 0, 7)
				var diam:=f.size * (1.05 - pulse_t * 0.65)
				size_=Vector3(diam, 1.0, diam)
				f.node.material_override=_ra3_add(1, bq, Color("#ffe39e"), Color("#ff4422"), 1.85)
				f.node.rotation=Vector3.ZERO
			"fireball":
				size_*=(0.52+sin(t*PI)*0.88)*(1.0-t*0.32)
				f.node.material_override=_ra3_add(0, qstep, HOT, EMBER, 1.9)
			"tongue":
				var amplitude:float=(0.72+0.64*sin(t*PI))*(1.0-smoothstep(0.45,1.0,t))
				size_*=Vector3(amplitude,amplitude*(1.08+t*0.75),amplitude)
				f.node.material_override=_ra3_add(0, qstep, HOT, EMBER, 1.95)
			"column","dust":
				var is_dust := f.mode == "dust"
				where += WIND_DRIFT * ((0.35 if is_dust else 1.0) * f.age)
				var expansion:float=(0.48+smoothstep(0.0,0.92,t)*(1.95 if is_dust else 1.75))
				size_*=Vector3(expansion*1.15,expansion*(0.42 if is_dust else 1.28),expansion)
				f.node.material_override=_ra3_smoke(qstep, f.tint, f.glow)
			"plume":
				where=f.p.lerp(f.end,t)+Vector3.UP*0.14*sin(PI*t)
				size_*=(0.55+sin(PI*t)*0.85)
				f.node.material_override=_ra3_add(0, qstep, HOT, EMBER, 1.85)
			"smoke":
				where += WIND_DRIFT * f.age
				size_*=0.48+t*1.85
				f.node.material_override=_ra3_smoke(qstep, f.tint, f.glow)
			"ember_bed":
				if f.p.y > 0.06 or f.v.length_squared() > 0.04:
					f.v.y -= 14.0 * dt
					f.p += f.v * dt
					if f.p.y <= 0.06:
						f.p.y = 0.06
						if absf(f.v.y) > 0.8:
							f.v = Vector3(f.v.x * 0.45, absf(f.v.y) * 0.25, f.v.z * 0.45)
						else:
							f.v = Vector3.ZERO
				where = f.p
				var flick := 0.72 + 0.28 * sin(f.age * 11.0 + f.phase)
				var cool := 1.0 - smoothstep(0.70, 1.0, t)
				var op := clampi(roundi(flick * cool * 12.0), 3, 12)
				size_ *= (0.75 + 0.35 * flick) * clampf(cool * 1.4, 0.25, 1.0)
				f.node.material_override = _surface(f.tint, cool > 0.25, op)
			"spark":
				# Real gravity + ground bounce for RA3 ember sparks!
				f.v.y -= 13.5 * dt
				f.p += f.v * dt
				if f.p.y < 0.055:
					f.p.y = 0.055
					f.v.y = absf(f.v.y) * 0.44
					f.v.x *= 0.76
					f.v.z *= 0.76
				where = f.p
				_bar(f.node, where, where + f.v * 0.088, f.size * (1.0 - 0.65 * t))
				continue
			"blood":
				f.v.y -= 15.0 * dt
				f.p += f.v * dt
				if f.p.y < 0.048:
					f.p.y = 0.048
					f.v *= Vector3(0.35, -0.15, 0.35)
				where = f.p
				if f.v.length_squared() > 0.25:
					_bar(f.node, where, where + f.v * 0.055, f.size * (1.0 - 0.35 * t))
					continue
				size_ *= (1.0 - 0.45 * t)
			"casing":
				f.v.y -= 14.0 * dt
				f.p += f.v * dt
				if f.p.y < 0.05:
					f.p.y = 0.05
					f.v.y = absf(f.v.y) * 0.42
					f.v.x *= 0.68
					f.v.z *= 0.68
				where = f.p
				size_ = Vector3(f.size * 0.65, f.size * 0.65, f.size * 1.7) * (1.0 - 0.35 * t)
				f.node.rotation = Vector3(t * 14.0, f.phase + t * 9.0, t * 7.0)
			"chip":
				where.y=maxf(0.045,where.y-f.age*f.age*4.8)
				size_*=1.0-0.70*t
			"water_drop":
				f.v.y -= 13.8 * dt
				f.p += f.v * dt
				where = f.p
				size_ *= (1.0 - 0.52 * t)
				f.node.material_override = _surface(f.tint, true, clampi(ceili((1.0 - t) * 10.0), 1, 11))
			"water_bubble":
				f.p += f.v * dt
				where = f.p + Vector3(sin(f.phase + f.age * 7.5) * 0.07, 0.0, cos(f.phase + f.age * 6.5) * 0.07)
				size_ *= (0.35 + sin(t * PI) * 0.95)
				f.node.material_override = _surface(f.tint, true, clampi(ceili((1.0 - t) * 9.0), 1, 11))
			"wave","mark":
				var diameter:=f.size*(0.38+t*1.02)
				size_=Vector3(diameter,0.18,diameter)
				f.node.material_override=_surface(f.tint,f.lit,clampi(ceili((1.0-t)*11.0),1,11))
		f.node.position=where
		f.node.scale=size_
		if f.mode=="chip":f.node.rotation=Vector3(t*4.8,f.phase+t*4.3,t)
