import sys
sys.path.insert(0, r'C:\Users\Simfony\Desktop\ms\art_src\pvp')
from patch1_lib import load, save, apply, D

# ------------------------------------------------------------ base_economy.gd
apply('base_economy.gd', [
    ('func faction_for(team: int) -> int:\n\treturn team_factions[clampi(team, 0, 1)]\n',
     'func faction_for(team: int) -> int:\n\treturn team_factions[clampi(team, 0, 1)]\n\n\nfunc color_for(team: int) -> int:\n\tvar f: int = faction_for(team)\n\tif team == 1 and team_factions[0] == team_factions[1]:\n\t\treturn 1 - f\n\treturn f\n'),
])

# ------------------------------------------------------------ base_models.gd
s, c = load(D + 'base_models.gd')
a = s.index('static func _remap_zoomer_color')
b = s.index('static func _add_chimney_smoke')
new_recolor = '''static func _remap_color(c: Color, is_linear: bool, src_faction: int, color_slot: int) -> Color:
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
	var cslot: int = src_faction if color_slot < 0 else clampi(color_slot, 0, 1)
	var do_recolor: bool = src_faction == 0 or cslot != src_faction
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
				if smat.emission_enabled:
					smat.emission_energy_multiplier = maxf(smat.emission_energy_multiplier, 2.35)
				elif smat.albedo_color.b > smat.albedo_color.r * 1.15 and smat.albedo_color.get_luminance() < 0.28:
					smat.roughness = 0.12
					smat.metallic = 0.52
					smat.metallic_specular = 0.88
				else:
					smat.roughness = clampf(smat.roughness * 0.72, 0.22, 0.58)
					smat.metallic = maxf(smat.metallic, 0.38)
					smat.metallic_specular = 0.78


'''
s = s[:a] + new_recolor + s[b:]
def brep(o, n):
    global s
    assert o in s, o[:80]
    s = s.replace(o, n, 1)
brep('static func _load_glb(path: String, zoomer_blue: bool = false) -> Node3D:\n\tif not _glb_cache.has(path):\n\t\t_glb_cache[path] = load(path)\n\tvar scene: PackedScene = _glb_cache[path] as PackedScene\n\tif scene == null:\n\t\treturn null\n\tvar inst := scene.instantiate() as Node3D\n\t_polish_glb(inst, zoomer_blue)\n\treturn inst',
     'static func _load_glb(path: String, src_faction: int = 1, color_slot: int = -1) -> Node3D:\n\tif not _glb_cache.has(path):\n\t\t_glb_cache[path] = load(path)\n\tvar scene: PackedScene = _glb_cache[path] as PackedScene\n\tif scene == null:\n\t\treturn null\n\tvar inst := scene.instantiate() as Node3D\n\t_polish_glb(inst, src_faction, color_slot)\n\treturn inst')
brep('static func building(kind:String,faction:int,size:Vector2i)->Node3D:\n\tvar root:=Node3D.new()\n\troot.name=kind.capitalize()\n\tvar order:=faction==1\n\tvar f:=1 if order else 0\n',
     'static func building(kind:String,faction:int,size:Vector2i,color_slot:int=-1)->Node3D:\n\tvar root:=Node3D.new()\n\troot.name=kind.capitalize()\n\tvar f:=1 if faction==1 else 0\n\tvar cslot:int=f if color_slot<0 else clampi(color_slot,0,1)\n\tvar order:=cslot==1\n')
for bkind in ['yard', 'generator', 'refinery', 'barracks', 'factory']:
    brep('_load_glb("res://assets/models/%s_%%d.glb" %% f, not order)' % bkind, '_load_glb("res://assets/models/%s_%%d.glb" %% f, f, cslot)' % bkind)
brep('var base_glb:=_load_glb("res://assets/models/turret_base_%d.glb" % f, not order)\n\t\t\tvar head_glb:=_load_glb("res://assets/models/turret_head_%d.glb" % f, not order)',
     'var base_glb:=_load_glb("res://assets/models/turret_base_%d.glb" % f, f, cslot)\n\t\t\tvar head_glb:=_load_glb("res://assets/models/turret_head_%d.glb" % f, f, cslot)')
brep('static func harvester(faction:int)->Node3D:\n\tvar key := 1 if faction == 1 else 0\n\tif not _harvester_cache.has(key):\n\t\t_harvester_cache[key] = load("res://assets/models/harvester_%d.glb" % key)\n\tvar scene: PackedScene = _harvester_cache[key] as PackedScene\n\tif scene != null:\n\t\tvar inst := scene.instantiate() as Node3D\n\t\t_polish_glb(inst, key == 0)\n\t\tinst.name = "Harvester"\n\t\treturn inst\n\tvar n:=Node3D.new()\n\tn.name="Harvester"\n\tvar order:=faction==1',
     'static func harvester(faction:int, color_slot:int=-1)->Node3D:\n\tvar key := 1 if faction == 1 else 0\n\tvar cslot := key if color_slot < 0 else clampi(color_slot, 0, 1)\n\tif not _harvester_cache.has(key):\n\t\t_harvester_cache[key] = load("res://assets/models/harvester_%d.glb" % key)\n\tvar scene: PackedScene = _harvester_cache[key] as PackedScene\n\tif scene != null:\n\t\tvar inst := scene.instantiate() as Node3D\n\t\t_polish_glb(inst, key, cslot)\n\t\tinst.name = "Harvester"\n\t\treturn inst\n\tvar n:=Node3D.new()\n\tn.name="Harvester"\n\tvar order:=cslot==1')
save(D + 'base_models.gd', s, c)

# ------------------------------------------------------------ unit_models.gd
apply('unit_models.gd', [
    ('static func _polish_glb(node:Node3D, zoomer_blue:bool=false)->void:\n\tvar queue:Array[Node]=[node]\n\twhile not queue.is_empty():\n\t\tvar cur:Node=queue.pop_back()\n\t\tfor ch in cur.get_children():\n\t\t\tqueue.append(ch)\n\t\tif cur is MeshInstance3D:\n\t\t\tvar mi:MeshInstance3D=cur as MeshInstance3D\n\t\t\tif zoomer_blue and mi.mesh!=null:\n\t\t\t\tmi.mesh=Base._recolor_zoomer_mesh(mi.mesh)',
     'static func _polish_glb(node:Node3D, src_faction:int=1, color_slot:int=-1)->void:\n\tvar cslot:int=src_faction if color_slot<0 else clampi(color_slot,0,1)\n\tvar do_recolor:bool=src_faction==0 or cslot!=src_faction\n\tvar queue:Array[Node]=[node]\n\twhile not queue.is_empty():\n\t\tvar cur:Node=queue.pop_back()\n\t\tfor ch in cur.get_children():\n\t\t\tqueue.append(ch)\n\t\tif cur is MeshInstance3D:\n\t\t\tvar mi:MeshInstance3D=cur as MeshInstance3D\n\t\t\tif do_recolor and mi.mesh!=null:\n\t\t\t\tmi.mesh=Base._recolor_mesh(mi.mesh,src_faction,cslot)'),
    ('static func make(kind:String,faction:int)->Node3D:\n\tif GLB_PATHS.has(kind):\n\t\tif not glb_cache.has(kind):\n\t\t\tglb_cache[kind]=load(GLB_PATHS[kind])\n\t\tvar scene:PackedScene=glb_cache[kind] as PackedScene\n\t\tif scene!=null:\n\t\t\tvar inst:=scene.instantiate() as Node3D\n\t\t\tvar zoomer_blue:=(faction==0) or (kind in ["scout","drone","streamer","buggy","neuro","carrier"])\n\t\t\t_polish_glb(inst, zoomer_blue)\n\t\t\tinst.name="Model"\n\t\t\treturn inst\n\tvar key:="%s_%d"%[kind,faction]\n\tif not mesh_cache.has(key):\n\t\tvar k:=Kit.new()\n\t\tvar dark:=Base.SEA if faction==0 else Base.OXIDE\n\t\tvar color:=Base.MINT if faction==0 else Base.SAFFRON\n\t\tvar trim:=Base.FOAM if faction==0 else Base.RATION',
     'static func make(kind:String,faction:int,color_slot:int=-1)->Node3D:\n\tvar cslot:int=faction if color_slot<0 else clampi(color_slot,0,1)\n\tif GLB_PATHS.has(kind):\n\t\tif not glb_cache.has(kind):\n\t\t\tglb_cache[kind]=load(GLB_PATHS[kind])\n\t\tvar scene:PackedScene=glb_cache[kind] as PackedScene\n\t\tif scene!=null:\n\t\t\tvar inst:=scene.instantiate() as Node3D\n\t\t\tvar src_f:int=0 if (kind in ["scout","drone","streamer","buggy","neuro","carrier"]) else 1\n\t\t\t_polish_glb(inst, src_f, cslot)\n\t\t\tinst.name="Model"\n\t\t\treturn inst\n\tvar key:="%s_%d_%d"%[kind,faction,cslot]\n\tif not mesh_cache.has(key):\n\t\tvar k:=Kit.new()\n\t\tvar dark:=Base.SEA if cslot==0 else Base.OXIDE\n\t\tvar color:=Base.MINT if cslot==0 else Base.SAFFRON\n\t\tvar trim:=Base.FOAM if cslot==0 else Base.RATION'),
])

# ------------------------------------------------------------ vehicle_lights.gd
apply('vehicle_lights.gd', [
    ('static func attach_unit(body: Node3D, model: Node3D, kind: String, faction: int) -> Dictionary:\n\tvar profile_key := kind\n\tif kind == "harvester":\n\t\tprofile_key = "harvester_%d" % (1 if faction == 1 else 0)\n\tif not SPECS.has(profile_key):\n\t\treturn {}\n\tvar cache_key := "%s_%d" % [profile_key, faction]\n\t_ensure_profile(cache_key, SPECS[profile_key], faction)',
     'static func attach_unit(body: Node3D, model: Node3D, kind: String, faction: int, color_slot: int = -1) -> Dictionary:\n\tvar cslot: int = faction if color_slot < 0 else clampi(color_slot, 0, 1)\n\tvar profile_key := kind\n\tif kind == "harvester":\n\t\tprofile_key = "harvester_%d" % (1 if faction == 1 else 0)\n\tif not SPECS.has(profile_key):\n\t\treturn {}\n\tvar cache_key := "%s_%d" % [profile_key, cslot]\n\t_ensure_profile(cache_key, SPECS[profile_key], cslot)'),
])

# ------------------------------------------------------------ base_world.gd
apply('base_world.gd', [
    ('\tfor id: int in structures.keys():\n\t\tif not economy.buildings.has(id) or structures[id].faction != economy.buildings[id].faction:\n\t\t\t_retire(structures,id)\n\tfor id: int in vehicles.keys():\n\t\tif not economy.harvesters.has(id) or vehicles[id].faction != economy.harvesters[id].faction:\n\t\t\t_retire(vehicles,id)',
     '\tfor id: int in structures.keys():\n\t\tif not economy.buildings.has(id) or structures[id].faction != economy.buildings[id].faction or int(structures[id].get("color_slot", -1)) != economy.color_for(int(economy.buildings[id].team)):\n\t\t\t_retire(structures,id)\n\tfor id: int in vehicles.keys():\n\t\tif not economy.harvesters.has(id) or vehicles[id].faction != economy.harvesters[id].faction or int(vehicles[id].get("color_slot", -1)) != economy.color_for(int(economy.harvesters[id].team)):\n\t\t\t_retire(vehicles,id)'),
    ('\t\t\tvar model := Models.building(b.kind, b.faction, size)\n\t\t\tmodel.name = "Model"\n\t\t\tbody.add_child(model)\n\t\t\tadd_child(body)\n\t\t\tvar head_node := model.get_node_or_null("Head") as Node3D\n\t\t\tvar t_lights := VehicleLights.attach_turret(head_node, int(b.faction)) if b.kind == "turret" else {}\n\t\t\tstructures[b.id] = {"body":body, "model":model, "faction":b.faction, "pool":night_pool,',
     '\t\t\tvar cslot: int = economy.color_for(int(b.team))\n\t\t\tvar model := Models.building(b.kind, b.faction, size, cslot)\n\t\t\tmodel.name = "Model"\n\t\t\tbody.add_child(model)\n\t\t\tadd_child(body)\n\t\t\tvar head_node := model.get_node_or_null("Head") as Node3D\n\t\t\tvar t_lights := VehicleLights.attach_turret(head_node, cslot) if b.kind == "turret" else {}\n\t\t\tstructures[b.id] = {"body":body, "model":model, "faction":b.faction, "color_slot":cslot, "pool":night_pool,'),
    ('\t\t\tvar model := Models.harvester(h.faction)\n\t\t\tmodel.name = "Model"\n\t\t\tbody.add_child(model)\n\t\t\tvar lights := VehicleLights.attach_unit(body, model, "harvester", int(h.faction))\n\t\t\tadd_child(body)\n\t\t\tvehicles[h.id] = {"body":body, "model":model, "faction":h.faction, "cargo":model.find_child("Cargo",true,false),',
     '\t\t\tvar hcslot: int = economy.color_for(int(h.team))\n\t\t\tvar model := Models.harvester(h.faction, hcslot)\n\t\t\tmodel.name = "Model"\n\t\t\tbody.add_child(model)\n\t\t\tvar lights := VehicleLights.attach_unit(body, model, "harvester", int(h.faction), hcslot)\n\t\t\tadd_child(body)\n\t\t\tvehicles[h.id] = {"body":body, "model":model, "faction":h.faction, "color_slot":hcslot, "cargo":model.find_child("Cargo",true,false),'),
    ('\t\tghost = Models.building(kind,economy.faction,size)', '\t\tghost = Models.building(kind,economy.faction,size,economy.color_for(economy.local_team))'),
])

# ------------------------------------------------------------ combat_world.gd
apply('combat_world.gd', [
    ('\tvar model:=Models.make(unit.kind,unit.faction)\n\tbody.add_child(model)\n\tvar ring:=_ring(unit.kind)\n\tbody.add_child(ring)\n\tvar lights:=VehicleLights.attach_unit(body,model,unit.kind,int(unit.faction))\n\treturn {"body":body,"model":model,"ring":ring,"proj":lights.get("proj"),"vol":lights.get("vol"),\n\t\t"phase":float(int(unit.id)%9)*0.41,"team":unit.team,"faction":unit.faction,"kind":unit.kind,',
     '\tvar cslot:int=int(sim.economy.color_for(int(unit.team)))\n\tvar model:=Models.make(unit.kind,unit.faction,cslot)\n\tbody.add_child(model)\n\tvar ring:=_ring(unit.kind)\n\tbody.add_child(ring)\n\tvar lights:=VehicleLights.attach_unit(body,model,unit.kind,int(unit.faction),cslot)\n\treturn {"body":body,"model":model,"ring":ring,"proj":lights.get("proj"),"vol":lights.get("vol"),\n\t\t"phase":float(int(unit.id)%9)*0.41,"team":unit.team,"faction":unit.faction,"color_slot":cslot,"kind":unit.kind,'),
    ('\t\tif views.has(id) and (unit.kind!=views[id].kind or unit.faction!=views[id].faction):',
     '\t\tif views.has(id) and (unit.kind!=views[id].kind or unit.faction!=views[id].faction or int(views[id].get("color_slot",-1))!=int(sim.economy.color_for(int(unit.team)))):'),
])

# ------------------------------------------------------------ combat_sim.gd
apply('combat_sim.gd', [
    ('\t\t\tfired.emit(muzzle,hit,"repair",u.faction)', '\t\t\tfired.emit(muzzle,hit,"repair",economy.color_for(int(u.team)))'),
    ('\t\t\tfired.emit(muzzle,hit,"capture",u.faction)', '\t\t\tfired.emit(muzzle,hit,"capture",economy.color_for(int(u.team)))'),
    ('\t\tfired.emit(muzzle,hit,d.weapon,u.faction)', '\t\tfired.emit(muzzle,hit,d.weapon,economy.color_for(int(u.team)))'),
    ('\t\tinfantry_blasted.emit(hit_pos, b_dir, int(t.faction))', '\t\tinfantry_blasted.emit(hit_pos, b_dir, economy.color_for(int(t.team)))'),
    ('\t\tfired.emit(at+Vector3.UP*1.65,target+Vector3.UP*0.9,"shell",b.faction)', '\t\tfired.emit(at+Vector3.UP*1.65,target+Vector3.UP*0.9,"shell",economy.color_for(int(b.team)))'),
])
print('colors ok')
