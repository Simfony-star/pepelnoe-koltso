extends RefCounted

# All colour lives on shared primitive resources. Clearing material_override
# after construction or placement therefore restores the original finish.
const Weather := preload("res://scripts/district_weather.gd")
const HeatShock := preload("res://scripts/heat_shock.gdshader")
const PavingTile := preload("res://scripts/paving_tile.gdshader")
static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}
static var _harvester_cache: Dictionary = {}
static var _glb_cache: Dictionary = {}
static var _polished: Dictionary = {}
static var _blue_meshes: Dictionary = {}
static var _blue_mats: Dictionary = {}
static var _smoke_mesh: SphereMesh
static var _smoke_proc: Dictionary = {}
static var _chimney_heat_mesh: PlaneMesh
static var _slab_mesh: BoxMesh
static var _is_web: bool = OS.has_feature("web")
static var _micro_cache: Dictionary = {}


static func micro_tex(key: String) -> Texture2D:
	if _micro_cache.has(key):
		return _micro_cache[key] as Texture2D
	var p := "res://assets/textures/%s.png" % key
	var tex: Texture2D = load(p) as Texture2D if ResourceLoader.exists(p) else null
	_micro_cache[key] = tex
	return tex


static func apply_micro_pbr(smat: StandardMaterial3D, surface_kind: String) -> void:
	if smat == null or smat.albedo_texture != null or smat.emission_enabled:
		return
	var nrm_key := "pk_metal_normal"
	var nrm_scale := 0.42
	var uv_sc := 3.0
	match surface_kind:
		"glass":
			nrm_key = "pk_glass_normal"
			nrm_scale = 0.22
			uv_sc = 2.5
		"rubber":
			nrm_key = "pk_paint_normal"
			nrm_scale = 0.36
			uv_sc = 4.0
		"matte":
			nrm_key = "pk_paint_normal"
			nrm_scale = 0.34
			uv_sc = 3.2
	var ntex := micro_tex(nrm_key)
	if ntex != null:
		smat.normal_enabled = true
		smat.normal_texture = ntex
		smat.normal_scale = nrm_scale
	smat.uv1_scale = Vector3(uv_sc, uv_sc, uv_sc)


static func _remap_color(c: Color, is_linear: bool, src_faction: int, color_slot: int) -> Color:
	var sc := c.linear_to_srgb() if is_linear else c
	var out := sc
	var changed := false
	if src_faction == 0:
		if sc.s > 0.28 and c.g > c.r * 1.30 and c.g > 0.015:
			var t: float = clampf((sc.h - 0.30) / 0.25, 0.0, 1.0)
			if color_slot == 0:
				out = Color.from_hsv(lerpf(0.595, 0.630, t), clampf(sc.s * 1.12, 0.42, 0.96), clampf(sc.v * 1.08, 0.10, 1.0), sc.a)
			else:
				out = Color.from_hsv(lerpf(0.012, 0.062, t), clampf(sc.s * 1.12, 0.52, 0.96), clampf(sc.v * 1.06, 0.12, 1.0), sc.a)
			changed = true
	elif color_slot == 0:
		if sc.s > 0.42 and c.r > c.b * 1.45 and c.r > 0.02 and (sc.h <= 0.12 or sc.h >= 0.92):
			var ht: float = clampf(sc.h / 0.12, 0.0, 1.0) if sc.h <= 0.12 else 0.0
			out = Color.from_hsv(lerpf(0.585, 0.628, ht), clampf(sc.s * 1.05, 0.45, 0.96), clampf(sc.v * 1.05, 0.12, 1.0), sc.a)
			changed = true
	if not changed:
		return c
	return out.srgb_to_linear() if is_linear else out


static func _recolor_mesh(mesh: Mesh, src_faction: int, color_slot: int) -> Mesh:
	if src_faction == 1 and color_slot == 1:
		return mesh
	var slot: int = src_faction * 2 + color_slot
	var by_mesh: Dictionary = _blue_meshes.get(mesh, {})
	if by_mesh.has(slot):
		return by_mesh[slot]
	if not (mesh is ArrayMesh):
		return mesh
	var src := mesh as ArrayMesh
	var dst := ArrayMesh.new()
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		if arrays.size() > Mesh.ARRAY_COLOR and arrays[Mesh.ARRAY_COLOR] != null:
			var cols: PackedColorArray = (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate()
			for i in cols.size():
				cols[i] = _remap_color(cols[i], true, src_faction, color_slot)
			arrays[Mesh.ARRAY_COLOR] = cols
		dst.add_surface_from_arrays(src.surface_get_primitive_type(s), arrays)
		var sname := src.surface_get_name(s)
		if not sname.is_empty():
			dst.surface_set_name(s, sname)
		var smat := src.surface_get_material(s)
		if smat is StandardMaterial3D:
			var std := smat as StandardMaterial3D
			var c: Color = std.albedo_color
			var em: Color = std.emission
			var recolor_alb: bool = _remap_color(c, false, src_faction, color_slot) != c
			var recolor_em := false
			if std.emission_enabled:
				if src_faction == 0:
					recolor_em = em.g > em.r * 1.25 and em.g > 0.20 and not (em.r > 0.35 and em.b < 0.25)
				elif color_slot == 0:
					recolor_em = em.r > em.b * 2.0 and em.r > 0.40
			if recolor_alb or recolor_em:
				var by_mat: Dictionary = _blue_mats.get(std, {})
				if not by_mat.has(slot):
					var copy := std.duplicate() as StandardMaterial3D
					if recolor_alb:
						copy.albedo_color = _remap_color(c, false, src_faction, color_slot)
					if recolor_em:
						copy.emission = Color("#2ea8ff") if color_slot == 0 else Color("#ff6628")
						copy.emission_energy_multiplier = maxf(copy.emission_energy_multiplier, 2.35)
					by_mat[slot] = copy
					_blue_mats[std] = by_mat
				smat = by_mat[slot]
		dst.surface_set_material(s, smat)
	by_mesh[slot] = dst
	_blue_meshes[mesh] = by_mesh
	return dst


static func _recolor_zoomer_mesh(mesh: Mesh) -> Mesh:
	return _recolor_mesh(mesh, 0, 0)


static func _polish_glb(node: Node3D, src_faction: int = 1, color_slot: int = -1) -> void:
	var cslot: int = src_faction if color_slot < 0 else clampi(color_slot, 0, 2)
	var do_recolor: bool = (src_faction != 2 and cslot != 2) and (src_faction == 0 or cslot != src_faction)
	var queue: Array[Node] = [node]
	while not queue.is_empty():
		var cur: Node = queue.pop_back()
		for ch in cur.get_children():
			queue.append(ch)
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if do_recolor and mi.mesh != null:
				mi.mesh = _recolor_mesh(mi.mesh, src_faction, cslot)
			var mesh: Mesh = mi.mesh
			if mesh == null or _polished.has(mesh):
				continue
			_polished[mesh] = true
			for s in mesh.get_surface_count():
				var smat: StandardMaterial3D = mesh.surface_get_material(s) as StandardMaterial3D
				if smat == null:
					continue
				var lum: float = smat.albedo_color.get_luminance()
				if smat.albedo_texture != null:
					smat.roughness = clampf(smat.roughness, 0.28, 0.68)
				elif smat.emission_enabled:
					smat.emission_energy_multiplier = maxf(smat.emission_energy_multiplier, 2.60)
				elif smat.albedo_color.b > smat.albedo_color.r * 1.15 and lum < 0.28:
					smat.roughness = 0.10
					smat.metallic = 0.58
					smat.metallic_specular = 0.90
					apply_micro_pbr(smat, "glass")
				elif lum < 0.13 and smat.albedo_color.s < 0.22:
					smat.roughness = 0.85
					smat.metallic = 0.04
					smat.metallic_specular = 0.26
					apply_micro_pbr(smat, "rubber")
				elif smat.roughness >= 0.64 and smat.metallic <= 0.16:
					smat.roughness = clampf(smat.roughness, 0.62, 0.88)
					smat.metallic = minf(smat.metallic, 0.10)
					smat.metallic_specular = 0.40
					apply_micro_pbr(smat, "matte")
				else:
					smat.roughness = clampf(smat.roughness * 0.80, 0.24, 0.52)
					smat.metallic = clampf(maxf(smat.metallic, 0.28), 0.24, 0.80)
					smat.metallic_specular = 0.80
					apply_micro_pbr(smat, "metal")
					if not _is_web:
						smat.rim_enabled = true
						smat.rim = 0.30
						smat.rim_tint = 0.46


static func _add_chimney_smoke(root: Node3D, at: Vector3, warm_tint: Color) -> void:
	if _smoke_mesh == null:
		_smoke_mesh = SphereMesh.new()
		_smoke_mesh.radius = 0.22
		_smoke_mesh.height = 0.44
		_smoke_mesh.radial_segments = 6
		_smoke_mesh.rings = 3
		var smat := StandardMaterial3D.new()
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.vertex_color_use_as_albedo = true
		smat.roughness = 1.0
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_smoke_mesh.material = smat
	var key := warm_tint.to_html(true)
	if not _smoke_proc.has(key):
		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color(warm_tint.r, warm_tint.g, warm_tint.b, 0.0), warm_tint, Color(warm_tint.r * 0.8, warm_tint.g * 0.8, warm_tint.b * 0.8, 0.0)])
		grad.offsets = PackedFloat32Array([0.0, 0.24, 1.0])
		var gtex := GradientTexture1D.new()
		gtex.gradient = grad
		var curve := Curve.new()
		curve.add_point(Vector2(0.0, 0.35))
		curve.add_point(Vector2(0.5, 1.10))
		curve.add_point(Vector2(1.0, 1.95))
		var ctex := CurveTexture.new()
		ctex.curve = curve
		var proc := ParticleProcessMaterial.new()
		proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		proc.emission_sphere_radius = 0.14
		proc.direction = Vector3(0.28, 1.0, 0.14).normalized()
		proc.spread = 14.0
		proc.initial_velocity_min = 0.55
		proc.initial_velocity_max = 0.95
		proc.gravity = Vector3(0.12, 0.14, 0.06)
		proc.color_ramp = gtex
		proc.scale_curve = ctex
		_smoke_proc[key] = proc
	var emitter := GPUParticles3D.new()
	emitter.name = "ChimneySmoke"
	emitter.position = at
	emitter.amount = 6
	emitter.lifetime = 3.2
	emitter.preprocess = 1.5
	emitter.visibility_aabb = AABB(Vector3(-2.5, -0.5, -2.5), Vector3(6, 7, 6))
	emitter.process_material = _smoke_proc[key]
	emitter.draw_pass_1 = _smoke_mesh
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(emitter)
	if _is_web:
		return
	if _chimney_heat_mesh == null:
		_chimney_heat_mesh = PlaneMesh.new()
		_chimney_heat_mesh.size = Vector2(1.4, 1.4)
		var hmat := ShaderMaterial.new()
		hmat.shader = HeatShock
		hmat.render_priority = 17
		hmat.set_shader_parameter("distort_mode", 1)
		hmat.set_shader_parameter("progress", 0.5)
		hmat.set_shader_parameter("strength", 0.009)
		hmat.set_shader_parameter("tint", Color("#ffdca8"))
		_chimney_heat_mesh.material = hmat
	var haze := MeshInstance3D.new()
	haze.name = "HeatHaze"
	haze.mesh = _chimney_heat_mesh
	haze.position = at + Vector3(0.0, 0.55, 0.0)
	haze.rotation = Vector3(0.72, 0.78, 0.0)
	haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(haze)


static func prewarm_paths_for(factions: Array = [0, 1, 2]) -> Array[String]:
	var paths: Array[String] = []
	var seen := {}
	for f_v in factions:
		var f := clampi(int(f_v), 0, 2)
		for prefix: String in ["yard", "generator", "refinery", "barracks", "factory", "turret_base", "turret_head"]:
			var p := "res://assets/models/%s_%d.glb" % [prefix, f]
			if not seen.has(p) and ResourceLoader.exists(p):
				seen[p] = true
				paths.append(p)
		var hp := "res://assets/models/harvester_%d.glb" % f
		if not seen.has(hp) and ResourceLoader.exists(hp):
			seen[hp] = true
			paths.append(hp)
	return paths


static func prewarm_one(path: String) -> void:
	if path.ends_with("harvester_0.glb"):
		if not _harvester_cache.has(0): _harvester_cache[0] = load(path)
	elif path.ends_with("harvester_1.glb"):
		if not _harvester_cache.has(1): _harvester_cache[1] = load(path)
	elif path.ends_with("harvester_2.glb"):
		if not _harvester_cache.has(2): _harvester_cache[2] = load(path)
	elif not _glb_cache.has(path):
		_glb_cache[path] = load(path)


static func prewarm_glbs(factions: Array = [0, 1, 2]) -> void:
	for p: String in prewarm_paths_for(factions):
		prewarm_one(p)


static func _load_glb(path: String, src_faction: int = 1, color_slot: int = -1) -> Node3D:
	if not _glb_cache.has(path):
		_glb_cache[path] = load(path)
	var scene: PackedScene = _glb_cache[path] as PackedScene
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	_polish_glb(inst, src_faction, color_slot)
	return inst

# Palette of art_src/brief.md, section 2.
const STEEL := Color("#3c4a4e")
const RUBBER := Color("#2a2f31")
const ALLOY := Color("#8a9994")
const SLATE := Color("#4e5b58")
const CEMENT := Color("#aba494")
const CHALK := Color("#dfd6be")
const WINDOW := Color("#1d3a47")
const BRONZE := Color("#c48a42")
const CAUTION := Color("#f0b035")
const MINT := Color("#2f82ff")
const SEA := Color("#13377a")
const FOAM := Color("#7ec4ff")
const OXIDE := Color("#ad4b24")
const SAFFRON := Color("#eb9338")
const RATION := Color("#d4bc8c")
const CELL_LIGHT := Color("#b8f752")
const GLOW_CYAN := Color("#38b2ff")
const GLOW_AMBER := Color("#ffaa33")
# Shared glow scale: vivid bloom under ACES tonemapping.
const GLOW_ENERGY := 2.2


static func _mesh(shape:String,color:Color,luminous:bool=false)->PrimitiveMesh:
	var color_key:=color.to_html(false)+("+" if luminous else "")
	var key:=shape+color_key
	if _meshes.has(key):
		return _meshes[key]
	if not _materials.has(color_key):
		var m:=StandardMaterial3D.new()
		m.albedo_color=color
		m.roughness=0.62
		if luminous:
			# The lamp shows its emission, not the sunlit paint underneath.
			m.albedo_color=color.darkened(0.7)
			m.emission_enabled=true
			m.emission=color
			m.emission_energy_multiplier=GLOW_ENERGY
		else:
			m.metallic_specular=0.58
			if not _is_web:
				m.rim_enabled=true
				m.rim=0.20
				m.rim_tint=0.40
		if not luminous and color in [CEMENT,CHALK,SLATE]:
			_materials[color_key]=Weather.mineral(color)
		else:
			_materials[color_key]=m
	var piece:PrimitiveMesh
	match shape:
		"tube","bevel","foot","pin":
			var tube:=CylinderMesh.new()
			tube.radial_segments=6 if shape=="pin" else (8 if shape=="foot" else 12)
			tube.rings=0
			tube.bottom_radius=0.5
			tube.top_radius=0.32 if shape=="bevel" else 0.5
			tube.height=1.0
			piece=tube
		"wedge":
			var wedge:=PrismMesh.new()
			wedge.size=Vector3.ONE
			wedge.left_to_right=0.20
			piece=wedge
		_:
			var box:=BoxMesh.new()
			box.size=Vector3.ONE
			piece=box
	piece.material=_materials[color_key]
	_meshes[key]=piece
	return piece


static func _part(parent:Node3D,shape:String,p:Vector3,s:Vector3,c:Color,rot:Vector3=Vector3.ZERO,lit:bool=false)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=_mesh(shape,c,lit)
	node.transform=Transform3D(Basis.from_euler(rot)*Basis.from_scale(s),p)
	parent.add_child(node)
	return node


static func _box(parent:Node3D,x:float,y:float,z:float,w:float,h:float,d:float,c:Color)->MeshInstance3D:
	return _part(parent,"box",Vector3(x,y,z),Vector3(w,h,d),c)


static func _round(parent:Node3D,x:float,y:float,z:float,w:float,h:float,c:Color,shape:String="tube")->MeshInstance3D:
	return _part(parent,shape,Vector3(x,y,z),Vector3(w,h,w),c)


static func _beam(parent:Node3D,a:Vector3,b:Vector3,w:float,d:float,c:Color,shape:String="box")->MeshInstance3D:
	var dy:=(b-a).normalized()
	var dx:=Vector3.UP.cross(dy)
	if dx.length_squared()<0.0001:
		dx=Vector3.RIGHT
	dx=dx.normalized()
	var m:=MeshInstance3D.new()
	m.mesh=_mesh(shape,c)
	m.transform=Transform3D(Basis(dx,dy,dx.cross(dy))*Basis.from_scale(Vector3(w,a.distance_to(b),d)),(a+b)*0.5)
	parent.add_child(m)
	return m


static func _group(parent:Node3D,title:String,p:Vector3)->Node3D:
	var n:=Node3D.new()
	n.name=title
	n.position=p
	parent.add_child(n)
	return n


static func building(kind:String,faction:int,size:Vector2i,color_slot:int=-1)->Node3D:
	var root:=Node3D.new()
	root.name=kind.capitalize()
	var f:=clampi(faction, 0, 2)
	var cslot:int=f if color_slot<0 else clampi(color_slot,0,2)
	var order:=cslot==1
	var rkn:=f==2 or cslot==2
	var canonical:=Vector2i(2,2)
	match kind:
		"yard":
			canonical=Vector2i(3,3)
			var glb:=_load_glb("res://assets/models/yard_%d.glb" % f, f, cslot)
			if glb!=null: root.add_child(glb)
			else: _yard(root,order)
		"generator":
			var glb:=_load_glb("res://assets/models/generator_%d.glb" % f, f, cslot)
			if glb!=null: root.add_child(glb)
			else: _generator(root,order)
			if not rkn:
				_add_chimney_smoke(root, Vector3(0.77, 2.55, -1.08) if order else Vector3(-1.17, 2.45, -1.25), Color(0.74, 0.68, 0.60, 0.30) if order else Color(0.68, 0.66, 0.64, 0.28))
		"refinery":
			canonical=Vector2i(3,2)
			var glb:=_load_glb("res://assets/models/refinery_%d.glb" % f, f, cslot)
			if glb!=null: root.add_child(glb)
			else: _refinery(root,order)
			if not rkn:
				_add_chimney_smoke(root, Vector3(1.91, 2.00, -0.85) if order else Vector3(1.97, 2.28, -0.87), Color(0.74, 0.68, 0.60, 0.30) if order else Color(0.68, 0.66, 0.64, 0.28))
		"barracks":
			var glb:=_load_glb("res://assets/models/barracks_%d.glb" % f, f, cslot)
			if glb!=null: root.add_child(glb)
			else: _barracks(root,order)
		"factory":
			canonical=Vector2i(3,3)
			var glb:=_load_glb("res://assets/models/factory_%d.glb" % f, f, cslot)
			if glb!=null: root.add_child(glb)
			else: _factory(root,order)
			if not rkn:
				_add_chimney_smoke(root, Vector3(-1.55, 3.45, -1.73) if order else Vector3(-1.35, 2.55, -1.10), Color(0.74, 0.68, 0.60, 0.30) if order else Color(0.68, 0.66, 0.64, 0.28))
		"turret":
			canonical=Vector2i.ONE
			var base_glb:=_load_glb("res://assets/models/turret_base_%d.glb" % f, f, cslot)
			var head_glb:=_load_glb("res://assets/models/turret_head_%d.glb" % f, f, cslot)
			if base_glb!=null and head_glb!=null:
				root.add_child(base_glb)
				var head:=_group(root,"Head",Vector3(0,0.79,0))
				head.add_child(head_glb)
				var barrel:=_group(head,"Barrel",Vector3(0,0.25,0.13))
				if rkn:
					_beam(barrel,Vector3(-0.16,0,0),Vector3(-0.16,0.04,0.82),0.14,0.14,Color("#343c52"),"pin")
					_beam(barrel,Vector3(0.16,0,0),Vector3(0.16,0.04,0.82),0.14,0.14,Color("#343c52"),"pin")
					_part(barrel,"box",Vector3(0.0,0.04,0.44),Vector3(0.10,0.09,0.72),Color("#ff1a58"),Vector3.ZERO,true)
				elif order:
					for x:float in [-0.28,0.28]:
						_beam(barrel,Vector3(x,0,0),Vector3(x,0.05,0.76),0.20,0.20,STEEL,"pin")
						_beam(barrel,Vector3(x,0.04,0.59),Vector3(x,0.05,0.79),0.24,0.24,ALLOY,"pin")
				else:
					_beam(barrel,Vector3(-0.13,0,0),Vector3(-0.13,0.07,0.80),0.16,0.16,STEEL,"pin")
					_box(barrel,-0.13,0.047,0.45,0.25,0.20,0.36,CHALK)
				var bcol := Color("#ff1a58") if rkn else (GLOW_AMBER if order else GLOW_CYAN)
				var beacon:=_part(root,"tube",Vector3(-0.49,0.82,0.32),Vector3(0.18,0.18,0.18),bcol,Vector3.ZERO,true)
				beacon.name="Beacon"
			else:
				if base_glb!=null: base_glb.free()
				if head_glb!=null: head_glb.free()
				_turret(root,order)
		"wall":
			canonical=Vector2i.ONE
			var base_col: Color = Color("#343c52") if rkn else CEMENT
			var body_col: Color = Color("#4e5973") if rkn else (RATION if order else SLATE)
			var top_col: Color = Color("#ff1a58") if rkn else CAUTION
			var body_w: float = 0.48 if rkn else 0.56
			var top_w: float = 0.22 if rkn else 0.34
			var body_h: float = 0.56 if rkn else 0.52
			var body_y: float = 0.54 if rkn else 0.52
			var top_y: float = 0.86 if rkn else 0.84

			var solo := Node3D.new()
			solo.name = "Solo"
			_box(solo, 0.0, 0.14, 0.0, 1.86, 0.28, 1.05, base_col)
			_box(solo, 0.0, body_y, 0.0, 1.78, body_h, body_w, body_col)
			if rkn:
				_part(solo, "box", Vector3(0.0, top_y, 0.0), Vector3(1.80, 0.14, top_w), top_col, Vector3.ZERO, true)
			else:
				_box(solo, 0.0, top_y, 0.0, 1.80, 0.14, top_w, top_col)
			for sx: float in [-0.62, 0.62]:
				_box(solo, sx, 0.48, 0.0, 0.18, 0.72, 0.72, STEEL)
			root.add_child(solo)

			var hub := Node3D.new()
			hub.name = "Hub"
			hub.visible = false
			_box(hub, 0.0, 0.143, 0.0, 1.06, 0.286, 1.06, base_col)
			_box(hub, 0.0, body_y + 0.004, 0.0, body_w + 0.06, body_h + 0.012, body_w + 0.06, body_col)
			if rkn:
				_part(hub, "box", Vector3(0.0, top_y + 0.005, 0.0), Vector3(top_w + 0.08, 0.148, top_w + 0.08), top_col, Vector3.ZERO, true)
			else:
				_box(hub, 0.0, top_y + 0.005, 0.0, top_w + 0.08, 0.148, top_w + 0.08, top_col)
			_box(hub, 0.0, 0.48, 0.0, 0.76, 0.74, 0.76, STEEL)
			root.add_child(hub)

			for ns_spec: Array in [["ArmN", -1.0], ["ArmS", 1.0]]:
				var arm_ns := Node3D.new()
				arm_ns.name = str(ns_spec[0])
				arm_ns.visible = false
				var zs: float = float(ns_spec[1])
				_box(arm_ns, 0.0, 0.14, zs * 0.50, 1.05, 0.28, 1.00, base_col)
				_box(arm_ns, 0.0, body_y, zs * 0.50, body_w, body_h, 1.00, body_col)
				if rkn:
					_part(arm_ns, "box", Vector3(0.0, top_y, zs * 0.50), Vector3(top_w, 0.14, 1.00), top_col, Vector3.ZERO, true)
				else:
					_box(arm_ns, 0.0, top_y, zs * 0.50, top_w, 0.14, 1.00, top_col)
				_box(arm_ns, 0.0, 0.48, zs * 0.58, 0.72, 0.72, 0.18, STEEL)
				root.add_child(arm_ns)

			for ew_spec: Array in [["ArmW", -1.0], ["ArmE", 1.0]]:
				var arm_ew := Node3D.new()
				arm_ew.name = str(ew_spec[0])
				arm_ew.visible = false
				var xs: float = float(ew_spec[1])
				_box(arm_ew, xs * 0.50, 0.14, 0.0, 1.00, 0.28, 1.05, base_col)
				_box(arm_ew, xs * 0.50, body_y, 0.0, 1.00, body_h, body_w, body_col)
				if rkn:
					_part(arm_ew, "box", Vector3(xs * 0.50, top_y, 0.0), Vector3(1.00, 0.14, top_w), top_col, Vector3.ZERO, true)
				else:
					_box(arm_ew, xs * 0.50, top_y, 0.0, 1.00, 0.14, top_w, top_col)
				_box(arm_ew, xs * 0.58, 0.48, 0.0, 0.18, 0.72, 0.72, STEEL)
				root.add_child(arm_ew)
		"mine":
			canonical=Vector2i.ONE
			_round(root, 0.0, 0.06, 0.0, 0.66, 0.10, STEEL, "tube")
			_round(root, 0.0, 0.13, 0.0, 0.24, 0.05, CAUTION, "tube")
		"jammer":
			canonical=Vector2i(2,2)
			_jammer(root)
		"sound_stage":
			canonical=Vector2i(2,2)
			_sound_stage(root)
		"metro_feeder":
			canonical=Vector2i(2,2)
			_metro_feeder(root)
		"proxy_core":
			canonical=Vector2i(3,3)
			_proxy_core(root)
		"gost_breaker":
			canonical=Vector2i(3,3)
			_gost_breaker(root)
		_:
			canonical=size
			_foundation(root,size.x*2.0-0.18,size.y*2.0-0.18,order)
	root.scale=Vector3(float(size.x)/maxi(1,canonical.x),1.0,float(size.y)/maxi(1,canonical.y))
	return root


static func _jammer(n:Node3D)->void:
	_foundation(n, 3.84, 3.84, true)
	# Hazard corner bollards + sandbag checkpoint walls along two edges + safety cones
	for sx: float in [-1.58, 1.58]:
		for sz: float in [-1.58, 1.58]:
			_box(n, sx, 0.44, sz, 0.22, 0.36, 0.22, CAUTION)
	_box(n, 0.0, 0.42, -1.66, 2.72, 0.34, 0.34, RATION)
	_box(n, 1.66, 0.42, 0.0, 0.34, 0.34, 2.72, RATION)
	for cpos: Vector3 in [Vector3(-1.62, 0.38, 1.56), Vector3(1.62, 0.38, 1.56), Vector3(-1.62, 0.38, -1.62), Vector3(1.62, 0.38, -1.62)]:
		_part(n, "bevel", cpos, Vector3(0.28, 0.36, 0.28), SAFFRON)
	# Order RЭБ signal-jammer utility van, diesel generator + exhaust & red fuel barrel
	_box(n, 0.0, 0.86, 0.15, 1.72, 1.16, 2.65, Color("#ebe7dc"))
	_box(n, 0.0, 0.82, 0.15, 1.78, 0.26, 2.70, SAFFRON)
	_box(n, 0.0, 0.96, 1.49, 1.24, 0.44, 0.06, WINDOW)
	_box(n, -1.15, 0.62, -0.35, 0.56, 0.72, 1.32, OXIDE)
	_round(n, -1.24, 1.14, -0.78, 0.10, 0.42, STEEL)
	_round(n, 1.14, 0.62, -1.02, 0.52, 0.68, OXIDE)
	_vent(n, Vector3(0.0, 1.48, 0.45), 1.10, 0.85)
	# Steel lattice mast + rotating directional jammer array + glowing red beacon + pulsing wave ring
	for lx: float in [-0.36, 0.36]:
		for lz: float in [-0.36, 0.36]:
			_beam(n, Vector3(lx, 1.42, -0.35 + lz), Vector3(lx * 0.35, 2.95, -0.35 + lz * 0.35), 0.10, 0.10, STEEL)
	_round(n, 0.0, 2.95, -0.35, 0.68, 0.20, OXIDE)
	var head := _group(n, "Head", Vector3(0.0, 3.12, -0.35))
	_box(head, 0.0, 0.0, 0.0, 1.55, 0.18, 0.24, STEEL)
	_part(head, "box", Vector3(0.0, 0.16, 0.18), Vector3(1.74, 0.09, 0.09), Color("#ff5a36"), Vector3.ZERO, true)
	_round(head, -0.80, 0.02, 0.08, 0.60, 0.15, CHALK)
	_round(head, 0.80, 0.02, -0.08, 0.60, 0.15, CHALK)
	var beacon := _part(n, "tube", Vector3(0.0, 3.55, -0.35), Vector3(0.30, 0.32, 0.30), Color("#ff3828"), Vector3.ZERO, true)
	beacon.name = "Beacon"
	var jw_mesh := TorusMesh.new()
	jw_mesh.outer_radius = 1.0
	jw_mesh.inner_radius = 0.89
	jw_mesh.rings = 32
	jw_mesh.ring_segments = 6
	var jw_mat := StandardMaterial3D.new()
	jw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	jw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	jw_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	jw_mat.albedo_color = Color(1.0, 0.28, 0.16, 0.72)
	jw_mesh.material = jw_mat
	var jw := MeshInstance3D.new()
	jw.name = "JammerWave"
	jw.mesh = jw_mesh
	jw.position = Vector3(0.0, 3.20, -0.35)
	jw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(jw)


static func _metro_feeder(n:Node3D)->void:
	_foundation(n, 3.84, 3.84, true)
	# Underground Metro 825V High-Voltage Traction Feeder Substation (no van, no radio dish)
	for sx: float in [-1.62, 1.62]:
		for sz: float in [-1.62, 1.62]:
			_box(n, sx, 0.44, sz, 0.22, 0.40, 0.22, CAUTION)
	_box(n, 0.0, 0.30, 1.68, 3.05, 0.08, 0.14, CAUTION)
	_box(n, -1.68, 0.30, 0.0, 0.14, 0.08, 3.05, CAUTION)
	# Heavy oil-cooled traction transformer tank + bolted lid + cooling radiator fins + conservator drum
	_box(n, -0.42, 0.94, -0.05, 1.68, 1.32, 1.85, STEEL)
	_box(n, -0.42, 1.64, -0.05, 1.78, 0.14, 1.94, SLATE)
	_box(n, -0.42, 1.38, -0.05, 1.72, 0.16, 1.89, SAFFRON)
	_box(n, -0.42, 0.50, -0.05, 1.72, 0.12, 1.89, Color("#b83a2c"))
	for fi in 5:
		var fz: float = -0.68 + float(fi) * 0.34
		_box(n, -1.32, 0.96, fz - 0.05, 0.22, 1.06, 0.12, ALLOY)
		_box(n, -0.42 + float(fi - 2) * 0.34, 0.96, -1.04, 0.12, 1.06, 0.20, ALLOY)
	_part(n, "tube", Vector3(-0.92, 1.92, -0.05), Vector3(0.42, 1.35, 0.42), Color("#3d4a56"), Vector3(PI * 0.5, 0.0, 0.0))
	# 3 ribbed porcelain high-voltage bushings & copper terminal caps on transformer top
	var bx_list := [-0.72, -0.34, 0.04]
	for bi in 3:
		var bx: float = bx_list[bi]
		_round(n, bx, 1.78, -0.18, 0.24, 0.18, RUBBER)
		_round(n, bx, 2.02, -0.18, 0.20, 0.36, Color("#8d4a36"), "bevel")
		_round(n, bx, 1.98, -0.18, 0.23, 0.08, CHALK)
		_round(n, bx, 2.12, -0.18, 0.21, 0.08, CHALK)
		_round(n, bx, 2.26, -0.18, 0.16, 0.14, Color("#d68342"))
	# Armored 825V switchgear & circuit-breaker cabinet with glowing indicators
	_box(n, 1.05, 1.24, 0.05, 1.18, 1.96, 2.18, Color("#263038"))
	_box(n, 1.05, 2.26, 0.05, 1.24, 0.14, 2.26, SLATE)
	_box(n, 1.05, 1.32, 1.16, 0.96, 1.18, 0.08, RUBBER)
	_part(n, "box", Vector3(0.84, 1.62, 1.21), Vector3(0.32, 0.16, 0.05), GLOW_AMBER, Vector3.ZERO, true)
	_part(n, "box", Vector3(1.24, 1.62, 1.21), Vector3(0.30, 0.16, 0.05), Color("#58ffa8"), Vector3.ZERO, true)
	_part(n, "box", Vector3(1.05, 1.28, 1.21), Vector3(0.68, 0.10, 0.05), Color("#ff4638"), Vector3.ZERO, true)
	_box(n, 1.05, 0.56, 1.18, 0.98, 0.16, 0.06, CAUTION)
	# Heavy copper busbars + armored floor cable conduits
	for ci in 3:
		var bx: float = bx_list[ci]
		var bsz: float = -0.45 + float(ci) * 0.45
		_round(n, 0.72, 2.38, bsz, 0.16, 0.22, Color("#8d4a36"), "bevel")
		_beam(n, Vector3(bx, 2.28, -0.18), Vector3(0.72, 2.46, bsz), 0.08, 0.06, Color("#d68342"))
	for kz: float in [-0.60, 0.0, 0.60]:
		_beam(n, Vector3(1.25, 0.80, kz), Vector3(1.56, 0.22, kz), 0.16, 0.16, RUBBER, "tube")
		_round(n, 1.56, 0.26, kz, 0.26, 0.14, CAUTION)
	var beacon := _part(n, "tube", Vector3(1.05, 2.48, 0.05), Vector3(0.30, 0.30, 0.30), Color("#ff4828"), Vector3.ZERO, true)
	beacon.name = "Beacon"
	var fw_mesh := TorusMesh.new()
	fw_mesh.outer_radius = 0.85
	fw_mesh.inner_radius = 0.77
	fw_mesh.rings = 32
	fw_mesh.ring_segments = 6
	var fw_mat := StandardMaterial3D.new()
	fw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fw_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fw_mat.albedo_color = Color(1.0, 0.56, 0.18, 0.62)
	fw_mesh.material = fw_mat
	var fw := MeshInstance3D.new()
	fw.name = "JammerWave"
	fw.mesh = fw_mesh
	fw.position = Vector3(-0.36, 2.25, -0.05)
	fw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(fw)


static func _proxy_core(n:Node3D)->void:
	var core_glb := _load_glb("res://assets/models/d6_proxy_core.glb", 1, 1)
	if core_glb != null:
		n.add_child(core_glb)
	else:
		_foundation(n, 5.8, 5.8, true)
		_box(n, 0.0, 2.4, 0.0, 2.2, 4.4, 2.2, Color("#4effb8"))


static func _gost_breaker(n:Node3D)->void:
	var brk_glb := _load_glb("res://assets/models/gost_analog_breaker.glb", 1, 1)
	if brk_glb != null:
		n.add_child(brk_glb)
	else:
		_foundation(n, 5.8, 5.8, true)
		_box(n, 0.0, 2.4, 0.0, 2.4, 4.0, 2.4, Color("#80ff6e"))
	var beacon := _part(n, "tube", Vector3(0.0, 5.45, 0.0), Vector3(0.28, 0.28, 0.28), Color("#ff3828"), Vector3.ZERO, true)
	beacon.name = "Beacon"
	var cw_mesh := TorusMesh.new()
	cw_mesh.outer_radius = 1.0
	cw_mesh.inner_radius = 0.89
	cw_mesh.rings = 32
	cw_mesh.ring_segments = 6
	var cw_mat := StandardMaterial3D.new()
	cw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cw_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cw_mat.albedo_color = Color(0.28, 1.0, 0.56, 0.52)
	cw_mesh.material = cw_mat
	var cw := MeshInstance3D.new()
	cw.name = "JammerWave"
	cw.mesh = cw_mesh
	cw.position = Vector3(0.0, 3.45, 0.0)
	cw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(cw)

static func _foundation(root:Node3D,w:float,d:float,order:bool)->void:
	_box(root,0,0.10,0,w,0.20,d,CEMENT if order else SLATE)
	_box(root,0,0.23,0,w-0.14,0.08,d-0.14,RATION if order else ALLOY)


static func _vent(parent:Node3D,p:Vector3,w:float,d:float)->void:
	_box(parent,p.x,p.y,p.z,w,0.09,d,STEEL)
	for i in 4:
		_box(parent,p.x,p.y+0.065,p.z+(-0.36+i*0.24)*d,w*0.82,0.064,d*0.095,ALLOY)


static func _yard(n:Node3D,order:bool)->void:
	_foundation(n,5.75,5.65,order)
	var shell:=OXIDE if order else SEA
	var stripe:=SAFFRON if order else MINT
	var top:=RATION if order else FOAM
	# Precast dispatch office and its glazed service window.
	_box(n,0.70,0.90,-1.47,3.38,1.22,1.72,CEMENT if order else shell)
	_box(n,0.66,1.42,-1.47,3.43,0.13,1.77,shell)
	_box(n,0.62,1.59,-1.47,3.52,0.20,1.88,top)
	_box(n,0.40,1.03,-0.595,1.62,0.46,0.055,WINDOW)
	_box(n,1.70,0.77,-0.56,0.69,0.92,0.10,STEEL)
	for x:float in [-0.38,0.39,1.18]:
		_box(n,x,1.02,-0.54,0.056,0.48,0.075,top)
	_vent(n,Vector3(1.40,1.73,-1.51),1.20,0.72)
	if order:
		for x:float in [-0.94,2.32]:
			_box(n,x,0.94,-1.46,0.32,1.44,1.94,RATION)
		var foot:=Vector3(-1.68,0.37,0.58)
		for side:int in [-1,1]:
			_beam(n,foot+Vector3(side*0.68,0,0),foot+Vector3(side*0.28,2.64,-0.06),0.38,0.64,CEMENT)
		_box(n,-1.68,2.98,0.52,1.04,0.35,0.76,OXIDE)
	else:
		_box(n,-1.72,0.39,0.56,1.58,0.26,1.73,STEEL)
		for side:int in [-1,1]:
			for sign_:int in [-1,1]:
				_beam(n,Vector3(-1.73+side*0.61,0.51,0.55+sign_*0.61),Vector3(-1.69+side*0.30,2.96,0.53+sign_*0.29),0.16,0.16,MINT)
			_beam(n,Vector3(-1.73+side*0.55,0.69,1.10),Vector3(-1.69-side*0.32,2.67,0.86),0.10,0.10,CHALK)
	var pivot:=Vector3(-1.68,3.13,0.53)
	var end:=Vector3(1.98,3.56,1.14)
	var back:=Vector3(-2.51,3.05,0.38)
	_beam(n,back,end,0.35,0.25,stripe)
	_box(n,back.x,back.y-0.13,back.z,0.61,0.58,0.63,STEEL)
	_beam(n,pivot+Vector3.UP*0.95,end,0.075,0.075,STEEL)
	_beam(n,pivot+Vector3.UP*0.95,back,0.10,0.10,STEEL)
	_beam(n,pivot,pivot+Vector3.UP*0.98,0.14,0.14,stripe)
	_beam(n,end,end-Vector3.UP*1.52,0.054,0.054,STEEL)
	_box(n,end.x,1.94,end.z,0.25,0.21,0.23,CAUTION)
	_box(n,end.x-0.08,1.82,end.z,0.22,0.074,0.10,STEEL)
	for i in 3:
		_box(n,0.35,0.39+i*0.19,1.64,1.48-i*0.12,0.14,0.76,CEMENT if order else ALLOY)
	_box(n,-1.79,0.54,-1.53,1.10,0.51,1.12,shell)
	_box(n,-1.79,0.83,-1.53,1.15,0.105,1.15,stripe)


static func _generator(n:Node3D,order:bool)->void:
	_foundation(n,3.76,3.76,order)
	if order:
		_box(n,0,0.61,-0.03,3.21,0.65,2.78,CEMENT)
		for x:float in [-0.71,0.71]:
			_beam(n,Vector3(x,1.19,-1.0),Vector3(x,1.19,1.04),0.97,0.97,OXIDE,"tube")
			for z:float in [-0.73,0.1,0.81]:
				_beam(n,Vector3(x,1.19,z-0.065),Vector3(x,1.19,z+0.065),1.03,1.03,SAFFRON,"tube")
		_box(n,0,1.03,-1.15,2.94,1.41,0.45,RATION)
		_round(n,0.77,1.99,-1.08,0.40,1.29,STEEL)
		_round(n,0.77,2.54,-1.08,0.49,0.14,OXIDE)
	else:
		_box(n,-0.33,0.53,0.03,2.45,0.46,2.93,STEEL)
		_beam(n,Vector3(-0.31,1.12,-1.07),Vector3(-0.31,1.12,0.96),1.43,1.43,SEA,"tube")
		for z:float in [-0.86,-0.48,-0.10,0.28,0.66]:
			_beam(n,Vector3(-0.31,1.12,z-0.055),Vector3(-0.31,1.12,z+0.055),1.53,1.53,BRONZE,"tube")
		_beam(n,Vector3(-0.31,1.12,0.94),Vector3(-0.31,1.12,1.15),1.25,1.25,MINT,"tube")
		_beam(n,Vector3(-0.31,1.12,1.15),Vector3(-0.31,1.12,1.22),0.74,0.74,STEEL,"tube")
		_box(n,1.23,0.78,0.23,0.62,0.97,2.16,MINT)
		_vent(n,Vector3(1.23,1.30,0.25),0.57,1.45)
		_round(n,-1.17,1.39,-1.25,0.32,2.23,STEEL)
		_round(n,-1.17,2.43,-1.25,0.42,0.18,FOAM)
	# Bus bar and porcelain insulators give the power plant a distinct outline.
	_box(n,-0.10,1.71,-1.07,1.67,0.12,0.30,STEEL)
	if not order:
		_box(n,-0.61,1.12,-1.08,0.13,1.11,0.19,ALLOY)
		_box(n,0.38,1.12,-1.08,0.13,1.11,0.19,ALLOY)
	for j in 3:
		var x:float=-0.67+j*0.55
		_round(n,x,1.91,-1.08,0.15,0.48,BRONZE,"pin")
		_round(n,x,1.96,-1.08,0.25,0.12,CHALK)
		_round(n,x,2.11,-1.08,0.23,0.105,CHALK)
	_beam(n,Vector3(-0.71,2.16,-1.08),Vector3(0.55,2.16,-1.08),0.075,0.075,BRONZE)


static func _refinery(n:Node3D,order:bool)->void:
	_foundation(n,5.75,3.75,order)
	var shell:=OXIDE if order else SEA
	var stripe:=SAFFRON if order else MINT
	var tank_x:=-1.52
	_round(n,tank_x,0.50,-0.41,1.66,0.46,STEEL,"foot")
	_round(n,tank_x,1.33,-0.41,1.42,1.44,CEMENT if order else CHALK)
	for y:float in [0.72,1.44,2.03]:
		_round(n,tank_x,y,-0.41,1.49,0.13,shell)
	_round(n,tank_x,2.22,-0.41,1.47,0.36,stripe,"bevel")
	_round(n,tank_x,2.43,-0.41,0.45,0.11,ALLOY)
	_box(n,0.58,0.79,-0.88,2.35,1.0,1.27,CEMENT if order else shell)
	_box(n,0.58,1.34,-0.88,2.47,0.16,1.34,RATION if order else FOAM)
	_vent(n,Vector3(0.68,1.45,-1.06),1.37,0.56)
	if order:
		_round(n,1.91,1.02,-0.85,1.19,1.39,OXIDE)
		_round(n,1.91,1.63,-0.85,1.23,0.19,SAFFRON)
		_round(n,1.91,1.82,-0.85,1.16,0.29,RATION,"bevel")
	else:
		_round(n,1.97,1.26,-0.87,0.71,1.94,MINT)
		for y:float in [0.70,1.60,2.18]:
			_round(n,1.97,y,-0.87,0.80,0.10,STEEL)
		_beam(n,Vector3(1.97,2.27,-0.87),Vector3(0.73,2.27,-0.87),0.12,0.12,BRONZE,"tube")
		_beam(n,Vector3(0.73,2.30,-0.87),Vector3(0.73,1.43,-0.87),0.12,0.12,BRONZE,"tube")
	# Front unloading lane stays open along the entire long edge.
	_box(n,0.15,0.32,1.09,4.87,0.09,1.31,STEEL)
	for i in 9:
		_box(n,-1.88+i*0.50,0.395,1.09,0.18,0.074,0.83,ALLOY)
	for x:float in [-2.32,2.51]:
		_box(n,x,0.48,1.10,0.15,0.40,1.28,stripe)
		_box(n,x,0.72,1.57,0.21,0.11,0.26,CAUTION)
	_beam(n,Vector3(-0.49,0.62,0.39),Vector3(0.14,1.31,-0.39),0.65,0.19,STEEL)
	for x:float in [-0.73,-0.26]:
		_beam(n,Vector3(x,0.74,0.42),Vector3(x+0.63,1.43,-0.37),0.082,0.09,stripe)


static func _barracks(n:Node3D,order:bool)->void:
	_foundation(n,3.75,3.75,order)
	if order:
		_box(n,0,1.02,-0.32,2.93,1.53,2.55,CEMENT)
		_box(n,0,1.68,-0.32,3.09,0.19,2.73,OXIDE)
		_box(n,0,1.85,-0.32,2.89,0.17,2.55,RATION)
		for x:float in [-1.25,1.25]:
			_box(n,x,1.01,0.23,0.39,1.46,2.65,RATION)
			_box(n,x,1.72,0.32,0.44,0.15,2.52,SAFFRON)
		_box(n,0,1.01,1.01,1.21,1.03,0.11,STEEL)
		_box(n,0,1.61,1.22,1.64,0.22,0.73,OXIDE)
		_vent(n,Vector3(-0.56,1.98,-0.76),0.78,1.03)
		_box(n,0.64,1.98,0.25,0.85,0.09,0.85,SLATE)
		_part(n,"wedge",Vector3(0.64,2.13,0.25),Vector3(0.78,0.22,0.78),RATION)
	else:
		for x:float in [-0.81,0.68]:
			_box(n,x,0.90,-0.22,1.35,1.19,2.53,SEA)
			_box(n,x,1.47,-0.22,1.44,0.18,2.62,MINT)
			_part(n,"wedge",Vector3(x,1.67,-0.22),Vector3(1.37,0.31,2.48),FOAM)
			_box(n,x,1.03,1.08,0.73,0.42,0.064,WINDOW)
		_box(n,-0.11,0.73,1.10,0.73,0.87,0.35,STEEL)
		_box(n,-0.08,1.29,1.21,1.46,0.14,0.72,FOAM)
		for x:float in [-0.68,0.57]:
			_box(n,x,0.74,1.43,0.075,0.97,0.075,MINT)
		_beam(n,Vector3(-1.32,1.49,-0.96),Vector3(-1.32,2.26,-0.96),0.060,0.060,STEEL)
		_beam(n,Vector3(-1.57,2.12,-0.96),Vector3(-1.07,2.12,-0.96),0.05,0.05,STEEL)
		for side:int in [-1,1]:
			_box(n,side*1.52,0.76,0.08,0.10,0.36,1.07,WINDOW)
			_box(n,side*1.56,0.96,0.08,0.11,0.07,1.11,MINT)
	_box(n,0,0.33,1.53,1.28,0.12,0.46,ALLOY)
	_box(n,0,0.45,1.35,1.23,0.12,0.38,CHALK)


static func _factory(n:Node3D,order:bool)->void:
	_foundation(n,5.74,5.74,order)
	_box(n,0,1.19,-0.31,4.78,1.84,3.75,CEMENT if order else SEA)
	var shell:=OXIDE if order else MINT
	var roof:=RATION if order else ALLOY
	# Vehicle-sized shutter faces the deployment apron.
	_box(n,0,1.09,1.59,2.96,1.57,0.14,STEEL)
	for i in 5:
		_box(n,0,0.50+i*0.27,1.685,2.70,0.12,0.07,SLATE)
	for x:float in [-1.93,1.93]:
		_box(n,x,1.21,1.20,0.62,1.88,1.16,RATION if order else ALLOY)
		_box(n,x,1.92,1.81,0.38,0.16,0.075,CAUTION)
		_box(n,x,0.37,2.18,0.28,0.20,0.79,shell)
	_box(n,0,2.12,-0.22,4.96,0.16,4.02,roof)
	if order:
		for x:float in [-2.05,2.05]:
			_box(n,x,2.32,-0.27,0.70,0.32,3.98,OXIDE)
			_box(n,x,2.53,-0.27,0.74,0.13,4.0,SAFFRON)
		_box(n,0,2.40,-0.29,2.81,0.38,2.75,SLATE)
		_vent(n,Vector3(0,2.65,-0.29),2.33,1.94)
		_round(n,-1.55,2.85,-1.73,0.49,1.32,STEEL)
		_round(n,-1.55,3.43,-1.73,0.55,0.17,OXIDE)
	else:
		for j in 3:
			var z:float=-1.48+j*1.09
			_part(n,"wedge",Vector3(-0.38,2.43,z),Vector3(0.99,0.55,3.51),FOAM,Vector3(0,PI*0.5,0))
			_box(n,-0.38,2.36,z-0.42,3.46,0.25,0.11,WINDOW)
		for z:float in [-1.61,1.39]:
			_box(n,2.19,1.93,z,0.16,3.25,0.16,STEEL)
		_box(n,2.19,3.50,-0.11,0.24,0.24,3.27,MINT)
		_beam(n,Vector3(2.19,2.22,-1.59),Vector3(2.19,3.40,-0.46),0.09,0.09,ALLOY)
		_beam(n,Vector3(2.19,3.40,0.22),Vector3(2.19,2.22,1.39),0.09,0.09,ALLOY)
	for x:float in [-0.86,0.86]:
		_box(n,x,0.31,2.19,0.11,0.07,1.02,CHALK)


static func _turret(n:Node3D,order:bool)->void:
	var shell:=OXIDE if order else SEA
	var top:=SAFFRON if order else MINT
	_round(n,0,0.12,0,1.86,0.24,CEMENT if order else SLATE,"foot")
	_round(n,0,0.44,0,1.45,0.48,RATION if order else MINT,"bevel")
	_round(n,0,0.72,0,0.94,0.14,STEEL,"foot")
	var head:=_group(n,"Head",Vector3(0,0.79,0))
	_box(head,0,0.22,-0.12,1.06,0.42,0.90,shell)
	_part(head,"wedge",Vector3(0.04,0.46,-0.15),Vector3(0.86,0.20,0.67),top)
	var barrel:=_group(head,"Barrel",Vector3(0,0.25,0.13))
	if order:
		for x:float in [-0.28,0.28]:
			_beam(barrel,Vector3(x,0,0),Vector3(x,0.05,0.76),0.20,0.20,STEEL,"pin")
			_beam(barrel,Vector3(x,0.04,0.59),Vector3(x,0.05,0.79),0.24,0.24,ALLOY,"pin")
	else:
		_beam(barrel,Vector3(-0.13,0,0),Vector3(-0.13,0.07,0.80),0.16,0.16,STEEL,"pin")
		_box(barrel,-0.13,0.047,0.45,0.25,0.20,0.36,CHALK)
		_box(head,0.36,0.29,0.34,0.26,0.26,0.51,SLATE)
		_box(head,0.36,0.32,0.61,0.18,0.11,0.04,WINDOW)
	# Power lamp deliberately stays fixed to the control pedestal.
	_box(n,-0.49,0.68,0.32,0.23,0.14,0.23,STEEL)
	var beacon:=_part(n,"tube",Vector3(-0.49,0.82,0.32),Vector3(0.18,0.18,0.18),GLOW_AMBER if order else GLOW_CYAN,Vector3.ZERO,true)
	beacon.name="Beacon"


static func harvester(faction:int, color_slot:int=-1)->Node3D:
	var key := clampi(faction, 0, 2)
	var cslot := key if color_slot < 0 else clampi(color_slot, 0, 2)
	if not _harvester_cache.has(key):
		_harvester_cache[key] = load("res://assets/models/harvester_%d.glb" % key)
	var scene: PackedScene = _harvester_cache[key] as PackedScene
	if scene != null:
		var inst := scene.instantiate() as Node3D
		_polish_glb(inst, key, cslot)
		inst.name = "Harvester"
		return inst
	var n:=Node3D.new()
	n.name="Harvester"
	var order:=cslot==1
	var shell:=OXIDE if order else SEA
	var stripe:=SAFFRON if order else MINT
	var top:=RATION if order else FOAM
	for side:int in [-1,1]:
		for z:float in [-0.61,0,0.59]:
			var x:float=side*0.68
			_beam(n,Vector3(x-side*0.14,0.248,z),Vector3(x+side*0.09,0.248,z),0.49,0.49,RUBBER,"foot")
			_beam(n,Vector3(x+side*0.10,0.248,z),Vector3(x+side*0.125,0.248,z),0.30,0.30,ALLOY,"pin")
	_box(n,0,0.35,-0.01,1.31,0.28,1.60,STEEL)
	_box(n,0,0.51,-0.03,1.40,0.17,1.68,shell)
	# Cargo compartment, with an independent load transform anchored at its floor.
	_box(n,0,0.59,-0.42,1.19,0.13,0.84,SLATE)
	for side:int in [-1,1]:
		_box(n,side*0.584,0.76,-0.42,0.11,0.36,0.92,stripe)
		_box(n,side*0.584,0.96,-0.42,0.13,0.07,0.96,top)
	_box(n,0,0.75,-0.88,1.17,0.33,0.09,shell)
	var cargo:=_group(n,"Cargo",Vector3(0,0.66,-0.42))
	for i in 3:
		var x:float=-0.35+i*0.35
		var h:float=0.28+(0.075 if i==1 else 0.0)
		_box(cargo,x,h*0.50,0,0.27,h,0.61,SLATE)
		_part(cargo,"box",Vector3(x,h+0.022,0),Vector3(0.17,0.045,0.48),CELL_LIGHT,Vector3.ZERO,true)
	# Offset cab, exposed hydraulic arms, transverse comb and wear teeth.
	var cab_x:=0.18 if order else -0.21
	_box(n,cab_x,0.70,0.32,0.77,0.30,0.64,shell)
	_box(n,cab_x,0.91,0.29,0.73,0.26,0.51,WINDOW)
	_box(n,cab_x,1.07,0.28,0.81,0.095,0.58,top)
	if order:
		_box(n,-0.47,0.72,0.27,0.24,0.27,0.68,SAFFRON)
	else:
		_beam(n,Vector3(0.48,0.61,0.06),Vector3(0.48,1.01,0.02),0.09,0.09,STEEL,"pin")
	for side:int in [-1,1]:
		_beam(n,Vector3(side*0.52,0.54,0.43),Vector3(side*0.60,0.27,0.84),0.095,0.095,stripe)
	_box(n,0,0.23,0.83,1.43,0.20,0.14,STEEL)
	for i in 7:
		var x:float=-0.61+i*0.205
		_beam(n,Vector3(x,0.28,0.79),Vector3(x,0.12,0.95),0.087,0.09,CAUTION if i%2==0 else ALLOY)
	return n


static func _sound_stage(n: Node3D) -> void:
	_foundation(n, 3.84, 3.84, true)
	# Matte stage deck + stepped front apron + caution trim
	_box(n, 0.0, 0.36, 0.0, 3.68, 0.20, 3.55, SLATE)
	_box(n, 0.0, 0.24, 1.65, 2.20, 0.14, 0.42, ALLOY)
	_box(n, 0.0, 0.47, -1.55, 3.50, 0.05, 0.16, CAUTION)
	_box(n, 0.0, 0.47, 1.55, 3.50, 0.05, 0.16, CAUTION)
	# 4 steel truss towers + overhead concert lighting rig
	for sx: float in [-1.52, 1.52]:
		for sz: float in [-1.42, 1.38]:
			_box(n, sx, 1.66, sz, 0.13, 2.42, 0.13, ALLOY)
		_beam(n, Vector3(sx, 2.86, -1.42), Vector3(sx, 2.86, 1.38), 0.13, 0.13, STEEL)
	for sz: float in [-1.42, 1.38]:
		_beam(n, Vector3(-1.52, 2.86, sz), Vector3(1.52, 2.86, sz), 0.14, 0.14, STEEL)
	_beam(n, Vector3(-1.52, 2.86, -0.05), Vector3(1.52, 2.86, -0.05), 0.10, 0.10, ALLOY)
	# Left & right concert speaker line-arrays with glowing trim strips
	var neon_pink := Color("#ff3ed2")
	var neon_cyan := Color("#26f2ff")
	var neon_gold := Color("#ffe04a")
	for side: int in [-1, 1]:
		var sx: float = float(side) * 1.24
		_box(n, sx, 0.80, 0.48, 0.68, 0.68, 0.72, RUBBER)
		_box(n, sx, 0.80, 0.84, 0.50, 0.50, 0.04, STEEL)
		_part(n, "box", Vector3(sx, 0.80, 0.865), Vector3(0.56, 0.08, 0.03), neon_cyan, Vector3.ZERO, true)
		_box(n, sx, 1.56, 0.34, 0.62, 0.62, 0.56, SLATE)
		_part(n, "box", Vector3(sx, 1.56, 0.635), Vector3(0.48, 0.12, 0.03), neon_pink, Vector3.ZERO, true)
		_box(n, sx, 2.18, 0.22, 0.54, 0.44, 0.44, STEEL)
		_part(n, "box", Vector3(sx, 2.18, 0.455), Vector3(0.42, 0.08, 0.03), neon_gold, Vector3.ZERO, true)
	# Rear neon LED equalizer backdrop + overhead marquee banner
	_box(n, 0.0, 1.56, -1.24, 2.48, 2.08, 0.16, SLATE)
	var eq_xs: Array[float] = [-0.88, -0.44, 0.0, 0.44, 0.88]
	var eq_hs: Array[float] = [1.05, 1.50, 1.78, 1.38, 1.12]
	var eq_cols: Array[Color] = [neon_cyan, neon_pink, neon_gold, neon_pink, neon_cyan]
	for idx in 5:
		var eh: float = eq_hs[idx]
		_part(n, "box", Vector3(eq_xs[idx], 0.52 + eh * 0.5, -1.13), Vector3(0.26, eh, 0.05), eq_cols[idx], Vector3.ZERO, true)
	_part(n, "box", Vector3(0.0, 2.74, 1.38), Vector3(2.86, 0.20, 0.12), neon_pink, Vector3.ZERO, true)
	_part(n, "box", Vector3(0.0, 2.74, 1.45), Vector3(2.50, 0.07, 0.04), neon_cyan, Vector3.ZERO, true)
	# Overhead concert spotlights along front truss
	for lx: float in [-0.95, -0.32, 0.32, 0.95]:
		_box(n, lx, 2.68, 1.30, 0.16, 0.18, 0.22, RUBBER)
		_part(n, "box", Vector3(lx, 2.61, 1.38), Vector3(0.11, 0.10, 0.06), neon_cyan if lx < 0.0 else neon_pink, Vector3(0.35, 0.0, 0.0), true)
	# Center DJ controller booth + twin turntables + mixer laptop
	_box(n, 0.0, 0.74, -0.18, 1.38, 0.62, 0.68, STEEL)
	_part(n, "box", Vector3(0.0, 0.74, 0.175), Vector3(1.12, 0.32, 0.04), neon_cyan, Vector3.ZERO, true)
	_round(n, -0.34, 1.07, -0.18, 0.44, 0.05, RUBBER)
	_round(n, 0.34, 1.07, -0.18, 0.44, 0.05, RUBBER)
	_part(n, "box", Vector3(-0.34, 1.105, -0.18), Vector3(0.14, 0.02, 0.14), neon_pink, Vector3.ZERO, true)
	_part(n, "box", Vector3(0.34, 1.105, -0.18), Vector3(0.14, 0.02, 0.14), neon_cyan, Vector3.ZERO, true)
	_part(n, "box", Vector3(0.0, 1.18, -0.30), Vector3(0.32, 0.22, 0.03), WINDOW, Vector3(-0.35, 0.0, 0.0), true)
	# Roof strobe beacon + expanding cyber soundwave ring
	var beacon := _part(n, "sphere", Vector3(0.0, 3.06, 0.0), Vector3(0.24, 0.24, 0.24), neon_pink, Vector3.ZERO, true)
	beacon.name = "Beacon"
	var sw_mesh := CylinderMesh.new()
	sw_mesh.top_radius = 1.90
	sw_mesh.bottom_radius = 1.90
	sw_mesh.height = 0.08
	sw_mesh.radial_segments = 24
	sw_mesh.rings = 1
	sw_mesh.cap_top = false
	sw_mesh.cap_bottom = false
	var sw_mat := StandardMaterial3D.new()
	sw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sw_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sw_mat.no_depth_test = false
	sw_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sw_mat.albedo_color = Color(0.22, 0.92, 1.0, 0.72)
	sw_mesh.material = sw_mat
	var sw := MeshInstance3D.new()
	sw.name = "JammerWave"
	sw.mesh = sw_mesh
	sw.position = Vector3(0.0, 2.95, 0.0)
	sw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(sw)


static func slab() -> Node3D:
	if _slab_mesh == null:
		_slab_mesh = BoxMesh.new()
		_slab_mesh.size = Vector3(1.97, 0.092, 1.97)
		var smat := ShaderMaterial.new()
		smat.shader = PavingTile
		_slab_mesh.material = smat
	var n := Node3D.new()
	n.name = "Slab"
	var tile := MeshInstance3D.new()
	tile.name = "PavingTile"
	tile.mesh = _slab_mesh
	tile.position = Vector3(0.0, 0.046, 0.0)
	n.add_child(tile)
	return n
