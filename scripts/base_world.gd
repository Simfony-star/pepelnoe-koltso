extends Node3D

const Grid = preload("res://scripts/district_grid.gd")
const Economy = preload("res://scripts/base_economy.gd")
const Models = preload("res://scripts/base_models.gd")
const DayNight = preload("res://scripts/day_night.gd")
const VehicleLights = preload("res://scripts/vehicle_lights.gd")
const ContactAO = preload("res://scripts/contact_ao.gdshader")
const HEIGHT := {"yard": 3.2, "generator": 2.4, "refinery": 3.0, "barracks": 1.8, "factory": 2.8, "turret": 1.7, "wall": 0.95, "jammer": 3.5, "sound_stage": 3.2, "metro_feeder": 3.4, "proxy_core": 5.2, "gost_breaker": 5.0}
# Working smoke leaves the top of the chimney, model space of assets/models/<kind>_<faction>.glb
# (Godot axes: Y up, Blender Y is -Z). Measured on the vertices: 0.05 m above the pipe mouth, on its axis.
const CHIMNEY := {
	"refinery": {0: Vector3(-0.6, 2.83, -0.8), 1: Vector3(-0.6, 2.83, -0.8)},
	"factory": {0: Vector3(-0.6, 2.95, -0.935), 1: Vector3(-0.6, 3.35, -0.8)},
	"generator": {0: Vector3(-0.6, 2.57, -0.8), 1: Vector3(-0.6, 2.65, -0.8)},
}

var grid: Grid
var economy: Economy
var structures: Dictionary = {}
var vehicles: Dictionary = {}
var pavement: Dictionary = {}
var ore_lights: Dictionary = {}
var spent_cells: Dictionary = {}
var low_cells: Dictionary = {}
var ore_initial: Dictionary = {}
var lamps: MultiMesh
var ore_halos: MultiMesh
var ore_halo_indices: Dictionary = {}
var ghost: Node3D
var ghost_kind := ""
var ghost_valid := false
var ghost_meshes: Array[Node] = []
var green: StandardMaterial3D
var red: StandardMaterial3D
var green_edge: StandardMaterial3D
var red_edge: StandardMaterial3D
var ghost_border: Node3D
var ghost_border_bars: Array[MeshInstance3D] = []
var outline := Node3D.new()
var range_ring: MeshInstance3D
var ability_ring: MeshInstance3D
var ability_ring_mat: StandardMaterial3D
var crate_nodes: Dictionary = {}
var crate_scene: PackedScene
var crate_scenes: Dictionary = {}
var mine_nodes: Dictionary = {}
var bridge_blocks: Dictionary = {}
var shadow_rect_mat: ShaderMaterial
var shadow_round_mat: ShaderMaterial
var base_pool_mat: ShaderMaterial
var fog:Node
var interpolate_remote:=false
var fx:Node
var _slab_revision:=-1
var _slab_count:=-1
var _known_slabs:={}

func bind_fx(effects:Node)->void:
	fx=effects

func trigger_building_hit(building_id: int, intensity: float = 1.0) -> void:
	if not structures.has(building_id):
		return
	var view: Dictionary = structures[building_id]
	view["hit_shake"] = maxf(float(view.get("hit_shake", 0.0)), clampf(intensity, 0.35, 1.0))
	if view.body.visible and is_instance_valid(fx):
		fx.build_sparks(view.body.position + Vector3.UP * 0.8, 0.9)
		fx.spawn_armor_hit(view.body.position + Vector3.UP * 1.0, Vector3.ZERO, intensity >= 0.7)


func trigger_harvester_hit(harv_id: int, intensity: float = 0.8) -> void:
	if not vehicles.has(harv_id):
		return
	var view: Dictionary = vehicles[harv_id]
	var imp := clampf(intensity, 0.35, 1.0) * 3.2
	view["pitch_v"] = float(view.get("pitch_v", 0.0)) + imp
	view["roll_v"] = float(view.get("roll_v", 0.0)) + imp * 0.85
	if view.body.visible and is_instance_valid(fx):
		fx.spawn_armor_hit(view.body.position + Vector3.UP * 0.8, Vector3.ZERO, intensity >= 0.7)


func turret_fired(origin:Vector3)->void:
	var best_id:=-1
	var best_d2:=4.5
	for id:int in structures:
		var view:Dictionary=structures[id]
		if not is_instance_valid(view.get("barrel")):continue
		var d2:float=view.body.position.distance_squared_to(Vector3(origin.x,0.0,origin.z))
		if d2<best_d2:
			best_d2=d2
			best_id=id
	if best_id>=0:
		structures[best_id].recoil=1.0

func _process(dt:float)->void:
	if not is_instance_valid(economy):return
	for id:int in structures:
		var view:Dictionary=structures[id]
		var b:Dictionary=economy.buildings.get(id,{})
		if b.is_empty():continue
		var barrel:Node3D=view.get("barrel")
		if is_instance_valid(barrel):
			view.recoil=maxf(0.0,float(view.recoil)-dt*5.5)
			barrel.position.z=0.13-float(view.recoil)*0.28
		if str(b.kind) in ["jammer", "sound_stage", "proxy_core", "metro_feeder", "gost_breaker"]:
			var is_feeder := str(b.kind) == "metro_feeder"
			var jhead:Node3D=view.get("head")
			if is_instance_valid(jhead):
				jhead.rotation.y+=dt*1.85
			var jwave:Node3D=view.get("jwave")
			var jt:float=float(view.get("jwave_t",0.0))+dt
			view["jwave_t"]=jt
			if is_instance_valid(jwave):
				var phase:float=fmod(jt,2.0)*0.5
				var jrad:float=lerpf(0.55,1.95 if is_feeder else 2.6,phase)
				jwave.scale=Vector3(jrad,lerpf(0.9,0.25,phase),jrad)
				jwave.position.y=(2.25 if is_feeder else 3.15)+phase*(0.32 if is_feeder else 0.45)
			if is_instance_valid(view.get("beacon")):
				var b_sc:float=1.06+0.22*sin(jt*5.0)
				(view.beacon as Node3D).scale=Vector3(0.30*b_sc,0.32*b_sc,0.30*b_sc)
		var hs:float=float(view.get("hit_shake",0.0))
		if hs>0.005:
			hs=maxf(0.0,hs-dt*4.5)
			view["hit_shake"]=hs
			var bmodel:Node3D=view.get("model")
			if is_instance_valid(bmodel):
				if hs<=0.005:
					bmodel.position.x=0.0
					bmodel.position.z=0.0
				else:
					var t_s:=float(Time.get_ticks_msec())*0.055
					bmodel.position.x=sin(t_s)*hs*0.14
					bmodel.position.z=cos(t_s*1.3)*hs*0.14
		if not view.body.visible or not is_instance_valid(fx):continue
		view.smoke_cd=maxf(0.0,float(view.smoke_cd)-dt)
		view.build_cd=maxf(0.0,float(view.build_cd)-dt)
		if not b.ready and float(b.progress)<0.999:
			if float(view.build_cd)<=0.0:
				var ext:float=maxf(float(b.rect.size.x),float(b.rect.size.y))*0.75
				fx.build_sparks(view.body.position,ext)
				view.build_cd=0.22
		elif float(b.max_hp)>0.0:
			var ratio:=float(b.hp)/float(b.max_hp)
			if ratio<0.5 and float(view.smoke_cd)<=0.0:
				var critical:=ratio<0.25
				var top_y:float=float(HEIGHT.get(b.kind,2.0))*0.72
				var roof_off := Vector3.ZERO
				if ratio < 0.30:
					var jt := float(Time.get_ticks_msec()) * 0.001
					roof_off = Vector3(sin(jt * 3.1 + float(id)) * 0.9, 0.0, cos(jt * 2.7 + float(id)) * 0.9)
				fx.damage_smoke(view.body.position+Vector3.UP*top_y+roof_off,critical)
				view.smoke_cd=0.24 if critical else 0.48
			elif b.ready and b.powered and b.kind in ["factory","refinery","generator","jammer"] and float(view.smoke_cd)<=0.0:
				var tops:Dictionary=CHIMNEY.get(b.kind,{})
				var vent:Vector3=Vector3(-1.15,1.35,-0.35) if str(b.kind)=="jammer" else tops.get(int(b.faction),Vector3(-0.6,float(HEIGHT.get(b.kind,2.4))+0.15,-0.8))
				fx.damage_smoke(view.body.position+vent,false)
				view.smoke_cd=1.50 if str(b.kind)=="jammer" else 1.35
	var sdt: float = minf(dt, 0.05)
	for id:int in vehicles:
		var view:Dictionary=vehicles[id]
		var h:Dictionary=economy.harvesters.get(id,{})
		if h.is_empty():continue
		var hmodel:Node3D=view.get("model")
		if is_instance_valid(hmodel):
			var hp:float=float(view.pitch)
			var hpv:float=float(view.pitch_v)
			hpv+=(-42.0*hp-7.6*hpv)*sdt
			hp=clampf(hp+hpv*sdt,-0.22,0.22)
			view.pitch=hp
			view.pitch_v=clampf(hpv,-4.5,4.5)
			var hr:float=float(view.roll)
			var hrv:float=float(view.roll_v)
			hrv+=(-42.0*hr-7.6*hrv)*sdt
			hr=clampf(hr+hrv*sdt,-0.22,0.22)
			view.roll=hr
			view.roll_v=clampf(hrv,-4.5,4.5)
			hmodel.rotation.x=hp
			hmodel.rotation.z=hr
		if not view.body.visible or not is_instance_valid(fx):continue
		view.dust_cd=maxf(0.0,float(view.dust_cd)-dt)
		view.work_cd=maxf(0.0,float(view.work_cd)-dt)
		view.smoke_cd=maxf(0.0,float(view.smoke_cd)-dt)
		if h.job == "demolish" and float(view.work_cd) <= 0.0:
			var front := Vector3(h.pos) + Vector3(sin(float(h.yaw)) * 0.95, 0.35, cos(float(h.yaw)) * 0.95)
			fx.harvest_fx(front)
			fx.build_sparks(front, 0.75)
			view.pitch_v = float(view.pitch_v) - 1.35
			view.work_cd = 0.24
		if float(h.max_hp)>0.0:
			var ratio:=float(h.hp)/float(h.max_hp)
			if ratio<0.5 and float(view.smoke_cd)<=0.0:
				fx.damage_smoke(view.body.position+Vector3.UP*1.05,ratio<0.25)
				view.smoke_cd=0.28 if ratio<0.25 else 0.55
	var now_s := Time.get_ticks_msec() * 0.001
	for cid: int in crate_nodes.keys():
		if not economy.crates.has(cid):
			var dead_node: Node3D = crate_nodes[cid].node
			dead_node.queue_free()
			crate_nodes.erase(cid)
			continue
		var entry: Dictionary = crate_nodes[cid]
		var cn: Node3D = entry.node
		var c: Dictionary = economy.crates[cid]
		cn.visible = fog == null or fog.cell_visible(c.cell)
		var dy: float = float(entry.drop_y)
		var dvy: float = float(entry.drop_vy)
		if dy > 0.001 or absf(dvy) > 0.05:
			dvy -= 28.0 * sdt
			dy += dvy * sdt
			if dy <= 0.0:
				dy = 0.0
				if not bool(entry.bounced):
					entry.bounced = true
					dvy = absf(dvy) * 0.34
					if cn.visible and is_instance_valid(fx):
						fx.dust(Vector3(c.pos), Vector3(0.6, 0.4, 0.0), true)
						fx.dust(Vector3(c.pos), Vector3(-0.6, 0.4, 0.0), true)
				else:
					dvy = 0.0
			entry.drop_y = dy
			entry.drop_vy = dvy
		var bob: float = 0.0 if dy > 0.02 else 0.14 + sin(now_s * 3.0 + float(cid)) * 0.10
		cn.position = Vector3(c.pos) + Vector3(0.0, dy + bob, 0.0)
		cn.rotation.y = now_s * 1.1 + float(cid)
		cn.rotation.z = sin(now_s * 7.5 + float(cid)) * 0.16 if dy > 0.05 else lerpf(cn.rotation.z, 0.0, clampf(dt * 8.0, 0.0, 1.0))
	for cid: int in economy.crates:
		if not crate_nodes.has(cid):
			var ckind := str(economy.crates[cid].get("kind", "credits"))
			var root := Node3D.new()
			root.name = "Crate_%d" % cid
			var c_scn: PackedScene = crate_scenes.get(ckind, crate_scenes.get("credits", crate_scene)) as PackedScene
			if c_scn != null:
				root.add_child(c_scn.instantiate())
			else:
				var fb := MeshInstance3D.new()
				fb.mesh = BoxMesh.new()
				root.add_child(fb)
			var halo := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(2.4, 2.4)
			var h_outer := Color("#3ce882") if ckind == "heal" else (Color("#4dd2ff") if ckind == "rank" else Color("#ffd152"))
			var h_core := Color("#d8ffea") if ckind == "heal" else (Color("#d8f6ff") if ckind == "rank" else Color("#fff6d6"))
			pm.material = VehicleLights.make_pool_material(h_outer, h_core, 9)
			halo.mesh = pm
			halo.position.y = 0.04
			halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(halo)
			add_child(root)
			crate_nodes[cid] = {"node": root, "drop_y": 13.5, "drop_vy": -2.0, "bounced": false}
	# Sync anti-tank mines
	for mc: Vector2i in mine_nodes.keys():
		if not economy.mines.has(mc):
			mine_nodes[mc].queue_free()
			mine_nodes.erase(mc)
	for mc: Vector2i in economy.mines:
		var m: Dictionary = economy.mines[mc]
		if not mine_nodes.has(mc):
			var mn := Models.building("mine", int(m.team), Vector2i.ONE)
			mn.position = Vector3(m.pos)
			add_child(mn)
			mine_nodes[mc] = mn
		mine_nodes[mc].visible = int(m.team) == economy.local_team
	# Sync broken bridge barricade spans
	for st: Dictionary in grid.bridge_state:
		var bi: int = int(st.idx)
		var is_b: bool = bool(st.broken)
		if is_b and not bridge_blocks.has(bi):
			var blk := Node3D.new()
			blk.name = "BrokenBridge_%d" % bi
			blk.position = Vector3(st.center)
			var deck := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(4.8, 0.35, 6.2)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("#1e1a19")
			mat.roughness = 0.95
			bm.material = mat
			deck.mesh = bm
			deck.position.y = 0.16
			blk.add_child(deck)
			for side_z: float in [-2.8, 2.8]:
				var warn := MeshInstance3D.new()
				var wm := BoxMesh.new()
				wm.size = Vector3(4.4, 0.45, 0.25)
				var wmat := StandardMaterial3D.new()
				wmat.albedo_color = Color("#ff5a36")
				wmat.emission_enabled = true
				wmat.emission = Color("#ff5a36")
				wmat.emission_energy_multiplier = 1.6
				wm.material = wmat
				warn.mesh = wm
				warn.position = Vector3(0.0, 0.42, side_z)
				blk.add_child(warn)
			add_child(blk)
			bridge_blocks[bi] = blk
		elif not is_b and bridge_blocks.has(bi):
			bridge_blocks[bi].queue_free()
			bridge_blocks.erase(bi)

func bind_fog(model:Node)->void:
	fog=model
	_known_slabs.clear()
	_slab_revision=-1
	_slab_count=-1
	if is_instance_valid(economy):sync()

func setup(map: Grid, model: Economy, light_ranges: Dictionary, lit_mesh: MultiMesh, halo_mesh: MultiMesh = null, halo_sites: Array = []) -> void:
	grid = map
	economy = model
	ore_lights = light_ranges
	lamps = lit_mesh
	ore_halos = halo_mesh
	spent_cells.clear()
	low_cells.clear()
	ore_initial.clear()
	ore_halo_indices.clear()
	for cell: Vector2i in ore_lights:
		ore_initial[cell] = maxi(1, int(economy.ore_left.get(cell, 250)))
	if ore_halos != null:
		for hs: Dictionary in halo_sites:
			var hcell: Vector2i = grid.world_to_cell(Vector3(hs.pos))
			if not ore_halo_indices.has(hcell):
				ore_halo_indices[hcell] = []
			var h_arr: Array = ore_halo_indices[hcell]
			for hi: int in range(int(hs.start), int(hs.start) + int(hs.count)):
				h_arr.append(hi)
	green = _ghost_material(Color(0.16, 0.82, 0.48, 0.42))
	red = _ghost_material(Color(0.88, 0.22, 0.18, 0.44))
	green_edge = _edge_material(Color("#45f29c"))
	red_edge = _edge_material(Color("#ff5247"))
	shadow_rect_mat = ShaderMaterial.new()
	shadow_rect_mat.shader = ContactAO
	shadow_rect_mat.render_priority = 2
	shadow_rect_mat.set_shader_parameter("rect_shape", true)
	shadow_rect_mat.set_shader_parameter("darkness", 0.58)
	shadow_round_mat = ShaderMaterial.new()
	shadow_round_mat.shader = ContactAO
	shadow_round_mat.render_priority = 2
	shadow_round_mat.set_shader_parameter("rect_shape", false)
	shadow_round_mat.set_shader_parameter("darkness", 0.56)
	base_pool_mat = VehicleLights.make_pool_material(Color("#ffd17d"), Color("#fff6db"), 7)
	_make_outline()
	_make_range_ring()
	_make_ability_ring()
	crate_scene = load("res://assets/models/supply_crate.glb") as PackedScene
	crate_scenes = {
		"credits": load("res://assets/models/supply_crate_credits.glb") as PackedScene,
		"heal": load("res://assets/models/supply_crate_heal.glb") as PackedScene,
		"rank": load("res://assets/models/supply_crate_rank.glb") as PackedScene,
	}
	sync()


func _make_ability_ring() -> void:
	if is_instance_valid(ability_ring): return
	var torus := TorusMesh.new()
	torus.outer_radius = 1.0
	torus.inner_radius = 0.94
	torus.rings = 48
	torus.ring_segments = 6
	ability_ring_mat = StandardMaterial3D.new()
	ability_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ability_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ability_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ability_ring_mat.albedo_color = Color(0.24, 0.68, 1.0, 0.82)
	torus.material = ability_ring_mat
	ability_ring = MeshInstance3D.new()
	ability_ring.name = "AbilityTargetRing"
	ability_ring.mesh = torus
	ability_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ability_ring.hide()
	add_child(ability_ring)


func show_ability_ring(pos: Vector3, radius: float, col: Color, show_: bool) -> void:
	if not is_instance_valid(ability_ring): return
	ability_ring.visible = show_
	if not show_: return
	ability_ring.position = Vector3(pos.x, 0.25, pos.z)
	ability_ring.scale = Vector3(radius, 0.35, radius)
	if ability_ring_mat != null:
		ability_ring_mat.albedo_color = Color(col.r, col.g, col.b, 0.82)

func _make_range_ring() -> void:
	if is_instance_valid(range_ring): return
	var torus := TorusMesh.new()
	torus.outer_radius = 10.6
	torus.inner_radius = 10.42
	torus.rings = 48
	torus.ring_segments = 6
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.38, 0.76, 1.0, 0.64)
	torus.material = m
	range_ring = MeshInstance3D.new()
	range_ring.name = "TurretRangeRing"
	range_ring.mesh = torus
	range_ring.scale.y = 0.25
	range_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	range_ring.hide()
	add_child(range_ring)

func _add_contact_shadow(parent: Node3D, w: float, d: float, with_pool: bool = false) -> MeshInstance3D:
	var pad := MeshInstance3D.new()
	pad.name = "ContactShadow"
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(w + 1.15, d + 1.15) if with_pool else Vector2(w + 1.05, d + 1.05)
	mesh.material = shadow_rect_mat if with_pool else shadow_round_mat
	pad.mesh = mesh
	pad.position.y = 0.032
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pad)
	if not with_pool:
		return null
	var pool := MeshInstance3D.new()
	pool.name = "NightPool"
	var disc := PlaneMesh.new()
	var span := maxf(w, d) * 1.65
	disc.size = Vector2(span, span)
	disc.material = base_pool_mat
	pool.mesh = disc
	pool.position.y = 0.145
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pool)
	return pool

func _ghost_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.roughness = 0.55
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = Color(color.r, color.g, color.b, 1.0)
	mat.emission_energy_multiplier = 0.28
	return mat

func _edge_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat

func footprint_center(rect: Rect2i) -> Vector3:
	return grid.cell_center(rect.position) + Vector3(rect.size.x - 1, 0, rect.size.y - 1) * (Grid.STEP * 0.5)

func _collider(parent: CollisionObject3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.name = "PickShape"
	collision.shape = shape
	collision.position.y = size.y * 0.5
	parent.add_child(collision)

func sync() -> void:
	var walls_dirty := false
	for id: int in structures.keys():
		if not economy.buildings.has(id):
			if str(structures[id].get("kind", "")) == "wall":
				walls_dirty = true
			_retire(structures,id)
			continue
		var sb: Dictionary = economy.buildings[id]
		var exp_cs: int = int(sb.faction) if bool(sb.get("ally", false)) else economy.color_for(int(sb.team))
		if structures[id].faction != sb.faction or int(structures[id].get("color_slot", -1)) != exp_cs:
			if str(structures[id].get("kind", "")) == "wall":
				walls_dirty = true
			_retire(structures,id)
	for id: int in vehicles.keys():
		if not economy.harvesters.has(id) or vehicles[id].faction != economy.harvesters[id].faction or int(vehicles[id].get("color_slot", -1)) != economy.color_for(int(economy.harvesters[id].team)):
			_retire(vehicles,id)
	_sync_slabs()
	for b: Dictionary in economy.buildings.values():
		if not structures.has(b.id):
			var body := StaticBody3D.new()
			body.name = "Building_%d" % b.id
			body.collision_layer = 8
			body.collision_mask = 0
			body.set_meta("pick_type","building")
			body.set_meta("pick_id",b.id)
			body.position = footprint_center(b.rect)
			var size: Vector2i = b.rect.size
			_collider(body, Vector3(size.x * Grid.STEP,HEIGHT[b.kind],size.y * Grid.STEP))
			var night_pool := _add_contact_shadow(body, size.x * Grid.STEP, size.y * Grid.STEP, true)
			var cslot: int = int(b.faction) if bool(b.get("ally", false)) else economy.color_for(int(b.team))
			var model := Models.building(b.kind, b.faction, size, cslot)
			model.name = "Model"
			body.add_child(model)
			add_child(body)
			var head_node := model.get_node_or_null("Head") as Node3D
			var t_lights := VehicleLights.attach_turret(head_node, cslot) if b.kind == "turret" else {}
			structures[b.id] = {"body":body, "model":model, "kind":str(b.kind), "faction":b.faction, "color_slot":cslot, "pool":night_pool,
				"beacon":model.get_node_or_null("Beacon"),"head":head_node,"jwave":model.get_node_or_null("JammerWave"),"jwave_t":float(b.id)*0.45,
				"t_proj":t_lights.get("proj"),"t_vol":t_lights.get("vol"),
				"barrel":model.find_child("Barrel",true,false),"recoil":0.0,"smoke_cd":0.0,"build_cd":0.0,"hit_shake":0.0}
			if str(b.kind) == "wall":
				walls_dirty = true
		var view: Dictionary = structures[b.id]
		var observed:bool=fog==null or fog.entity_visible("building",b.id)
		view.body.visible=observed
		view.body.collision_layer=8 if observed else 0
		view.model.scale.y = lerpf(0.15, 1.0, b.progress)
		var lit_b: bool = observed and b.ready and b.powered and DayNight.current_night > 0.15
		if is_instance_valid(view.get("pool")):
			view.pool.visible = lit_b
		if is_instance_valid(view.get("t_proj")):
			view.t_proj.visible = lit_b
		if is_instance_valid(view.get("t_vol")):
			view.t_vol.visible = lit_b
		if is_instance_valid(view.beacon):
			view.beacon.visible = b.ready and b.powered
		if is_instance_valid(view.head) and str(b.kind) == "turret":
			view.head.rotation.y = float(b.get("yaw", 0.0))
	if walls_dirty:
		_refresh_wall_connections()
	for h: Dictionary in economy.harvesters.values():
		if not vehicles.has(h.id):
			var body := CharacterBody3D.new()
			body.name = "Harvester_%d" % h.id
			body.collision_layer = 4
			body.collision_mask = 0
			body.set_meta("pick_type","harvester")
			body.set_meta("pick_id",h.id)
			_collider(body, Vector3(1.45,1.30,1.85))
			_add_contact_shadow(body, 1.5, 1.9)
			var hcslot: int = economy.color_for(int(h.team))
			var model := Models.harvester(h.faction, hcslot)
			model.name = "Model"
			body.add_child(model)
			var lights := VehicleLights.attach_unit(body, model, "harvester", int(h.faction), hcslot)
			add_child(body)
			vehicles[h.id] = {"body":body, "model":model, "faction":h.faction, "color_slot":hcslot, "cargo":model.find_child("Cargo",true,false),
				"proj":lights.get("proj"), "vol":lights.get("vol"),
				"prev_pos":h.pos,"prev_yaw":float(h.yaw),"prev_speed":0.0,"last_sync_ms":Time.get_ticks_msec(),
				"pitch":0.0,"pitch_v":0.0,"roll":0.0,"roll_v":0.0,
				"prev_cargo":float(h.cargo),"dust_cd":0.0,"work_cd":0.0,"smoke_cd":0.0}
		var view: Dictionary = vehicles[h.id]
		var observed:bool=fog==null or fog.entity_visible("harvester",h.id)
		view.body.visible=observed
		view.body.collision_layer=4 if observed else 0
		var show_lights: bool = observed and DayNight.current_night > 0.15
		if is_instance_valid(view.get("proj")):
			view.proj.visible = show_lights
		if is_instance_valid(view.get("vol")):
			view.vol.visible = show_lights
		var now_h_ms := Time.get_ticks_msec()
		var h_dt: float = clampf(float(now_h_ms - int(view.last_sync_ms)) * 0.001, 0.012, 0.12)
		view.last_sync_ms = now_h_ms
		var moved:float=Vector3(view.prev_pos).distance_to(h.pos)
		var h_speed: float = clampf(moved / h_dt, 0.0, 10.0) if moved < 1.6 else 0.0
		var h_accel: float = h_speed - float(view.prev_speed)
		view.prev_speed = h_speed
		var h_yd: float = wrapf(float(h.yaw) - float(view.prev_yaw), -PI, PI)
		view.prev_yaw = float(h.yaw)
		if absf(h_accel) > 0.35:
			view.pitch_v = float(view.pitch_v) - clampf(h_accel, -5.0, 5.0) * 0.24
		if absf(h_yd) > 0.008:
			view.roll_v = float(view.roll_v) - clampf(h_yd * (1.0 + h_speed * 0.35), -1.5, 1.5)
		if observed and is_instance_valid(fx):
			if moved>0.01 and moved<1.6 and float(view.dust_cd)<=0.0:
				var back:Vector3=(Vector3(view.prev_pos)-Vector3(h.pos)).normalized()
				fx.dust(Vector3(h.pos)+back*0.75,back,true)
				view.dust_cd=0.14
			if absf(float(h.cargo)-float(view.prev_cargo))>0.05 and float(view.work_cd)<=0.0:
				fx.harvest_fx(h.pos+Vector3(sin(h.yaw)*0.75,0.2,cos(h.yaw)*0.75))
				view.work_cd=0.20
		view.prev_pos = h.pos
		view.prev_cargo = float(h.cargo)
		if interpolate_remote and view.body.position.distance_to(h.pos) < 4.0:
			view.body.position = view.body.position.lerp(h.pos, 0.55)
			view.body.rotation.y = lerp_angle(view.body.rotation.y, float(h.yaw), 0.45)
		else:
			view.body.position = h.pos
			view.body.rotation.y = h.yaw
		if is_instance_valid(view.cargo):
			view.cargo.visible = h.cargo > 0.05
			view.cargo.scale.y = lerpf(0.25, 1.0, clampf(float(h.cargo)/maxf(h.capacity,1),0.0,1.0))
	for cell: Vector2i in ore_lights:
		if fog!=null and not fog.cell_visible(cell):continue
		var left_val: float = float(economy.ore_left.get(cell, 0))
		if not spent_cells.has(cell) and left_val <= 0.001:
			if lamps != null:
				var span: Vector2i = ore_lights[cell]
				for i in range(span.x, span.x + span.y):
					lamps.set_instance_color(i, Color(0.11, 0.14, 0.12, 0.0))
			if ore_halos != null and ore_halo_indices.has(cell):
				for hi: int in ore_halo_indices[cell]:
					ore_halos.set_instance_color(hi, Color(0.0, 0.0, 0.0, 0.0))
			spent_cells[cell] = true
		elif not spent_cells.has(cell) and not low_cells.has(cell):
			var init_val: float = maxf(1.0, float(ore_initial.get(cell, 250)))
			if left_val / init_val <= 0.30:
				if lamps != null:
					var span: Vector2i = ore_lights[cell]
					for i in range(span.x, span.x + span.y):
						lamps.set_instance_color(i, Color("#ffd048"))
				if ore_halos != null and ore_halo_indices.has(cell):
					for hi: int in ore_halo_indices[cell]:
						ore_halos.set_instance_color(hi, Color(1.0, 0.78, 0.24, 0.82))
				low_cells[cell] = true

func _sync_slabs()->void:
	var rev:=int(fog.revision) if fog!=null else 0
	var pouring: bool = not economy.slab_jobs.is_empty()
	if not pouring and _slab_revision==rev and _slab_count==economy.slabs.size():return
	_slab_revision=rev
	_slab_count=economy.slabs.size()
	for cell:Vector2i in economy.slabs:
		if fog==null or fog.cell_visible(cell):
			_known_slabs[cell]=true
		if not _known_slabs.has(cell):
			if pavement.has(cell):pavement[cell].hide()
			continue
		if not pavement.has(cell):
			var tile:=Models.slab()
			tile.name="Slab_%d_%d"%[cell.x,cell.y]
			tile.position=grid.cell_center(cell)
			add_child(tile)
			pavement[cell]=tile
		pavement[cell].scale.y = 1.0
		pavement[cell].show()
	for cell:Vector2i in economy.slab_jobs:
		if fog==null or fog.cell_visible(cell):
			_known_slabs[cell]=true
		if not _known_slabs.has(cell):
			if pavement.has(cell):pavement[cell].hide()
			continue
		if not pavement.has(cell):
			var tile:=Models.slab()
			tile.name="Slab_%d_%d"%[cell.x,cell.y]
			tile.position=grid.cell_center(cell)
			add_child(tile)
			pavement[cell]=tile
		var prog := clampf(float(economy.slab_jobs[cell].progress), 0.0, 1.0)
		pavement[cell].scale.y = lerpf(0.18, 1.0, prog)
		pavement[cell].show()

func _retire(views: Dictionary, id: int) -> void:
	var body: CollisionObject3D = views[id].body
	body.collision_layer = 0
	remove_child(body)
	body.queue_free()
	views.erase(id)

func begin_preview(kind: String) -> void:
	end_preview()
	ghost_kind = kind
	var size: Vector2i = Economy.DATA[kind].size
	if kind == "slab":
		ghost = Node3D.new()
		for z in size.y:
			for x in size.x:
				var tile := Models.slab()
				tile.position = Vector3(x-(size.x-1)*0.5, 0, z-(size.y-1)*0.5) * Grid.STEP
				ghost.add_child(tile)
	else:
		ghost = Models.building(kind,economy.faction,size,economy.color_for(economy.local_team))
		# A preview must not puff smoke or shimmer with heat haze.
		var doomed: Array[Node] = []
		for n: Node in ghost.find_children("*","Node",true,false):
			if n is GPUParticles3D or n.name == "HeatHaze" or n.name == "ChimneySmoke":
				doomed.append(n)
		for n: Node in doomed:
			if is_instance_valid(n):
				n.get_parent().remove_child(n)
				n.free()
	ghost.name = "PlacementPreview"
	add_child(ghost)
	ghost_meshes = ghost.find_children("*","MeshInstance3D",true,false)
	if ghost is MeshInstance3D:
		ghost_meshes.append(ghost)
	for part: MeshInstance3D in ghost_meshes:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.material_override = red
	# Crisp footprint frame so the paving underneath stays readable.
	ghost_border = Node3D.new()
	ghost_border.name = "GhostBorder"
	var fw: float = float(size.x) * Grid.STEP - 0.06
	var fd: float = float(size.y) * Grid.STEP - 0.06
	for i in 4:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE
		bar.mesh = bm
		bar.material_override = red_edge
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var side: float = -0.5 if i % 2 == 0 else 0.5
		if i < 2:
			bar.position = Vector3(0.0, 0.0, fd * side)
			bar.scale = Vector3(fw, 0.03, 0.065)
		else:
			bar.position = Vector3(fw * side, 0.0, 0.0)
			bar.scale = Vector3(0.065, 0.03, fd)
		ghost_border.add_child(bar)
		ghost_border_bars.append(bar)
	add_child(ghost_border)
	ghost_border.hide()
	ghost_valid = false
	ghost.hide()

func show_preview(anchor: Vector2i, valid: bool, show_model: bool) -> void:
	if ghost == null:
		return
	ghost.visible = show_model
	if is_instance_valid(ghost_border):
		ghost_border.visible = show_model
	if not show_model:
		if is_instance_valid(range_ring): range_ring.hide()
		return
	var center: Vector3 = footprint_center(Rect2i(anchor,Economy.DATA[ghost_kind].size))
	ghost.position = center + Vector3.UP * (0.025 if ghost_kind == "slab" else 0.02)
	if is_instance_valid(ghost_border):
		ghost_border.position = Vector3(center.x, 0.115, center.z)
	if is_instance_valid(range_ring):
		range_ring.visible = ghost_kind == "turret"
		if range_ring.visible:
			range_ring.position = Vector3(ghost.position.x, 0.22, ghost.position.z)
	if valid != ghost_valid:
		for part: MeshInstance3D in ghost_meshes:
			part.material_override = green if valid else red
		for bar: MeshInstance3D in ghost_border_bars:
			bar.material_override = green_edge if valid else red_edge
		ghost_valid = valid

func end_preview() -> void:
	if is_instance_valid(ghost):
		ghost.hide()
		ghost.queue_free()
	if is_instance_valid(ghost_border):
		ghost_border.hide()
		ghost_border.queue_free()
	ghost = null
	ghost_border = null
	ghost_border_bars.clear()
	ghost_kind = ""
	ghost_meshes.clear()
	if is_instance_valid(range_ring):
		range_ring.hide()

func _make_outline() -> void:
	outline.name = "SelectionOutline"
	add_child(outline)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#99f3de")
	for i in 4:
		var bar := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE
		mesh.material = mat
		bar.mesh = mesh
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		outline.add_child(bar)
	outline.hide()

func show_pick(kind: String, id: int) -> void:
	if fog!=null and not fog.entity_visible(kind,id):
		outline.hide()
		if is_instance_valid(range_ring) and ghost_kind != "turret": range_ring.hide()
		return
	var size := Vector2(1.75,2.1)
	var pos := Vector3.ZERO
	var is_turret := false
	if kind == "building" and economy.buildings.has(id):
		var rect: Rect2i = economy.buildings[id].rect
		size = Vector2(rect.size)*Grid.STEP + Vector2(0.1,0.1)
		pos = footprint_center(rect)
		is_turret = economy.buildings[id].kind == "turret"
	elif kind == "harvester" and economy.harvesters.has(id):
		pos = economy.harvesters[id].pos
	else:
		outline.hide()
		if is_instance_valid(range_ring) and ghost_kind != "turret": range_ring.hide()
		return
	if is_instance_valid(range_ring) and ghost_kind != "turret":
		range_ring.visible = is_turret
		if is_turret:
			range_ring.position = Vector3(pos.x, 0.22, pos.z)
	outline.show()
	outline.position = pos + Vector3.UP*0.19
	for i in 4:
		var bar := outline.get_child(i) as MeshInstance3D
		var side := -0.5 if i % 2 == 0 else 0.5
		if i < 2:
			bar.position = Vector3(0,0,size.y*side)
			bar.scale = Vector3(size.x,0.035,0.07)
		else:
			bar.position = Vector3(size.x*side,0,0)
			bar.scale = Vector3(0.07,0.035,size.y)


func _refresh_wall_connections() -> void:
	var wall_cells: Dictionary = {}
	for b: Dictionary in economy.buildings.values():
		if str(b.kind) == "wall":
			wall_cells[(b.rect as Rect2i).position] = int(b.id)
	for cell: Vector2i in wall_cells:
		var wid: int = int(wall_cells[cell])
		if not structures.has(wid):
			continue
		var model := structures[wid].get("model") as Node3D
		if not is_instance_valid(model):
			continue
		var has_n: bool = wall_cells.has(cell + Vector2i(0, -1))
		var has_s: bool = wall_cells.has(cell + Vector2i(0, 1))
		var has_w: bool = wall_cells.has(cell + Vector2i(-1, 0))
		var has_e: bool = wall_cells.has(cell + Vector2i(1, 0))
		var any_conn: bool = has_n or has_s or has_w or has_e
		var straight_ns: bool = has_n and has_s and not has_e and not has_w
		var straight_ew: bool = has_e and has_w and not has_n and not has_s
		var show_hub: bool = any_conn and not straight_ns and not straight_ew
		var n_solo := model.get_node_or_null("Solo") as Node3D
		var n_hub := model.get_node_or_null("Hub") as Node3D
		var n_arm_n := model.get_node_or_null("ArmN") as Node3D
		var n_arm_s := model.get_node_or_null("ArmS") as Node3D
		var n_arm_w := model.get_node_or_null("ArmW") as Node3D
		var n_arm_e := model.get_node_or_null("ArmE") as Node3D
		if n_solo != null:
			n_solo.visible = not any_conn
		if n_hub != null:
			n_hub.visible = show_hub
		if n_arm_n != null:
			n_arm_n.visible = has_n
		if n_arm_s != null:
			n_arm_s.visible = has_s
		if n_arm_w != null:
			n_arm_w.visible = has_w
		if n_arm_e != null:
			n_arm_e.visible = has_e
