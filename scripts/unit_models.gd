extends RefCounted

const Base := preload("res://scripts/base_models.gd")
const STEEL := Color("#3c4a4e")
const TIRE := Color("#2a2f31")
const EDGE := Color("#81928e")
const ARMOR := Color("#c1c5ad")
const BRASS := Color("#b68c55")
const VISOR := Color("#293f49")
const LIGHT := Color("#d7f0bc")
const INK := Color("#66746f")
const SKIN := Color("#c4a386")
const VEHICLES := ["buggy","neuro","apc","craft","carrier","howitzer","eva_mech","mammoth_zhek","gendo_mech","rkn_firewall","rkn_obelisk"]
const GLB_PATHS := {
	"buggy": "res://assets/models/cyber_buggy.glb",
	"neuro": "res://assets/models/neuro_tank.glb",
	"apc": "res://assets/models/office_apc.glb",
	"craft": "res://assets/models/craft_tank.glb",
	"carrier": "res://assets/models/drone_carrier.glb",
	"howitzer": "res://assets/models/siege_howitzer.glb",
	"scout": "res://assets/models/scout.glb",
	"drone": "res://assets/models/drone.glb",
	"streamer": "res://assets/models/streamer.glb",
	"survivor": "res://assets/models/survivor.glb",
	"barista": "res://assets/models/barista.glb",
	"engineer": "res://assets/models/engineer.glb",
	"eva_mech": "res://assets/models/eva_mech.glb",
	"alisa_hero": "res://assets/models/alisa_hero.glb",
	"mammoth_zhek": "res://assets/models/mammoth_zhek.glb",
	"rkn_rover": "res://assets/models/rkn_rover.glb",
	"rkn_censor": "res://assets/models/rkn_censor.glb",
	"rkn_enforcer": "res://assets/models/rkn_enforcer.glb",
	"rkn_firewall": "res://assets/models/rkn_firewall.glb",
	"rkn_obelisk": "res://assets/models/rkn_obelisk.glb"
}
static var glb_cache := {}
static var mesh_cache := {}
static var _polished := {}
static var finish:StandardMaterial3D
static var _rover_glow_cyan:StandardMaterial3D
static var _rover_glow_red:StandardMaterial3D
static var _rover_flag_mat:StandardMaterial3D
static var _rover_meshes:Dictionary={}
static var _uber_halo_meshes:Dictionary={}
static var _uber_halo_mats:Dictionary={}
static var _gendo_mats:Dictionary={}
static var _is_web:bool=OS.has_feature("web")

static func prewarm_glbs(kinds:Array)->void:
	for k in kinds:
		prewarm_one(str(k))


static func prewarm_one(kind:String)->void:
	if GLB_PATHS.has(kind) and not glb_cache.has(kind):
		glb_cache[kind]=load(GLB_PATHS[kind])


static func kinds_for_factions(factions:Array)->Array[String]:
	var seen:={}
	var out:Array[String]=[]
	var add_list:=func(arr:Array)->void:
		for k_v in arr:
			var ks:=str(k_v)
			if GLB_PATHS.has(ks) and not seen.has(ks):
				seen[ks]=true
				out.append(ks)
	for f_v in factions:
		match clampi(int(f_v), 0, 2):
			0: add_list.call(["scout","drone","streamer","buggy","neuro","carrier","eva_mech","alisa_hero"])
			1: add_list.call(["survivor","barista","engineer","apc","craft","howitzer","mammoth_zhek"])
			2: add_list.call(["rkn_rover","rkn_censor","rkn_enforcer","rkn_firewall","rkn_obelisk"])
	add_list.call(["engineer"])
	return out

class Kit:
	var transforms:Array[Transform3D]=[]
	var shapes:Array[String]=[]
	var colors:Array[Color]=[]

	func add(shape:String,p:Vector3,s:Vector3,c:Color,ang:Vector3=Vector3.ZERO)->void:
		shapes.append(shape)
		colors.append(c)
		transforms.append(Transform3D(Basis.from_euler(ang)*Basis.from_scale(s),p))

	func box(x:float,y:float,z:float,w:float,h:float,d:float,c:Color)->void:
		add("box",Vector3(x,y,z),Vector3(w,h,d),c)

	func round_(x:float,y:float,z:float,w:float,h:float,d:float,c:Color,shape:String="foot")->void:
		add(shape,Vector3(x,y,z),Vector3(w,h,d),c)

	func link(a:Vector3,b:Vector3,w:float,d:float,c:Color,shape:String="box")->void:
		var up:=(b-a).normalized()
		var across:=Vector3.UP.cross(up)
		if across.length_squared()<0.0001:across=Vector3.RIGHT
		across=across.normalized()
		var basis:=Basis(across,up,across.cross(up))*Basis.from_scale(Vector3(w,a.distance_to(b),d))
		transforms.append(Transform3D(basis,(a+b)*0.5))
		shapes.append(shape)
		colors.append(c)

	func finish_mesh(material:Material)->ArrayMesh:
		var builder:=SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in shapes.size():
			var primitive:=Base._mesh(shapes[i],Color.WHITE)
			var data:=primitive.surface_get_arrays(0)
			var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
			var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
			var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
			var xf:=transforms[i]
			var normal_xf:=xf.basis.inverse().transposed()
			for j in indices:
				builder.set_color(colors[i])
				builder.set_normal((normal_xf*normals[j]).normalized())
				builder.add_vertex(xf*vertices[j])
		builder.set_material(material)
		return builder.commit()

	func finish_multi_mesh(mats:Dictionary,color_to_key:Dictionary,default_key:String="steel")->ArrayMesh:
		var buckets:Dictionary={}
		for i in shapes.size():
			var c:Color=colors[i]
			var mkey:String=str(color_to_key.get(c, default_key))
			if not buckets.has(mkey):
				buckets[mkey]=[]
			(buckets[mkey] as Array).append(i)
		var out_mesh:=ArrayMesh.new()
		for mkey:String in buckets.keys():
			var mat:Material=mats.get(mkey, mats.get(default_key, null)) as Material
			if mat==null:
				continue
			var builder:=SurfaceTool.new()
			builder.begin(Mesh.PRIMITIVE_TRIANGLES)
			var indices_list:Array=buckets[mkey]
			for idx_v in indices_list:
				var i:int=int(idx_v)
				var primitive:=Base._mesh(shapes[i],Color.WHITE)
				var data:=primitive.surface_get_arrays(0)
				var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
				var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
				var has_uv:bool=data.size()>Mesh.ARRAY_TEX_UV and data[Mesh.ARRAY_TEX_UV]!=null
				var uvs:PackedVector2Array=data[Mesh.ARRAY_TEX_UV] if has_uv else PackedVector2Array()
				var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
				var xf:=transforms[i]
				var normal_xf:=xf.basis.inverse().transposed()
				for j in indices:
					builder.set_uv(uvs[j] if has_uv and j<uvs.size() else Vector2.ZERO)
					builder.set_normal((normal_xf*normals[j]).normalized())
					builder.add_vertex(xf*vertices[j])
			builder.generate_tangents()
			builder.set_material(mat)
			out_mesh=builder.commit(out_mesh)
		return out_mesh


static func _polish_glb(node:Node3D, src_faction:int=1, color_slot:int=-1)->void:
	var cslot:int=src_faction if color_slot<0 else clampi(color_slot,0,2)
	var do_recolor:bool=(src_faction!=2 and cslot!=2) and (src_faction==0 or cslot!=src_faction)
	var queue:Array[Node]=[node]
	while not queue.is_empty():
		var cur:Node=queue.pop_back()
		for ch in cur.get_children():
			queue.append(ch)
		if cur is MeshInstance3D:
			var mi:MeshInstance3D=cur as MeshInstance3D
			if do_recolor and mi.mesh!=null:
				mi.mesh=Base._recolor_mesh(mi.mesh,src_faction,cslot)
			var mesh:Mesh=mi.mesh
			if mesh==null or _polished.has(mesh):continue
			_polished[mesh]=true
			for s in mesh.get_surface_count():
				var smat:StandardMaterial3D=mesh.surface_get_material(s) as StandardMaterial3D
				if smat==null:continue
				var lum:float=smat.albedo_color.get_luminance()
				if smat.albedo_texture!=null:
					smat.roughness=clampf(smat.roughness,0.28,0.68)
				elif smat.emission_enabled:
					smat.emission_energy_multiplier=maxf(smat.emission_energy_multiplier,2.45)
				elif smat.albedo_color.b>smat.albedo_color.r*1.15 and lum<0.28:
					smat.roughness=0.10
					smat.metallic=0.58
					smat.metallic_specular=0.90
					Base.apply_micro_pbr(smat, "glass")
					if not _is_web:
						smat.rim_enabled=true
						smat.rim=0.28
						smat.rim_tint=0.45
				elif lum<0.13 and smat.albedo_color.s<0.22:
					smat.roughness=0.85
					smat.metallic=0.04
					smat.metallic_specular=0.26
					Base.apply_micro_pbr(smat, "rubber")
				elif smat.roughness>=0.64 and smat.metallic<=0.16:
					smat.roughness=clampf(smat.roughness,0.62,0.88)
					smat.metallic=minf(smat.metallic,0.10)
					smat.metallic_specular=0.40
					Base.apply_micro_pbr(smat, "matte")
				else:
					smat.roughness=clampf(smat.roughness*0.80,0.24,0.52)
					smat.metallic=clampf(maxf(smat.metallic,0.28),0.24,0.80)
					smat.metallic_specular=0.80
					Base.apply_micro_pbr(smat, "metal")
					if not _is_web:
						smat.rim_enabled=true
						smat.rim=0.34
						smat.rim_tint=0.55


static func make(kind:String,faction:int,color_slot:int=-1)->Node3D:
	if kind=="rkn_boss":
		return make_rkn_boss()
	if kind=="gendo_mech":
		return make_gendo_mech()
	var cslot:int=faction if color_slot<0 else clampi(color_slot,0,2)
	if GLB_PATHS.has(kind):
		if not glb_cache.has(kind):
			glb_cache[kind]=load(GLB_PATHS[kind])
		var scene:PackedScene=glb_cache[kind] as PackedScene
		if scene!=null:
			var inst:=scene.instantiate() as Node3D
			var src_f:int=2 if kind.begins_with("rkn_") else (0 if (kind in ["scout","drone","streamer","buggy","neuro","carrier","eva_mech","alisa_hero"]) else 1)
			_polish_glb(inst, src_f, 2 if src_f == 2 else cslot)
			if kind in ["eva_mech", "mammoth_zhek"]:
				if not _uber_halo_meshes.has(kind):
					var halo_t := TorusMesh.new()
					halo_t.inner_radius = 1.28 if kind == "mammoth_zhek" else 1.05
					halo_t.outer_radius = halo_t.inner_radius + 0.12
					halo_t.rings = 24
					halo_t.ring_segments = 6
					_uber_halo_meshes[kind] = halo_t
				if not _uber_halo_mats.has(kind):
					var hmat := StandardMaterial3D.new()
					var hcol := Color("#34f5d8") if kind == "eva_mech" else Color("#ffbe42")
					hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					hmat.albedo_color = hcol
					hmat.emission_enabled = true
					hmat.emission = hcol
					hmat.emission_energy_multiplier = 1.6
					_uber_halo_mats[kind] = hmat
				var hmi := MeshInstance3D.new()
				hmi.name = "UberHaloRing"
				hmi.mesh = _uber_halo_meshes[kind]
				hmi.material_override = _uber_halo_mats[kind]
				hmi.position = Vector3(0.0, 0.08, 0.0)
				hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				inst.add_child(hmi)
			inst.name="Model"
			return inst
	if kind=="eva_mech":
		return _make_eva_mech(cslot)
	var key:="%s_%d_%d"%[kind,faction,cslot]
	if not mesh_cache.has(key):
		var k:=Kit.new()
		var dark:=Base.SEA if cslot==0 else Base.OXIDE
		var color:=Base.MINT if cslot==0 else Base.SAFFRON
		var trim:=Base.FOAM if cslot==0 else Base.RATION
		if kind in VEHICLES:
			_vehicle(k,kind,dark,color,trim)
		else:
			_operatives(k,kind,dark,color,trim)
		if finish==null:
			finish=StandardMaterial3D.new()
			finish.vertex_color_use_as_albedo=true
			finish.vertex_color_is_srgb=true
			finish.roughness=0.82
		mesh_cache[key]=k.finish_mesh(finish)
	var model:=MeshInstance3D.new()
	model.name="Model"
	model.mesh=mesh_cache[key]
	return model


static func _operatives(k:Kit,kind:String,dark:Color,color:Color,trim:Color)->void:
	var scooter:=kind=="scout"
	var lift:=0.20 if scooter else 0.0
	var stride:=0.19 if kind=="streamer" else 0.085
	for side:int in [-1,1]:
		var x:=side*0.095
		var foot:=Vector3(x+side*0.036,0.10+lift,stride*side)
		var knee:=Vector3(x,0.34+lift,0.08+stride*side*0.20)
		k.link(foot,knee,0.143,0.17,STEEL)
		k.link(knee,Vector3(x,0.55+lift,0.0),0.17,0.21,INK)
		k.box(foot.x,0.07+lift,foot.z+0.045,0.17,0.14,0.25,TIRE)
	k.round_(0,0.71+lift,0,0.47,0.40,0.40,dark,"bevel")
	k.box(0,0.62+lift,0,0.435,0.09,0.32,TIRE)
	k.box(0,0.83+lift,0.13,0.33,0.23,0.09,color)
	k.round_(0,1.02+lift,0.01,0.29,0.28,0.29,SKIN)
	k.round_(0,1.13+lift,0.005,0.36,0.15,0.35,trim,"bevel")
	k.box(0,1.047+lift,0.149,0.27,0.095,0.072,VISOR)
	k.box(0,0.80+lift,-0.20,0.33,0.35,0.19,STEEL)
	var left:=Vector3(-0.15,0.72+lift,0.33)
	var right:=Vector3(0.13,0.80+lift,0.34)
	match kind:
		"scout":
			# Narrow standing deck, two in-line wheels, tall steering stem.
			k.box(0,0.17,-0.01,0.33,0.09,0.97,color)
			for z:float in [-0.46,0.57]:
				k.link(Vector3(-0.068,0.14,z),Vector3(0.068,0.14,z),0.28,0.28,TIRE,"foot")
			k.link(Vector3(0,0.19,0.56),Vector3(0,0.90,0.41),0.083,0.083,EDGE,"pin")
			k.box(0,0.91,0.41,0.47,0.066,0.075,STEEL)
			k.box(0,0.52,0.50,0.12,0.12,0.09,LIGHT)
			left=Vector3(-0.18,0.91,0.40)
			right=Vector3(0.18,0.91,0.40)
		"drone":
			k.add("box",Vector3(0,0.78,0.32),Vector3(0.42,0.075,0.26),EDGE,Vector3(-0.38,0,0))
			k.add("box",Vector3(0,0.827,0.31),Vector3(0.27,0.035,0.18),Color("#6ec6ff"),Vector3(-0.38,0,0))
			k.link(Vector3(-0.12,0.79,0.29),Vector3(-0.14,1.07,0.31),0.027,0.027,STEEL)
			_quadrotor(k,Vector3(0.46,1.44,-0.18),color)
		"streamer":
			k.box(0.02,0.77,-0.28,0.43,0.43,0.21,color)
			k.box(0.15,1.11,0.01,0.10,0.24,0.15,Color("#d99d57"))
			k.link(Vector3(0.17,0.76,0.31),Vector3(0.23,1.07,0.39),0.072,0.072,STEEL)
			k.box(0.22,1.09,0.42,0.35,0.23,0.32,STEEL)
			k.link(Vector3(0.21,1.09,0.53),Vector3(0.21,1.09,0.65),0.19,0.19,EDGE,"foot")
			k.box(-0.035,1.12,0.40,0.19,0.15,0.055,Color("#7cc8ff"))
			k.box(0.31,1.22,0.51,0.065,0.055,0.05,Color("#ff664f"))
		"survivor":
			# Padded hood, breathing mask and the orange aerosol canister.
			k.round_(0,0.956,0.02,0.38,0.16,0.32,INK)
			k.round_(0,1.135,-0.035,0.39,0.19,0.34,dark,"bevel")
			k.box(0,0.997,0.169,0.17,0.10,0.10,STEEL)
			k.round_(-0.16,0.76,0.31,0.14,0.27,0.14,BRASS)
			k.box(-0.16,0.91,0.34,0.11,0.05,0.105,Base.SAFFRON)
		"barista":
			k.box(0,0.67,0.172,0.34,0.43,0.07,BRASS)
			for x:float in [-0.115,0.115]:
				k.round_(x,0.79,-0.27,0.19,0.52,0.19,BRASS)
				k.round_(x,0.97,-0.27,0.20,0.055,0.20,STEEL)
			k.box(0,1.12,0.14,0.30,0.067,0.16,trim)
			k.link(Vector3(0.10,0.75,0.17),Vector3(0.12,0.83,0.62),0.16,0.16,STEEL,"foot")
			k.link(Vector3(0.12,0.82,0.48),Vector3(0.12,0.84,0.64),0.20,0.20,BRASS,"foot")
		"engineer":
			k.round_(0,1.12,0.03,0.40,0.10,0.39,Base.CHALK)
			k.round_(0,1.20,0,0.33,0.14,0.32,Color("#c9bb8f"),"bevel")
			k.box(-0.14,0.83,-0.29,0.18,0.47,0.15,Base.BRONZE)
			k.link(Vector3(0.23,0.55,0.22),Vector3(0.25,1.03,0.36),0.082,0.075,Base.ALLOY)
			for sign_:int in [-1,1]:
				k.link(Vector3(0.25,1.02,0.36),Vector3(0.25+sign_*0.094,1.14,0.37),0.071,0.072,Base.ALLOY)
			k.box(-0.19,0.62,0.25,0.24,0.21,0.22,dark)
	for side:int in [-1,1]:
		var hand:=left if side<0 else right
		var elbow:=Vector3(side*0.275,0.71+lift,0.09)
		k.link(Vector3(side*0.20,0.875+lift,0.01),elbow,0.165,0.16,color)
		k.link(elbow,hand,0.12,0.13,INK)
		k.round_(hand.x,hand.y,hand.z,0.13,0.12,0.14,SKIN)


static func _quadrotor(k:Kit,p:Vector3,color:Color)->void:
	k.box(p.x,p.y,p.z,0.27,0.12,0.29,color)
	k.round_(p.x,p.y-0.085,p.z+0.075,0.12,0.11,0.13,VISOR)
	for sx:int in [-1,1]:
		for sz:int in [-1,1]:
			var rotor:=p+Vector3(sx*0.20,0.055,sz*0.19)
			k.link(p,rotor,0.052,0.048,STEEL)
			k.round_(rotor.x,rotor.y+0.012,rotor.z,0.29,0.025,0.29,INK)
			k.add("box",rotor+Vector3.UP*0.032,Vector3(0.29,0.016,0.048),ARMOR,Vector3(0,sx*0.51,0))


static func _wheels(k:Kit,x:float,zs:Array,r:float,hub:Color)->void:
	for side:int in [-1,1]:
		for z:float in zs:
			k.link(Vector3(side*(x-0.13),r,z),Vector3(side*(x+0.09),r,z),r*2,r*2,TIRE,"foot")
			k.link(Vector3(side*(x+0.092),r,z),Vector3(side*(x+0.115),r,z),r*1.04,r*1.04,hub,"pin")


static func _vehicle(k:Kit,kind:String,dark:Color,color:Color,trim:Color)->void:
	match kind:
		"buggy":
			_wheels(k,0.69,[-0.59,0.60],0.30,EDGE)
			k.box(0,0.34,0,1.18,0.21,1.72,dark)
			k.add("box",Vector3(0,0.52,0.58),Vector3(1.02,0.18,0.54),color,Vector3(0.15,0,0))
			k.box(0,0.50,-0.58,1.03,0.20,0.47,EDGE)
			k.box(0,0.59,-0.06,0.57,0.30,0.49,VISOR)
			for side:int in [-1,1]:
				var x:=side*0.47
				k.link(Vector3(x,0.48,0.48),Vector3(x,0.95,-0.06),0.079,0.079,trim)
				k.link(Vector3(x,0.95,-0.06),Vector3(x,0.87,-0.40),0.079,0.079,trim)
				k.link(Vector3(x,0.89,-0.40),Vector3(x,0.45,-0.69),0.079,0.079,trim)
				k.box(side*0.40,0.52,0.849,0.19,0.105,0.065,LIGHT)
			k.box(0,0.94,-0.09,1.0,0.085,0.11,color)
			k.box(-0.27,0.77,-0.11,0.27,0.22,0.25,trim)
			k.link(Vector3(0.34,0.73,0.07),Vector3(0.34,0.78,0.75),0.093,0.093,STEEL,"pin")
		"neuro":
			for side:int in [-1,1]:
				var x:=side*0.68
				k.round_(x,0.245,0,0.51,0.33,1.67,STEEL)
				k.round_(x,0.43,0,0.54,0.09,1.76,Color("#4da6ff"))
				k.round_(x,0.57,0,0.53,0.22,1.74,color,"bevel")
			k.round_(0,0.49,0.01,1.36,0.37,1.69,dark,"bevel")
			k.round_(0,0.71,-0.14,1.09,0.21,1.02,ARMOR)
			k.round_(0,0.93,-0.15,0.85,0.27,0.83,color,"bevel")
			k.round_(0,1.09,-0.15,0.43,0.09,0.44,LIGHT)
			for x:float in [-0.17,0.17]:
				k.link(Vector3(x,0.88,0.05),Vector3(x,0.90,0.92),0.13,0.17,EDGE)
				k.box(x,0.995,0.60,0.075,0.035,0.57,Color("#4cb8ff"))
		"apc":
			_wheels(k,0.73,[-0.59,0.0,0.60],0.275,EDGE)
			k.round_(0,0.47,0,1.56,0.45,1.83,dark)
			k.box(0,0.72,-0.19,1.33,0.47,1.25,color)
			k.add("box",Vector3(0,0.67,0.54),Vector3(1.30,0.31,0.48),trim,Vector3(0.32,0,0))
			k.box(0,0.77,0.763,0.86,0.12,0.075,VISOR)
			for x:float in [-0.49,0.49]:
				k.box(x,0.96,-0.17,0.18,0.07,1.12,EDGE)
				k.box(x,0.52,0.84,0.18,0.11,0.08,LIGHT)
			k.round_(0,1.02,-0.32,0.64,0.16,0.64,STEEL)
			k.box(0,1.14,-0.31,0.44,0.18,0.55,color)
			k.link(Vector3(0.09,1.16,-0.09),Vector3(0.09,1.19,0.57),0.11,0.11,STEEL,"pin")
			k.link(Vector3(-0.42,0.99,-0.63),Vector3(-0.45,1.42,-0.67),0.035,0.035,EDGE)
		"craft":
			for side:int in [-1,1]:
				var x:=side*0.65
				k.box(x,0.24,-0.03,0.44,0.43,1.80,TIRE)
				k.box(x,0.47,-0.06,0.46,0.12,1.75,EDGE)
				for j in 4:
					k.box(x,0.55,-0.65+j*0.40,0.42,0.06,0.12,dark)
			k.box(0,0.48,0,1.33,0.36,1.57,dark)
			k.add("box",Vector3(0,0.67,0.44),Vector3(1.08,0.18,0.54),trim,Vector3(0.20,0,0))
			k.round_(0,0.74,-0.17,1.14,0.17,0.99,STEEL)
			k.round_(0,0.93,-0.18,1.15,0.33,0.95,color,"bevel")
			k.box(-0.19,1.13,-0.29,0.45,0.09,0.41,trim)
			k.link(Vector3(0,0.94,0.04),Vector3(0,0.99,0.89),0.21,0.21,STEEL,"pin")
			k.link(Vector3(0,0.98,0.64),Vector3(0,1.00,0.935),0.28,0.26,EDGE,"pin")
			for x:float in [-0.50,0.50]:
				k.link(Vector3(x,0.71,-0.78),Vector3(x,0.71,-0.36),0.25,0.25,BRASS,"tube")
		"eva_mech":
			# Towering Evangelion-inspired Cyber-Courier Mech EVA-015 (~2.85m tall)
			for side:int in [-1,1]:
				var sx := side * 0.42
				k.box(sx, 0.14, 0.06, 0.38, 0.24, 0.64, TIRE) # Armored mech boots
				k.link(Vector3(sx, 0.24, 0.0), Vector3(sx, 0.88, -0.04), 0.28, 0.30, dark) # Shin
				k.round_(sx, 0.88, 0.02, 0.32, 0.26, 0.32, EDGE) # Knee guard
				k.link(Vector3(sx, 0.90, -0.02), Vector3(sx * 0.85, 1.46, 0.0), 0.32, 0.34, color) # Thigh
			k.box(0, 1.46, 0.0, 0.96, 0.26, 0.54, STEEL) # Pelvis
			k.round_(0, 1.88, 0.02, 0.94, 0.68, 0.62, dark, "bevel") # Ribbed torso
			k.box(0, 1.94, 0.31, 0.56, 0.38, 0.12, color) # Chest armor plate
			k.round_(0, 1.94, 0.36, 0.24, 0.24, 0.10, Color("#4ef2e0")) # Glowing cyan S2 core
			# Courier thermal reactor backpack
			k.box(0, 1.96, -0.46, 0.72, 0.68, 0.38, color)
			k.box(0, 2.02, -0.66, 0.46, 0.34, 0.06, Color("#ffd166"))
			# Iconic EVA shoulder restraint pylons + forearm rail-cannons
			for side:int in [-1,1]:
				var sh := side * 0.68
				k.add("box", Vector3(sh, 2.38, -0.04), Vector3(0.24, 0.96, 0.44), color, Vector3(0.0, 0.0, side * -0.14))
				k.box(sh, 2.86, 0.02, 0.20, 0.18, 0.40, trim)
				k.link(Vector3(side * 0.56, 1.96, 0.02), Vector3(side * 0.74, 1.48, 0.16), 0.22, 0.24, STEEL)
				k.box(side * 0.76, 1.42, 0.42, 0.24, 0.26, 0.92, EDGE) # Forearm plasma railgun
				k.box(side * 0.76, 1.45, 0.88, 0.12, 0.12, 0.42, Color("#4ef2e0"))
			# Horned cyber-helmet with glowing visor slit
			k.round_(0, 2.40, 0.04, 0.46, 0.42, 0.48, color, "bevel")
			k.box(0, 2.41, 0.27, 0.36, 0.11, 0.08, Color("#7efce6"))
			k.add("box", Vector3(0, 2.66, 0.18), Vector3(0.08, 0.34, 0.14), trim, Vector3(-0.35, 0.0, 0.0))
		"mammoth_zhek":
			# Colossal Mammoth-ZHEK Tank with quad treads, front spiral drill, twin 152mm barrels & rocket pods
			for side:int in [-1,1]:
				for tz:float in [-0.72, 0.66]:
					k.box(side * 0.92, 0.34, tz, 0.54, 0.64, 1.18, TIRE)
					k.box(side * 0.92, 0.70, tz, 0.58, 0.14, 1.12, EDGE)
			k.box(0, 0.66, -0.02, 1.74, 0.56, 2.42, dark) # Massive hull
			k.add("box", Vector3(0, 0.92, 0.84), Vector3(1.56, 0.30, 0.78), color, Vector3(0.24, 0, 0))
			# Gurren-Lagann spiral drill perforator ram at prow
			for di in 4:
				var dz := 1.24 + di * 0.20
				var dr := 0.56 - di * 0.12
				k.round_(0, 0.62, dz, dr, dr, 0.20, Color("#f2c144") if di % 2 == 0 else BRASS)
			# Super-heavy fortress turret + twin cannons + twin rocket pods
			k.round_(0, 1.16, -0.18, 1.56, 0.34, 1.46, STEEL)
			k.round_(0, 1.44, -0.22, 1.42, 0.46, 1.38, color, "bevel")
			k.box(0, 1.72, -0.34, 0.72, 0.16, 0.64, trim)
			for side:int in [-1,1]:
				k.link(Vector3(side * 0.30, 1.42, 0.22), Vector3(side * 0.30, 1.48, 1.62), 0.22, 0.22, STEEL, "pin")
				k.link(Vector3(side * 0.30, 1.46, 1.30), Vector3(side * 0.30, 1.49, 1.68), 0.30, 0.30, EDGE, "pin")
				k.box(side * 0.86, 1.48, -0.24, 0.36, 0.40, 0.74, dark) # Rocket pods
				k.box(side * 0.86, 1.48, 0.15, 0.28, 0.30, 0.08, LIGHT)


static func make_rover(tier:int=0)->Node3D:
	var tr:int=clampi(tier, 0, 2)
	var s:float=0.86 if tr==0 else (1.14 if tr==1 else 1.46)
	if finish==null:
		finish=StandardMaterial3D.new()
		finish.vertex_color_use_as_albedo=true
		finish.vertex_color_is_srgb=true
		finish.roughness=0.82
	if _rover_glow_cyan==null:
		_rover_glow_cyan=StandardMaterial3D.new()
		_rover_glow_cyan.albedo_color=Color("#7cf5ff")
		_rover_glow_cyan.emission_enabled=true
		_rover_glow_cyan.emission=Color("#4de8ff")
		_rover_glow_cyan.emission_energy_multiplier=2.4
		_rover_glow_red=StandardMaterial3D.new()
		_rover_glow_red.albedo_color=Color("#ff5238")
		_rover_glow_red.emission_enabled=true
		_rover_glow_red.emission=Color("#ff3522")
		_rover_glow_red.emission_energy_multiplier=2.6
		_rover_flag_mat=StandardMaterial3D.new()
		_rover_flag_mat.albedo_color=Color("#ff3522")
		_rover_flag_mat.emission_enabled=true
		_rover_flag_mat.emission=Color("#ff2d1a")
		_rover_flag_mat.emission_energy_multiplier=0.45
	if not glb_cache.has("delivery_rover") and ResourceLoader.exists("res://assets/models/delivery_rover.glb"):
		glb_cache["delivery_rover"]=load("res://assets/models/delivery_rover.glb")
	var rover_sc:PackedScene=glb_cache.get("delivery_rover") as PackedScene
	if rover_sc!=null:
		var inst:=rover_sc.instantiate() as Node3D
		if inst!=null:
			inst.name="Model"
			inst.scale=Vector3.ONE*s
			var hz:=inst.get_node_or_null("Hazard") as Node3D
			if is_instance_valid(hz):
				hz.visible=false
			var glow_mat:StandardMaterial3D=_rover_glow_red if tr==2 else _rover_glow_cyan
			var ldr:=inst.get_node_or_null("Lidar") as MeshInstance3D
			if is_instance_valid(ldr) and ldr.mesh!=null:
				for si in ldr.mesh.get_surface_count():
					var sm:=ldr.mesh.surface_get_material(si) as StandardMaterial3D
					if sm!=null and sm.resource_name.contains("LidarRing"):
						ldr.set_surface_override_material(si, glow_mat)
			var flg:=inst.get_node_or_null("Flag") as MeshInstance3D
			if is_instance_valid(flg):
				flg.material_override=_rover_flag_mat
			var body_mi:=inst.get_node_or_null("RoverBody") as MeshInstance3D
			if is_instance_valid(body_mi) and body_mi.mesh!=null:
				for si in body_mi.mesh.get_surface_count():
					var sm:=body_mi.mesh.surface_get_material(si) as StandardMaterial3D
					if sm==null:continue
					if sm.resource_name.contains("DeliveryBand"):
						body_mi.set_surface_override_material(si, _rover_flag_mat)
					elif sm.resource_name.contains("Headlight"):
						body_mi.set_surface_override_material(si, glow_mat)
			return inst
	var bkey:String="rover_body_%d"%tr
	if not mesh_cache.has(bkey):
		var k:=Kit.new()
		_wheels(k, 0.44 * s, [-0.46 * s, 0.0, 0.48 * s], 0.17 * s, Color("#566269"))
		k.box(0.0, 0.24 * s, 0.0, 0.72 * s, 0.12 * s, 1.12 * s, TIRE)
		k.round_(0.0, 0.46 * s, -0.25 * s, 0.78 * s, 0.44 * s, 0.66 * s, Color("#eef2f5"), "bevel")
		k.box(0.0, 0.56 * s, -0.25 * s, 0.79 * s, 0.025 * s, 0.64 * s, Color("#b8c4cc"))
		k.round_(0.0, 0.44 * s, 0.30 * s, 0.80 * s, 0.42 * s, 0.56 * s, Color("#1b2025"), "bevel")
		k.round_(0.0, 0.70 * s, 0.24 * s, 0.26 * s, 0.14 * s, 0.28 * s, Color("#22282e"), "bevel")
		k.link(Vector3(0.39 * s, 0.48 * s, -0.04 * s), Vector3(0.39 * s, 1.38 * s, -0.04 * s), 0.028 * s, 0.028 * s, Color("#15191d"), "pin")
		if tr == 0:
			k.link(Vector3(-0.20 * s, 0.68 * s, 0.16 * s), Vector3(-0.20 * s, 0.68 * s, 0.58 * s), 0.06 * s, 0.06 * s, STEEL, "pin")
		elif tr == 1:
			for sx:int in [-1, 1]:
				k.box(sx * 0.42 * s, 0.44 * s, 0.26 * s, 0.10 * s, 0.22 * s, 0.48 * s, STEEL)
				k.link(Vector3(sx * 0.22 * s, 0.70 * s, 0.12 * s), Vector3(sx * 0.22 * s, 0.70 * s, 0.72 * s), 0.065 * s, 0.065 * s, EDGE, "pin")
		else:
			k.round_(0.0, 0.76 * s, 0.10 * s, 0.54 * s, 0.20 * s, 0.58 * s, Color("#232b32"), "bevel")
			k.link(Vector3(-0.39 * s, 0.48 * s, -0.04 * s), Vector3(-0.39 * s, 1.38 * s, -0.04 * s), 0.028 * s, 0.028 * s, Color("#15191d"), "pin")
			for sx:int in [-1, 1]:
				k.link(Vector3(sx * 0.26 * s, 0.82 * s, 0.05 * s), Vector3(sx * 0.26 * s, 0.82 * s, 0.95 * s), 0.085 * s, 0.085 * s, EDGE, "pin")
		mesh_cache[bkey]=k.finish_mesh(finish)
	if not _rover_meshes.has(tr):
		var slit:=BoxMesh.new()
		slit.size=Vector3(0.055 * s, 0.21 * s, 0.03 * s)
		var lidar_m:=CylinderMesh.new()
		lidar_m.top_radius=0.095 * s
		lidar_m.bottom_radius=0.095 * s
		lidar_m.height=0.11 * s
		lidar_m.radial_segments=12
		var flag_m:=BoxMesh.new()
		flag_m.size=Vector3(0.024 * s, 0.23 * s, 0.22 * s)
		_rover_meshes[tr]={"slit": slit, "lidar": lidar_m, "flag": flag_m}

	var rm:Dictionary=_rover_meshes[tr]
	var glow_mat:StandardMaterial3D=_rover_glow_red if tr==2 else _rover_glow_cyan
	var root:=Node3D.new()
	root.name="Model"
	var body_mi:=MeshInstance3D.new()
	body_mi.name="RoverBody"
	body_mi.mesh=mesh_cache[bkey]
	root.add_child(body_mi)
	for sx:int in [-1, 1]:
		var eye:=MeshInstance3D.new()
		eye.mesh=rm.slit
		eye.material_override=glow_mat
		eye.position=Vector3(sx * 0.16 * s, 0.44 * s, 0.59 * s)
		eye.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(eye)
	var lidar:=MeshInstance3D.new()
	lidar.name="Lidar"
	lidar.mesh=rm.lidar
	lidar.material_override=glow_mat
	lidar.position=Vector3(0.0, 0.81 * s, 0.24 * s)
	lidar.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lidar)
	var flag:=Node3D.new()
	flag.name="Flag"
	flag.position=Vector3(0.39 * s, 1.28 * s, -0.04 * s)
	var flag_mi:=MeshInstance3D.new()
	flag_mi.mesh=rm.flag
	flag_mi.material_override=_rover_flag_mat
	flag_mi.position=Vector3(0.0, 0.0, -0.11 * s)
	flag_mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flag.add_child(flag_mi)
	root.add_child(flag)
	return root


static func make_rkn_boss()->Node3D:
	var root:=Node3D.new()
	root.name="Model"
	var key:="rkn_boss_glb"
	if not glb_cache.has(key):
		glb_cache[key]=load("res://assets/models/rkn_boss.glb")
	var scene:PackedScene=glb_cache[key] as PackedScene
	if scene!=null:
		var inst:=scene.instantiate() as Node3D
		_polish_glb(inst, 2, 2)
		inst.name="BossMesh"
		root.add_child(inst)
	var halo_mat:=StandardMaterial3D.new()
	halo_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.albedo_color=Color("#52a8ff")
	halo_mat.emission_enabled=true
	halo_mat.emission=Color("#1e78ff")
	halo_mat.emission_energy_multiplier=2.8
	var outer_t:=TorusMesh.new()
	outer_t.inner_radius=2.05
	outer_t.outer_radius=2.24
	outer_t.rings=32
	outer_t.ring_segments=12
	var halo_out:=MeshInstance3D.new()
	halo_out.name="BossHaloOuter"
	halo_out.mesh=outer_t
	halo_out.material_override=halo_mat
	halo_out.position=Vector3(0.0, 4.55, -0.65)
	halo_out.rotation=Vector3(PI * 0.5, 0.0, 0.0)
	halo_out.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo_out)

	var inner_mat:=StandardMaterial3D.new()
	inner_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	inner_mat.albedo_color=Color("#ff5868")
	inner_mat.emission_enabled=true
	inner_mat.emission=Color("#ff2838")
	inner_mat.emission_energy_multiplier=2.5
	var inner_t:=TorusMesh.new()
	inner_t.inner_radius=1.42
	inner_t.outer_radius=1.56
	inner_t.rings=28
	inner_t.ring_segments=10
	var halo_in:=MeshInstance3D.new()
	halo_in.name="BossHaloInner"
	halo_in.mesh=inner_t
	halo_in.material_override=inner_mat
	halo_in.position=Vector3(0.0, 4.55, -0.58)
	halo_in.rotation=Vector3(PI * 0.5, 0.0, 0.0)
	halo_in.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo_in)

	var monoliths:=Node3D.new()
	monoliths.name="BossMonoliths"
	monoliths.position=Vector3(0.0, 3.4, 0.0)
	var slab_mat:=StandardMaterial3D.new()
	slab_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	slab_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	slab_mat.albedo_color=Color(0.05, 0.11, 0.22, 0.56)
	slab_mat.metallic=0.85
	slab_mat.roughness=0.12
	slab_mat.metallic_specular=0.92
	Base.apply_micro_pbr(slab_mat, "glass")
	slab_mat.emission_enabled=true
	slab_mat.emission=Color("#1e78ff")
	slab_mat.emission_energy_multiplier=0.42
	for mi in 4:
		var ang:=float(mi) * PI * 0.5 + PI * 0.25
		var slab_m:=BoxMesh.new()
		slab_m.size=Vector3(0.36, 1.26, 0.06)
		var slab:=MeshInstance3D.new()
		slab.mesh=slab_m
		slab.material_override=slab_mat
		slab.position=Vector3(cos(ang) * 2.45, 0.0, sin(ang) * 2.45)
		slab.rotation=Vector3(0.0, -ang + PI * 0.5, 0.0)
		slab.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		monoliths.add_child(slab)
	root.add_child(monoliths)

	var aura:=OmniLight3D.new()
	aura.name="BossAuraLight"
	aura.light_color=Color("#3a8cff")
	aura.omni_range=16.0
	aura.light_energy=1.35
	aura.position=Vector3(0.0, 3.6, 0.4)
	root.add_child(aura)

	var motes:=Node3D.new()
	motes.name="BossEnergyMotes"
	var mote_mesh:=BoxMesh.new()
	mote_mesh.size=Vector3(0.085, 0.145, 0.085)
	var mote_mat_c:=StandardMaterial3D.new()
	mote_mat_c.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_mat_c.albedo_color=Color("#4ce4ff")
	mote_mat_c.emission_enabled=true
	mote_mat_c.emission=Color("#4ce4ff")
	mote_mat_c.emission_energy_multiplier=2.4
	var mote_mat_r:=StandardMaterial3D.new()
	mote_mat_r.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_mat_r.albedo_color=Color("#ff3d68")
	mote_mat_r.emission_enabled=true
	mote_mat_r.emission=Color("#ff3d68")
	mote_mat_r.emission_energy_multiplier=2.4
	for ki in 8:
		var ang0:=float(ki) * (TAU / 8.0) + 0.35
		var rad0:=1.35 + fmod(float(ki) * 0.37, 1.0)
		var y0:=0.85 + (float(ki) / 7.0) * 4.55
		var spd:=0.75 + float(ki % 3) * 0.28
		var mote:=MeshInstance3D.new()
		mote.name="Mote_%d" % ki
		mote.mesh=mote_mesh
		mote.material_override=mote_mat_c if (ki % 2 == 0) else mote_mat_r
		mote.position=Vector3(cos(ang0) * rad0, y0, sin(ang0) * rad0)
		mote.rotation=Vector3(0.65, ang0, 0.7854)
		mote.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mote.set_meta("mote_ang", ang0)
		mote.set_meta("mote_rad", rad0)
		mote.set_meta("mote_y0", y0)
		mote.set_meta("mote_spd", spd)
		motes.add_child(mote)
	root.add_child(motes)
	return root


static func _get_gendo_mats()->Dictionary:
	if not _gendo_mats.is_empty():
		return _gendo_mats
	var armor_n:Texture2D=load("res://assets/models/eva_mech_f_eva_mech_armor_panel_n.png") as Texture2D if ResourceLoader.exists("res://assets/models/eva_mech_f_eva_mech_armor_panel_n.png") else null
	var tread_n:Texture2D=load("res://assets/models/eva_mech_f_eva_mech_tread_plate_n.png") as Texture2D if ResourceLoader.exists("res://assets/models/eva_mech_f_eva_mech_tread_plate_n.png") else null

	var make_pbr:=func(albedo:Color, met:float, rough:float, spec:float, norm_tex:Texture2D=null, norm_sc:float=0.6, em_col:Color=Color.BLACK, em_en:float=0.0)->StandardMaterial3D:
		var m:=StandardMaterial3D.new()
		m.albedo_color=albedo
		m.metallic=met
		m.roughness=rough
		m.metallic_specular=spec
		if norm_tex!=null:
			m.normal_enabled=true
			m.normal_texture=norm_tex
			m.normal_scale=norm_sc
		if em_en>0.001:
			m.emission_enabled=true
			m.emission=em_col
			m.emission_energy_multiplier=em_en
		return m

	_gendo_mats["armor"]=make_pbr.call(Color("#617c6c"), 0.36, 0.36, 0.72, armor_n, 0.65)
	_gendo_mats["steel"]=make_pbr.call(Color("#8fa3ab"), 0.44, 0.34, 0.78, armor_n, 0.55)
	_gendo_mats["dark"]=make_pbr.call(Color("#4f616b"), 0.38, 0.42, 0.68, armor_n, 0.45)
	_gendo_mats["boot"]=make_pbr.call(Color("#465057"), 0.24, 0.56, 0.52, tread_n, 0.60)
	_gendo_mats["hazard"]=make_pbr.call(Color("#f5a342"), 0.22, 0.34, 0.68, armor_n, 0.45, Color("#f5a342"), 0.24)
	_gendo_mats["core_glow"]=make_pbr.call(Color("#6cff5e"), 0.12, 0.22, 0.85, null, 0.0, Color("#6cff5e"), 2.4)
	_gendo_mats["canopy_amber"]=make_pbr.call(Color("#ffad3b"), 0.14, 0.18, 0.88, null, 0.0, Color("#ff9c2a"), 1.9)
	_gendo_mats["crimson_eye"]=make_pbr.call(Color("#ff3558"), 0.12, 0.18, 0.88, null, 0.0, Color("#ff3558"), 2.6)
	return _gendo_mats


static func make_gendo_mech()->Node3D:
	var gmats:=_get_gendo_mats()
	var dark:=Color("#1e2629")
	var armor:=Color("#38443a")
	var hazard:=Color("#f5a342")
	var core_glow:=Color("#6cff5e")
	var canopy_amber:=Color("#ff9c2a")
	var crimson_eye:=Color("#ff3558")
	var c2k:={
		dark: "dark",
		armor: "armor",
		STEEL: "steel",
		TIRE: "boot",
		hazard: "hazard",
		core_glow: "core_glow",
		canopy_amber: "canopy_amber",
		crimson_eye: "crimson_eye",
	}
	var hip_y:=1.85
	var knee_y:=1.08

	var root:=Node3D.new()
	root.name="Model"

	var pelvis_mi:=MeshInstance3D.new()
	pelvis_mi.name="Pelvis"
	pelvis_mi.position=Vector3(0.0, hip_y, 0.0)
	var pk_key:="gendo_mech_pelvis_v2"
	if not mesh_cache.has(pk_key):
		var kp:=Kit.new()
		kp.box(0.0, 0.0, 0.0, 1.24, 0.34, 0.68, STEEL)
		kp.box(0.0, -0.04, 0.35, 0.52, 0.24, 0.14, hazard)
		mesh_cache[pk_key]=kp.finish_multi_mesh(gmats, c2k)
	pelvis_mi.mesh=mesh_cache[pk_key]
	root.add_child(pelvis_mi)

	var torso_mi:=MeshInstance3D.new()
	torso_mi.name="Torso"
	torso_mi.position=Vector3.ZERO
	var tk_key:="gendo_mech_torso_v2"
	if not mesh_cache.has(tk_key):
		var kt:=Kit.new()
		kt.round_(0.0, 2.38-hip_y, 0.02, 1.26, 0.88, 0.80, dark, "bevel")
		kt.box(0.0, 2.40-hip_y, 0.42, 0.78, 0.54, 0.16, armor)
		# Translucent-look amber cockpit canopy + glowing RKN reactor core
		kt.round_(0.0, 2.66-hip_y, 0.48, 0.48, 0.24, 0.14, canopy_amber)
		kt.round_(0.0, 2.34-hip_y, 0.50, 0.28, 0.28, 0.10, core_glow)
		# Heavy rear reactor spine
		kt.box(0.0, 2.48-hip_y, -0.56, 0.88, 0.84, 0.46, armor)
		kt.box(0.0, 2.58-hip_y, -0.80, 0.52, 0.42, 0.08, hazard)
		for side:int in [-1, 1]:
			var sh:=side*0.86
			# Tall EVA-01 shoulder pylons with orange BTI hazard bands
			kt.add("box", Vector3(sh, 3.04-hip_y, -0.04), Vector3(0.32, 1.28, 0.56), armor, Vector3(0.0, 0.0, side*-0.16))
			kt.box(sh, 3.58-hip_y, 0.02, 0.28, 0.24, 0.50, hazard)
			kt.link(Vector3(side*0.72, 2.46-hip_y, 0.04), Vector3(side*0.98, 1.88-hip_y, 0.20), 0.28, 0.30, STEEL)
			if side == 1:
				# Left arm (engine +X / viewer-right depending yaw): heavy RKN Rail-Beam Cannon
				kt.box(side*1.00, 1.80-hip_y, 0.56, 0.34, 0.36, 1.28, dark)
				kt.box(side*1.00, 1.84-hip_y, 1.18, 0.18, 0.18, 0.62, core_glow)
			else:
				# Right arm: heavy BTI Stamp-Hammer / hydraulic pincer claw
				kt.box(side*1.00, 1.80-hip_y, 0.48, 0.36, 0.38, 1.02, hazard)
				kt.box(side*1.00, 1.82-hip_y, 1.04, 0.42, 0.28, 0.32, STEEL)
		mesh_cache[tk_key]=kt.finish_multi_mesh(gmats, c2k)
	torso_mi.mesh=mesh_cache[tk_key]
	pelvis_mi.add_child(torso_mi)

	var head_mi:=MeshInstance3D.new()
	head_mi.name="Head"
	head_mi.position=Vector3(0.0, 2.98-hip_y, 0.06)
	var hk_key:="gendo_mech_head_v2"
	if not mesh_cache.has(hk_key):
		var kh:=Kit.new()
		kh.round_(0.0, 0.12, 0.0, 0.58, 0.52, 0.60, armor, "bevel")
		kh.box(0.0, -0.02, 0.28, 0.44, 0.20, 0.10, dark)
		# Asymmetric Gendo glasses visor: right lens amber-orange, left lens cracked crimson/green cyber-optic
		kh.box(-0.12, 0.14, 0.32, 0.18, 0.11, 0.08, canopy_amber)
		kh.box(0.12, 0.14, 0.32, 0.18, 0.11, 0.08, core_glow)
		kh.box(0.12, 0.14, 0.35, 0.09, 0.09, 0.05, crimson_eye)
		kh.add("box", Vector3(0.0, 0.46, 0.22), Vector3(0.10, 0.44, 0.18), hazard, Vector3(-0.35, 0.0, 0.0))
		mesh_cache[hk_key]=kh.finish_multi_mesh(gmats, c2k)
	head_mi.mesh=mesh_cache[hk_key]
	torso_mi.add_child(head_mi)

	var thigh_key:="gendo_mech_thigh_v2"
	if not mesh_cache.has(thigh_key):
		var kl:=Kit.new()
		kl.link(Vector3(0.0, knee_y-hip_y, -0.02), Vector3(0.0, 0.0, 0.0), 0.42, 0.44, armor)
		kl.round_(0.0, knee_y-hip_y, 0.04, 0.40, 0.34, 0.40, hazard)
		mesh_cache[thigh_key]=kl.finish_multi_mesh(gmats, c2k)

	var shin_key:="gendo_mech_shin_v2"
	if not mesh_cache.has(shin_key):
		var ks:=Kit.new()
		ks.box(0.0, 0.16-knee_y, 0.08, 0.48, 0.30, 0.82, TIRE)
		ks.link(Vector3(0.0, 0.32-knee_y, 0.0), Vector3(0.0, 0.0, -0.04), 0.36, 0.40, dark)
		mesh_cache[shin_key]=ks.finish_multi_mesh(gmats, c2k)

	for s_i:int in 2:
		var side_sign:float=1.0 if s_i==0 else -1.0
		var suffix:="L" if s_i==0 else "R"
		var leg_mi:=MeshInstance3D.new()
		leg_mi.name="Leg"+suffix
		leg_mi.position=Vector3(side_sign*0.54, 0.0, 0.0)
		leg_mi.mesh=mesh_cache[thigh_key]
		pelvis_mi.add_child(leg_mi)

		var shin_mi:=MeshInstance3D.new()
		shin_mi.name="Shin"+suffix
		shin_mi.position=Vector3(0.0, knee_y-hip_y, 0.0)
		shin_mi.mesh=mesh_cache[shin_key]
		leg_mi.add_child(shin_mi)

	var hmat:=StandardMaterial3D.new()
	hmat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.albedo_color=core_glow
	hmat.emission_enabled=true
	hmat.emission=core_glow
	hmat.emission_energy_multiplier=1.8
	var ht:=TorusMesh.new()
	ht.inner_radius=1.32
	ht.outer_radius=1.46
	ht.rings=28
	ht.ring_segments=6
	var hmi:=MeshInstance3D.new()
	hmi.name="UberHaloRing"
	hmi.mesh=ht
	hmi.material_override=hmat
	hmi.position=Vector3(0.0, 0.08, 0.0)
	hmi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(hmi)

	var aura:=OmniLight3D.new()
	aura.name="BossAuraLight"
	aura.light_color=core_glow
	aura.omni_range=10.0
	aura.light_energy=1.1
	aura.position=Vector3(0.0, 2.5, 0.4)
	root.add_child(aura)

	return root


static func _make_eva_mech(cslot:int)->Node3D:
	if finish==null:
		finish=StandardMaterial3D.new()
		finish.vertex_color_use_as_albedo=true
		finish.vertex_color_is_srgb=true
		finish.roughness=0.82
	var dark:=Base.SEA if cslot==0 else Base.OXIDE
	var color:=Base.MINT if cslot==0 else Base.SAFFRON
	var trim:=Base.FOAM if cslot==0 else Base.RATION
	var hip_y:=1.46
	var knee_y:=0.88

	var root:=Node3D.new()
	root.name="Model"

	var pelvis_mi:=MeshInstance3D.new()
	pelvis_mi.name="Pelvis"
	pelvis_mi.position=Vector3(0.0, hip_y, 0.0)
	var pk_key:="eva_mech_pelvis_%d"%cslot
	if not mesh_cache.has(pk_key):
		var kp:=Kit.new()
		kp.box(0.0, 0.0, 0.0, 0.96, 0.26, 0.54, STEEL)
		mesh_cache[pk_key]=kp.finish_mesh(finish)
	pelvis_mi.mesh=mesh_cache[pk_key]
	root.add_child(pelvis_mi)

	var torso_mi:=MeshInstance3D.new()
	torso_mi.name="Torso"
	torso_mi.position=Vector3.ZERO
	var tk_key:="eva_mech_torso_%d"%cslot
	if not mesh_cache.has(tk_key):
		var kt:=Kit.new()
		kt.round_(0.0, 1.88-hip_y, 0.02, 0.94, 0.68, 0.62, dark, "bevel")
		kt.box(0.0, 1.94-hip_y, 0.31, 0.56, 0.38, 0.12, color)
		kt.round_(0.0, 1.94-hip_y, 0.36, 0.24, 0.24, 0.10, Color("#4ef2e0"))
		kt.box(0.0, 1.96-hip_y, -0.46, 0.72, 0.68, 0.38, color)
		kt.box(0.0, 2.02-hip_y, -0.66, 0.46, 0.34, 0.06, Color("#ffd166"))
		for side:int in [-1, 1]:
			var sh:=side*0.68
			kt.add("box", Vector3(sh, 2.38-hip_y, -0.04), Vector3(0.24, 0.96, 0.44), color, Vector3(0.0, 0.0, side*-0.14))
			kt.box(sh, 2.86-hip_y, 0.02, 0.20, 0.18, 0.40, trim)
			kt.link(Vector3(side*0.56, 1.96-hip_y, 0.02), Vector3(side*0.74, 1.48-hip_y, 0.16), 0.22, 0.24, STEEL)
			kt.box(side*0.76, 1.42-hip_y, 0.42, 0.24, 0.26, 0.92, EDGE)
			kt.box(side*0.76, 1.45-hip_y, 0.88, 0.12, 0.12, 0.42, Color("#4ef2e0"))
		kt.round_(0.0, 2.40-hip_y, 0.04, 0.46, 0.42, 0.48, color, "bevel")
		kt.box(0.0, 2.41-hip_y, 0.27, 0.36, 0.11, 0.08, Color("#7efce6"))
		kt.add("box", Vector3(0.0, 2.66-hip_y, 0.18), Vector3(0.08, 0.34, 0.14), trim, Vector3(-0.35, 0.0, 0.0))
		mesh_cache[tk_key]=kt.finish_mesh(finish)
	torso_mi.mesh=mesh_cache[tk_key]
	pelvis_mi.add_child(torso_mi)

	var thigh_key:="eva_mech_thigh_%d"%cslot
	if not mesh_cache.has(thigh_key):
		var kl:=Kit.new()
		kl.link(Vector3(0.0, knee_y-hip_y, -0.02), Vector3(0.0, 0.0, 0.0), 0.32, 0.34, color)
		kl.round_(0.0, knee_y-hip_y, 0.02, 0.32, 0.26, 0.32, EDGE)
		mesh_cache[thigh_key]=kl.finish_mesh(finish)

	var shin_key:="eva_mech_shin_%d"%cslot
	if not mesh_cache.has(shin_key):
		var ks:=Kit.new()
		ks.box(0.0, 0.12-knee_y, 0.06, 0.38, 0.24, 0.64, TIRE)
		ks.link(Vector3(0.0, 0.24-knee_y, 0.0), Vector3(0.0, 0.0, -0.04), 0.28, 0.30, dark)
		mesh_cache[shin_key]=ks.finish_mesh(finish)

	for s_i:int in 2:
		var side_sign:float=1.0 if s_i==0 else -1.0
		var suffix:="L" if s_i==0 else "R"
		var leg_mi:=MeshInstance3D.new()
		leg_mi.name="Leg"+suffix
		leg_mi.position=Vector3(side_sign*0.42, 0.0, 0.0)
		leg_mi.mesh=mesh_cache[thigh_key]
		pelvis_mi.add_child(leg_mi)

		var shin_mi:=MeshInstance3D.new()
		shin_mi.name="Shin"+suffix
		shin_mi.position=Vector3(0.0, knee_y-hip_y, 0.0)
		shin_mi.mesh=mesh_cache[shin_key]
		leg_mi.add_child(shin_mi)

	return root
