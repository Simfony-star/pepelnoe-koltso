extends Node3D

const Models := preload("res://scripts/unit_models.gd")
const BattleFX := preload("res://scripts/battle_fx.gd")
const DayNight := preload("res://scripts/day_night.gd")
const VehicleLights := preload("res://scripts/vehicle_lights.gd")
const ContactAO := preload("res://scripts/contact_ao.gdshader")
const TacticalRing := preload("res://scripts/tactical_ring.gdshader")

var sim:Node
var views:Dictionary={}
var dying_bosses:Array[Dictionary]=[]
var effects:=BattleFX.new()
var rings:Dictionary={}
var shadows:Dictionary={}
var pick_shapes:Dictionary={}
var _ring_mat:ShaderMaterial
var _shadow_mat:ShaderMaterial
var fog:Node
var sound:Node
var on_turret_fire:=Callable()
var interpolate_remote:=false
var rover_enemy_skin:=false
var zombie_5g_enemy_skin:=false
var boss_audio_energy:=Vector4.ZERO

func set_boss_audio_energy(e:Vector4)->void:
	boss_audio_energy=e

func bind_fog(model:Node)->void:
	fog=model
	for id in views:
		var observed:bool=fog==null or fog.entity_visible("unit",id)
		views[id].body.visible=observed
		views[id].body.collision_layer=4 if observed else 0

func setup(model:Node)->void:
	if is_instance_valid(sim):
		if sim.is_connected("fired",_fire):sim.disconnect("fired",_fire)
		if sim.is_connected("exploded",_explode):sim.disconnect("exploded",_explode)
		if sim.is_connected("vehicle_wrecked",_on_wrecked):sim.disconnect("vehicle_wrecked",_on_wrecked)
		if sim.is_connected("building_collapsed",_on_collapsed):sim.disconnect("building_collapsed",_on_collapsed)
		if sim.is_connected("infantry_blasted",_on_infantry_blasted):sim.disconnect("infantry_blasted",_on_infantry_blasted)
		if sim.is_connected("artillery_incoming",_on_artillery_incoming):sim.disconnect("artillery_incoming",_on_artillery_incoming)
		if sim.is_connected("damaged",_on_damaged):sim.disconnect("damaged",_on_damaged)
		if sim.has_signal("boss_pulse") and sim.is_connected("boss_pulse",_on_boss_pulse):sim.disconnect("boss_pulse",_on_boss_pulse)
		if sim.has_signal("boss_pulse_warn") and sim.is_connected("boss_pulse_warn",_on_boss_pulse_warn):sim.disconnect("boss_pulse_warn",_on_boss_pulse_warn)
	for view:Dictionary in views.values():
		_discard(view.body)
	views.clear()
	for db:Dictionary in dying_bosses:
		if is_instance_valid(db.get("body")):_discard(db.body)
	dying_bosses.clear()
	if effects.get_parent()==null:
		effects.name="BattleEffects"
		add_child(effects)
	effects.clear()
	sim=model
	sim.connect("fired",_fire)
	sim.connect("exploded",_explode)
	sim.connect("vehicle_wrecked",_on_wrecked)
	sim.connect("building_collapsed",_on_collapsed)
	sim.connect("infantry_blasted",_on_infantry_blasted)
	sim.connect("artillery_incoming",_on_artillery_incoming)
	sim.connect("damaged",_on_damaged)
	if sim.has_signal("boss_pulse"):
		sim.connect("boss_pulse",_on_boss_pulse)
	if sim.has_signal("boss_pulse_warn"):
		sim.connect("boss_pulse_warn",_on_boss_pulse_warn)
	sync([])

func _on_damaged(target_type:String, target_id:int, pos:Vector3, amount:float, _team:int, is_infantry:bool, killed:bool, hit_dir:Vector3)->void:
	if fog!=null and not fog.world_visible(pos):return
	var view_d:Dictionary=views[target_id] if (target_type=="unit" and views.has(target_id)) else {}
	var kind_s:String=str(view_d.get("kind",""))
	if kind_s.is_empty() and target_type=="unit" and sim!=null and sim.units.has(target_id):
		kind_s=str(sim.units[target_id].get("kind",""))
	var robot_hit:bool=target_type=="unit" and (bool(view_d.get("is_robot",false)) or bool(view_d.get("is_rover",false)) or kind_s.begins_with("rkn_") or kind_s=="gendo_mech")
	if is_infantry and not robot_hit:
		effects.spawn_blood(pos, hit_dir, killed)
		if is_instance_valid(sound):
			if killed:
				sound.play_infantry_scream(pos)
			elif amount >= 8.0:
				sound.play_hit(true, amount >= 24.0, pos)
	else:
		effects.spawn_armor_hit(pos + Vector3.UP * 0.72, hit_dir, killed or amount >= 28.0)
		if robot_hit and killed:
			effects.spawn_emp_sparks(pos + Vector3.UP * 0.60)
			if is_instance_valid(sound):
				sound.play_robot_death(pos)
		elif not killed and amount >= 10.0 and is_instance_valid(sound):
			sound.play_hit(false, amount >= 35.0, pos)
	if target_type == "unit" and views.has(target_id) and not killed:
		var tv:Dictionary=views[target_id]
		tv["hit_jolt"] = clampf(amount / 22.0, 0.42, 1.0)
		if str(tv.kind)=="scout" or (tv.kind in Models.VEHICLES):
			tv.pitch_v=float(tv.pitch_v)-1.6
			tv.roll_v=float(tv.roll_v)+(1.8 if (int(target_id)%2)==0 else -1.8)

func _on_wrecked(pos:Vector3,yaw:float,heavy:bool)->void:
	if fog!=null and not fog.world_visible(pos):return
	effects.spawn_wreck(pos,yaw,heavy)

func _on_collapsed(center:Vector3,extent:Vector2)->void:
	if fog!=null and not fog.world_visible(center):return
	effects.spawn_building_collapse(center,extent)

func _on_infantry_blasted(pos:Vector3,blast_dir:Vector3,faction:int)->void:
	if fog!=null and not fog.world_visible(pos):return
	if rover_enemy_skin and sim!=null and faction==sim.economy.color_for(1 - sim.local_team):
		effects.spawn_emp_sparks(pos + Vector3.UP * 0.45)
		return
	effects.spawn_infantry_tumble(pos,blast_dir,faction)

func _on_artillery_incoming(pos:Vector3)->void:
	if fog!=null and not fog.world_visible(pos):return
	effects.spawn_artillery_shell(pos)

func _on_boss_pulse_warn(_pos:Vector3, _radius:float, duration:float)->void:
	for v:Dictionary in views.values():
		if str(v.kind)=="rkn_boss":
			v["hammer_charge"]=maxf(0.2, duration)
			v["hammer_charge_max"]=maxf(0.2, duration)

func _on_boss_pulse(pos:Vector3, _radius:float)->void:
	for v:Dictionary in views.values():
		if str(v.kind)=="rkn_boss":
			v["hammer_charge"]=0.0
			v["hammer_swing"]=1.0
			v["lunge"]=0.8
	if fog!=null and not fog.world_visible(pos):return
	effects.burst(pos, true)
	effects.spawn_ban_shockwave(pos, 5.2)
	effects.spawn_emp_sparks(pos + Vector3.UP * 1.8)
	if is_instance_valid(sound):
		sound.play("emp", -2.5)
		sound.play("ban_hammer", -0.5, 1.0, 0.18)
		sound.play("orbital_emp", -3.0, 1.0, 0.18)

func _discard(body:CharacterBody3D)->void:
	body.hide()
	body.collision_layer=0
	body.queue_free()

func unit_height(kind:String)->float:
	match kind:
		"drone":return 1.65
		"scout":return 1.42
		"apc":return 1.45
		"buggy":return 1.03
		"carrier":return 1.68
		"howitzer":return 1.76
		"eva_mech":return 2.85
		"gendo_mech":return 3.55
		"mammoth_zhek":return 2.15
		"rkn_rover":return 1.15
		"rkn_censor":return 1.55
		"rkn_enforcer":return 1.50
		"rkn_firewall":return 1.42
		"rkn_obelisk":return 1.55
		"rkn_boss":return 6.20
		_:return 1.30

func _pick_shape(kind:String)->BoxShape3D:
	if not pick_shapes.has(kind):
		var shape:=BoxShape3D.new()
		if kind=="rkn_boss":
			shape.size=Vector3(3.4,unit_height(kind),3.4)
		elif kind in ["eva_mech","mammoth_zhek","gendo_mech"]:
			shape.size=Vector3(2.45,unit_height(kind),2.65) if kind=="gendo_mech" else Vector3(2.25,unit_height(kind),2.55)
		elif kind in Models.VEHICLES:
			shape.size=Vector3(1.63,unit_height(kind),1.85)
		elif kind=="scout":
			shape.size=Vector3(0.92,unit_height(kind),1.32)
		elif kind=="drone":
			shape.size=Vector3(1.18,unit_height(kind),0.84)
		else:
			shape.size=Vector3(0.90,unit_height(kind),0.96)
		pick_shapes[kind]=shape
	return pick_shapes[kind]

func _ring(kind:String)->MeshInstance3D:
	var key:="boss" if kind=="rkn_boss" else ("uber" if kind in ["eva_mech","mammoth_zhek","gendo_mech"] else ("vehicle" if kind in Models.VEHICLES else "foot"))
	if _ring_mat==null:
		_ring_mat=ShaderMaterial.new()
		_ring_mat.shader=TacticalRing
		_ring_mat.render_priority=6
	if not rings.has(key):
		var mesh:=PlaneMesh.new()
		mesh.size=Vector2(5.20,5.20) if key=="boss" else (Vector2(3.45,3.45) if key=="uber" else (Vector2(2.55,2.55) if key=="vehicle" else Vector2(1.58,1.58)))
		mesh.material=_ring_mat
		rings[key]=mesh
	var ring:=MeshInstance3D.new()
	ring.name="Selected"
	ring.mesh=rings[key]
	ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y=0.08
	ring.hide()
	return ring

func _shadow(kind:String)->MeshInstance3D:
	var key:="boss" if kind=="rkn_boss" else ("uber" if kind in ["eva_mech","mammoth_zhek","gendo_mech"] else ("vehicle" if kind in Models.VEHICLES else "foot"))
	if _shadow_mat==null:
		_shadow_mat=ShaderMaterial.new()
		_shadow_mat.shader=ContactAO
		_shadow_mat.render_priority=2
		_shadow_mat.set_shader_parameter("rect_shape",false)
		_shadow_mat.set_shader_parameter("darkness",0.56)
	if not shadows.has(key):
		var mesh:=PlaneMesh.new()
		mesh.size=Vector2(5.60,5.60) if key=="boss" else (Vector2(3.60,3.60) if key=="uber" else (Vector2(2.75,2.75) if key=="vehicle" else Vector2(1.45,1.45)))
		mesh.material=_shadow_mat
		shadows[key]=mesh
	var s:=MeshInstance3D.new()
	s.name="ContactShadow"
	s.mesh=shadows[key]
	s.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.position.y=0.032
	return s

func _create(unit:Dictionary)->Dictionary:
	var body:=CharacterBody3D.new()
	body.name="Unit_%d"%int(unit.id)
	body.collision_layer=4
	body.collision_mask=0
	body.set_meta("pick_type","unit")
	body.set_meta("pick_id",unit.id)
	body.position=unit.pos
	body.rotation.y=unit.yaw
	add_child(body)
	var collider:=CollisionShape3D.new()
	collider.name="PickShape"
	collider.shape=_pick_shape(unit.kind)
	collider.position.y=collider.shape.size.y*0.50
	if unit.kind=="drone":collider.position.x=0.19
	body.add_child(collider)
	body.add_child(_shadow(unit.kind))
	var cslot:int=int(unit.faction) if bool(unit.get("ally",false)) else int(sim.economy.color_for(int(unit.team)))
	var is_native_rkn:bool=str(unit.kind).begins_with("rkn_") or str(unit.kind)=="gendo_mech"
	var is_rover:bool=rover_enemy_skin and int(unit.team)!=sim.local_team and not is_native_rkn
	var is_zombie_5g:bool=zombie_5g_enemy_skin and int(unit.team)!=sim.local_team and not is_native_rkn
	var model:Node3D
	var z_halo:Node3D=null
	if is_rover:
		var rtier:int=2 if unit.kind in ["eva_mech","mammoth_zhek","gendo_mech","howitzer","carrier"] else (1 if unit.kind in Models.VEHICLES else 0)
		model=Models.make_rover(rtier)
	else:
		model=Models.make(unit.kind,unit.faction,cslot)
		if is_zombie_5g:
			z_halo=_apply_zombie_5g_visual(model)
	body.add_child(model)
	var ring:=_ring(unit.kind)
	body.add_child(ring)
	var lights:=VehicleLights.attach_unit(body,model,unit.kind,int(unit.faction),cslot)
	var pelvis_n:=model.find_child("Pelvis",true,false) as Node3D
	var quad_n:=model.find_child("Quadrotor",true,false) as Node3D
	var barrels_a:Array[Dictionary]=[]
	for bname:String in ["Barrel","BarrelL","BarrelR","ArmL","ArmR"]:
		var bn:=model.find_child(bname,true,false) as Node3D
		if is_instance_valid(bn):
			barrels_a.append({"node":bn,"pos0":bn.position,"kick":0.0})
	var wheels_a:Array[Node3D]=[]
	var rotors_a:Array[Node3D]=[]
	var drones_a:Array[Dictionary]=[]
	var walk_q:Array[Node]=[model]
	while not walk_q.is_empty():
		var wn:Node=walk_q.pop_back()
		for wch:Node in wn.get_children():
			walk_q.append(wch)
		if wn is Node3D:
			var wn3:=wn as Node3D
			var nname:=String(wn3.name)
			if nname.begins_with("Wheel_"):
				wheels_a.append(wn3)
			elif nname.begins_with("Rotor_"):
				rotors_a.append(wn3)
			elif nname.begins_with("MiniDrone_") and not nname.begins_with("MiniDroneEye_"):
				drones_a.append({"node":wn3,"pos0":wn3.position})
	return {"body":body,"model":model,"ring":ring,"proj":lights.get("proj"),"vol":lights.get("vol"),
		"is_rover":is_rover,"is_robot":is_rover or is_native_rkn,"is_zombie_5g":is_zombie_5g,"zombie_halo":z_halo,"lidar":model.get_node_or_null("Lidar"),"flag":model.get_node_or_null("Flag"),
		"pelvis":pelvis_n,"torso":model.find_child("Torso",true,false) as Node3D,
		"leg_l":model.find_child("LegL",true,false) as Node3D,"shin_l":model.find_child("ShinL",true,false) as Node3D,
		"leg_r":model.find_child("LegR",true,false) as Node3D,"shin_r":model.find_child("ShinR",true,false) as Node3D,
		"arm_l":model.find_child("ArmL",true,false) as Node3D,"arm_r":model.find_child("ArmR",true,false) as Node3D,
		"wing_l":model.find_child("WingL",true,false) as Node3D,"wing_r":model.find_child("WingR",true,false) as Node3D,
		"hair_l":model.find_child("HairL",true,false) as Node3D,"hair_r":model.find_child("HairR",true,false) as Node3D,
		"quadrotor":quad_n,
		"turret":model.find_child("Turret",true,false) as Node3D,
		"head":model.find_child("Head",true,false) as Node3D,
		"radar":model.find_child("RadarDish",true,false) as Node3D,
		"drill":model.find_child("SpiralDrill",true,false) as Node3D,
		"barrels":barrels_a,"barrel_alt":0,
		"wheels":wheels_a,"rotors":rotors_a,"minidrones":drones_a,
		"aim_world_yaw":float(unit.yaw),"aim_hold":0.0,
		"pelvis_y0":pelvis_n.position.y if is_instance_valid(pelvis_n) else 0.0,
		"quad_pos0":quad_n.position if is_instance_valid(quad_n) else Vector3.ZERO,
		"boss_halo_out":model.get_node_or_null("BossHaloOuter"),"boss_halo_in":model.get_node_or_null("BossHaloInner"),
		"boss_monoliths":model.get_node_or_null("BossMonoliths"),"boss_light":model.get_node_or_null("BossAuraLight"),
		"boss_motes":model.get_node_or_null("BossEnergyMotes"),
		"rise_t":0.0,
		"phase":float(int(unit.id)%9)*0.41,"team":unit.team,"faction":unit.faction,"color_slot":cslot,"kind":unit.kind,
		"recoil":0.0,"lunge":0.0,"prev_yaw":float(unit.yaw),"lean":0.0,"dust_cd":0.0,"smoke_cd":0.0,"emp_cd":0.0,
		"move_blend":0.0,"target_move":0.0,"stride":float(int(unit.id)%11)*0.57,"turn_rate":0.0,"hit_jolt":0.0,"step_dust_cd":0.0,
		"blood_drip_cd":0.0,"tread_cd":0.0,
		"emote_t":0.0,"emote_kind":"","emote_max":0.5,
		"pitch":0.0,"pitch_v":0.0,"roll":0.0,"roll_v":0.0,"heave":0.0,"heave_v":0.0,
		"prev_speed":0.0,"last_sync_ms":Time.get_ticks_msec()}

func emote_unit(id:int, kind:String)->void:
	if not views.has(id): return
	var view:Dictionary=views[id]
	var dur:=0.70 if kind=="promote" else 0.50
	view.emote_t=dur
	view.emote_max=dur
	view.emote_kind=kind
	var is_veh:bool=view.kind in Models.VEHICLES
	if is_veh or view.kind=="scout":
		if kind=="promote":
			view.heave_v=float(view.heave_v)+3.8
		else:
			view.heave_v=float(view.heave_v)+3.2
			view.roll_v=float(view.roll_v)+5.2

func _animate_biped(view:Dictionary, unit:Dictionary, mb:float, now:float, kick:float, jolt:float, is_mech:bool)->void:
	var model:Node3D=view.model
	model.position.y=0.0
	model.rotation=Vector3.ZERO
	model.scale=Vector3.ONE
	var pelvis:=view.get("pelvis") as Node3D
	var torso:=view.get("torso") as Node3D
	var leg_l:=view.get("leg_l") as Node3D
	var shin_l:=view.get("shin_l") as Node3D
	var leg_r:=view.get("leg_r") as Node3D
	var shin_r:=view.get("shin_r") as Node3D
	if not is_instance_valid(pelvis):
		return
	var w:=clampf(mb, 0.0, 1.0)
	var st:=float(view.stride)
	var hp_r:=float(unit.hp)/maxf(1.0, float(unit.max_hp))
	var braced:bool=str(unit.job)=="attack" and w<0.25
	var hip_amp:=(0.48 if is_mech else 0.64)*w
	var knee_swing:=(0.62 if is_mech else 0.82)*w
	var knee_push:=(0.18 if is_mech else 0.22)*w
	var stance_knee:=(0.14 if braced else 0.05)*(1.0-w)
	var pL:=st
	var pR:=st+PI
	if is_instance_valid(leg_l):
		leg_l.rotation.x=-sin(pL)*hip_amp
	if is_instance_valid(shin_l):
		shin_l.rotation.x=maxf(0.0, cos(pL))*knee_swing+maxf(0.0, sin(pL))*knee_push+stance_knee
	if is_instance_valid(leg_r):
		leg_r.rotation.x=-sin(pR)*hip_amp
	if is_instance_valid(shin_r):
		shin_r.rotation.x=maxf(0.0, cos(pR))*knee_swing+maxf(0.0, sin(pR))*knee_push+stance_knee
	var drop:=absf(sin(st))*(0.075 if is_mech else 0.024)*w
	var brace_drop:=(0.045 if is_mech else 0.030)*(1.0-w) if braced else 0.0
	pelvis.position.y=float(view.get("pelvis_y0", 0.57))-drop-brace_drop
	pelvis.rotation.y=sin(st)*(0.06 if is_mech else 0.08)*w
	pelvis.rotation.z=cos(st)*(0.035 if is_mech else 0.04)*w+(sin(st)*0.11*(0.4+w) if hp_r<0.40 else 0.0)
	if is_instance_valid(torso):
		var breathe:=sin(now*2.6+float(view.phase))*0.018*(1.0-w)
		torso.rotation.y=-sin(st)*(0.10 if is_mech else 0.13)*w
		torso.rotation.x=(0.08 if is_mech else 0.12)*w+(0.08 if hp_r<0.40 else 0.0)-kick*(0.10 if is_mech else 0.16)-jolt*0.18+breathe
		torso.rotation.z=-cos(st)*0.03*w+clampf(-float(view.turn_rate)*0.045, -0.14, 0.14)+jolt*0.10*sin(now*45.0)
		if bool(view.get("is_zombie_5g",false)):
			torso.rotation.x+=0.22
			torso.rotation.z+=sin(now*4.8+float(view.phase))*0.15


func _apply_zombie_5g_visual(model:Node3D)->Node3D:
	var q:Array[Node]=[model]
	while not q.is_empty():
		var cur:Node=q.pop_back()
		for ch in cur.get_children():
			q.append(ch)
		if cur is MeshInstance3D:
			var mi:=cur as MeshInstance3D
			if mi.mesh==null:continue
			mi.mesh=mi.mesh.duplicate()
			for si in mi.mesh.get_surface_count():
				var smat:=mi.mesh.surface_get_material(si) as StandardMaterial3D
				if smat==null:continue
				var nm:=smat.duplicate() as StandardMaterial3D
				if nm.emission_enabled:
					nm.albedo_color=Color("#f07aff")
					nm.emission=Color("#e846ff")
					nm.emission_energy_multiplier=2.6
				else:
					nm.albedo_color=nm.albedo_color.lerp(Color("#6b7a7c"), 0.56)
					nm.emission_enabled=true
					nm.emission=Color("#7e28b5")
					nm.emission_energy_multiplier=0.24
				mi.mesh.surface_set_material(si, nm)

	var v_mat:=StandardMaterial3D.new()
	v_mat.albedo_color=Color("#f07aff")
	v_mat.emission_enabled=true
	v_mat.emission=Color("#e846ff")
	v_mat.emission_energy_multiplier=2.8
	var vm:=BoxMesh.new()
	vm.size=Vector3(0.28, 0.065, 0.07)
	vm.material=v_mat
	var visor:=MeshInstance3D.new()
	visor.name="Zombie5GVisor"
	visor.mesh=vm
	visor.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var head_n:=model.find_child("Head",true,false) as Node3D
	if is_instance_valid(head_n):
		visor.position=Vector3(0.0, 0.14, 0.15)
		head_n.add_child(visor)
	else:
		visor.position=Vector3(0.0, 1.15, 0.17)
		model.add_child(visor)

	var halo:=Node3D.new()
	halo.name="Zombie5GHalo"
	halo.position=Vector3(0.0, 1.54, 0.0)
	var specs:Array=[[0.18, 0.24, Color("#e846ff"), Vector3.ZERO], [0.30, 0.36, Color("#6ef5ff"), Vector3(0.18, 0.0, -0.12)]]
	for rs in specs:
		var rm:=TorusMesh.new()
		rm.inner_radius=float(rs[0])
		rm.outer_radius=float(rs[1])
		rm.rings=16
		rm.ring_segments=8
		var rmat:=StandardMaterial3D.new()
		rmat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.albedo_color=Color(rs[2])
		rm.material=rmat
		var ri:=MeshInstance3D.new()
		ri.mesh=rm
		ri.rotation=Vector3(rs[3])
		ri.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.add_child(ri)
	model.add_child(halo)
	return halo


func _process(dt:float)->void:
	if not is_instance_valid(sim):return
	var now:=Time.get_ticks_msec()*0.001
	var sdt:=minf(dt,0.05)
	for di in range(dying_bosses.size() - 1, -1, -1):
		var db: Dictionary = dying_bosses[di]
		var body_d: Node3D = db.get("body")
		var model_d: Node3D = db.get("model")
		if not is_instance_valid(body_d):
			dying_bosses.remove_at(di)
			continue
		var age: float = float(db.age) + sdt
		var life: float = float(db.life)
		db["age"] = age
		var prog: float = clampf(age / life, 0.0, 1.0)
		var next_fx: float = float(db.get("next_fx", 0.0))
		if age >= next_fx and prog < 0.92:
			db["next_fx"] = age + 0.24
			var r_off := Vector3(sin(age * 19.0) * 1.15, 0.9 + (1.0 - prog) * 1.9, cos(age * 23.0) * 1.15)
			effects.burst(body_d.position + r_off, prog > 0.65)
			effects.spawn_emp_sparks(body_d.position + r_off)
		if is_instance_valid(model_d):
			var tremor := Vector3(sin(age * 48.0), 0.0, cos(age * 53.0)) * (0.14 * (1.0 - prog))
			var fall_k := clampf((prog - 0.18) / 0.82, 0.0, 1.0)
			var ease_fall := fall_k * fall_k
			model_d.position = Vector3(0.0, -2.65 * ease_fall, 0.0) + tremor
			model_d.rotation.x = -1.12 * ease_fall
			model_d.rotation.z = sin(age * 11.0) * 0.14 * (1.0 - prog)
		var d_wl: Node3D = db.get("wing_l")
		var d_wr: Node3D = db.get("wing_r")
		if is_instance_valid(d_wl) and is_instance_valid(d_wr):
			d_wl.rotation.z = 0.55 * prog
			d_wr.rotation.z = -0.55 * prog
		if age >= life:
			effects.burst(body_d.position + Vector3.UP * 1.1, true)
			effects.spawn_ban_shockwave(body_d.position, 6.4)
			if is_instance_valid(sound): sound.play_burst(true, body_d.position)
			_discard(body_d)
			dying_bosses.remove_at(di)
	for id in views:
		var view:Dictionary=views[id]
		var unit:Dictionary=sim.units.get(id,{})
		if unit.is_empty():continue
		var model:Node3D=view.model
		var show_lights:bool=DayNight.current_night>0.15 and view.body.visible
		var proj:MeshInstance3D=view.get("proj")
		var vol:MeshInstance3D=view.get("vol")
		if is_instance_valid(proj):proj.visible=show_lights
		if is_instance_valid(vol):vol.visible=show_lights
		view.recoil=maxf(0.0,float(view.recoil)-dt*5.4)
		view["lunge"]=maxf(0.0,float(view.get("lunge",0.0))-dt*5.6)
		view.hit_jolt=maxf(0.0,float(view.hit_jolt)-dt*6.5)
		view.lean=lerpf(float(view.lean),0.0,clampf(dt*9.0,0.0,1.0))
		view.dust_cd=maxf(0.0,float(view.dust_cd)-dt)
		view.step_dust_cd=maxf(0.0,float(view.step_dust_cd)-dt)
		view.smoke_cd=maxf(0.0,float(view.smoke_cd)-dt)
		view.emp_cd=maxf(0.0,float(view.emp_cd)-dt)
		view["blood_drip_cd"]=maxf(0.0,float(view.get("blood_drip_cd",0.0))-dt)
		view["tread_cd"]=maxf(0.0,float(view.get("tread_cd",0.0))-dt)
		var mb:float=lerpf(float(view.move_blend),float(view.get("target_move",0.0)),clampf(dt*11.0,0.0,1.0))
		view.move_blend=mb
		var et:=float(view.get("emote_t",0.0))
		if et>0.0:
			et=maxf(0.0,et-dt)
			view.emote_t=et
		var em_prog:=et/maxf(0.01,float(view.get("emote_max",0.5)))
		if not view.body.visible:
			continue
		var is_veh:bool=view.kind in Models.VEHICLES
		var is_rover:bool=bool(view.get("is_rover",false))
		if is_rover:
			var ldr:Node3D=view.get("lidar")
			if is_instance_valid(ldr):ldr.rotation.y+=dt*4.2
			var flg:Node3D=view.get("flag")
			if is_instance_valid(flg):flg.rotation.y=sin(now*6.5+float(view.phase))*0.20
		var kick:=float(view.recoil)
		var lunge:=float(view.get("lunge",0.0))
		var observed:bool=view.body.visible
		var has_barrels:bool=not (view.get("barrels",[]) as Array).is_empty()
		model.position.z=lunge*0.42-kick*(0.06 if has_barrels else (0.18 if is_veh else 0.11))
		if view.kind=="rkn_boss":
			var rt:=minf(1.0,float(view.get("rise_t",1.0))+dt/2.2)
			view["rise_t"]=rt
			var smooth_rt:=rt*rt*(3.0-2.0*rt)
			var emerge_y:=(1.0-smooth_rt)*-5.8
			var st_b:float=float(view.stride)+dt*(2.4+mb*3.6)
			view.stride=st_b
			var step_sin:=sin(st_b)
			var step_bob:=absf(step_sin)*0.22*mb
			model.position.y=emerge_y+step_bob+maxf(0.0,float(view.heave))
			model.rotation.x=clampf(mb*0.10,0.0,0.12)-kick*0.06
			model.rotation.z=step_sin*0.045*mb
			model.rotation.y=0.0
			model.scale=Vector3.ONE
			var bass:=boss_audio_energy.x
			var mid:=boss_audio_energy.y
			var high:=boss_audio_energy.z
			var beat:=boss_audio_energy.w
			var leg_l:=view.get("leg_l") as Node3D
			var leg_r:=view.get("leg_r") as Node3D
			if is_instance_valid(leg_l) and is_instance_valid(leg_r):
				leg_l.rotation.x=step_sin*0.56*mb
				leg_r.rotation.x=-step_sin*0.56*mb
			var shin_l_b:=view.get("shin_l") as Node3D
			var shin_r_b:=view.get("shin_r") as Node3D
			if is_instance_valid(shin_l_b) and is_instance_valid(shin_r_b):
				shin_l_b.rotation.x=maxf(0.0, -step_sin)*0.48*mb
				shin_r_b.rotation.x=maxf(0.0, step_sin)*0.48*mb
			var hc:float=maxf(0.0,float(view.get("hammer_charge",0.0))-dt)
			view["hammer_charge"]=hc
			var hsw:float=maxf(0.0,float(view.get("hammer_swing",0.0))-dt*1.45)
			view["hammer_swing"]=hsw
			var swing_arm_x:=0.0
			var swing_torso_x:=0.0
			var swing_torso_y:=0.0
			if hc>0.001:
				var hc_max:=maxf(0.15,float(view.get("hammer_charge_max",0.85)))
				var ck:=clampf(1.0-hc/hc_max,0.0,1.0)
				var ease_ck:=ck*ck*(3.0-2.0*ck)
				swing_arm_x=lerpf(0.0,-1.28,ease_ck)
				swing_torso_x=lerpf(0.0,-0.26,ease_ck)
				swing_torso_y=lerpf(0.0,-0.38,ease_ck)
			elif hsw>0.001:
				var sp:=1.0-hsw
				if sp<0.28:
					# Fast wind-up: raise Banhammer back behind shoulder
					var k:=sp/0.28
					var ease_k:=k*k*(3.0-2.0*k)
					swing_arm_x=lerpf(0.0,-0.95,ease_k)
					swing_torso_x=lerpf(0.0,-0.22,ease_k)
					swing_torso_y=lerpf(0.0,-0.34,ease_k)
				elif sp<0.55:
					# Heavy downward Banhammer smash forward!
					var k:=(sp-0.28)/0.27
					var ease_k:=k*k
					swing_arm_x=lerpf(-0.95,1.65,ease_k)
					swing_torso_x=lerpf(-0.22,0.34,ease_k)
					swing_torso_y=lerpf(-0.34,0.42,ease_k)
				else:
					# Recover back to ready stance
					var k:=(sp-0.55)/0.45
					var ease_k:=1.0-(1.0-k)*(1.0-k)
					swing_arm_x=lerpf(1.65,0.0,ease_k)
					swing_torso_x=lerpf(0.34,0.0,ease_k)
					swing_torso_y=lerpf(0.42,0.0,ease_k)
			var idle_w:=clampf(1.0-mb,0.0,1.0)
			var b_pelvis:=view.get("pelvis") as Node3D
			if is_instance_valid(b_pelvis):
				b_pelvis.position.y=float(view.pelvis_y0)+sin(now*2.3)*0.035*idle_w
				b_pelvis.rotation.z=sin(now*1.1)*0.025*idle_w
			var b_torso:=view.get("torso") as Node3D
			if is_instance_valid(b_torso):
				b_torso.rotation.x=sin(now*2.3-0.35)*0.042+mb*0.09+swing_torso_x
				b_torso.rotation.y=(cos(st_b)*0.08*mb)+(sin(now*0.9)*0.065*idle_w)+swing_torso_y
			var arm_l:=view.get("arm_l") as Node3D
			var arm_r:=view.get("arm_r") as Node3D
			if is_instance_valid(arm_l):
				arm_l.rotation.x=-step_sin*0.32*mb+sin(now*1.8+0.8)*0.065-swing_torso_x*0.6
				arm_l.rotation.z=0.06+sin(now*1.1+0.4)*0.04*idle_w+bass*0.10
			if is_instance_valid(arm_r):
				# Full wind-up + smash Banhammer swing on every attack and EMP pulse!
				var r_idle:=sin(now*2.3-0.7)*0.065*idle_w if (hc<=0.001 and hsw<=0.001) else 0.0
				arm_r.rotation.x=step_sin*0.24*mb+swing_arm_x+r_idle-0.04
				arm_r.rotation.z=sin(now*1.1)*0.03*idle_w
			var wing_l:=view.get("wing_l") as Node3D
			var wing_r:=view.get("wing_r") as Node3D
			if is_instance_valid(wing_l) and is_instance_valid(wing_r):
				var wflap:=sin(now*3.0)*0.08+bass*0.24+beat*0.18
				wing_l.rotation.y=wflap
				wing_r.rotation.y=-wflap
				wing_l.rotation.z=wflap*0.45
				wing_r.rotation.z=-wflap*0.45
			var b_head:=view.get("head") as Node3D
			if is_instance_valid(b_head):
				b_head.rotation.y=sin(now*1.3+float(view.phase))*0.15
				b_head.rotation.x=sin(now*2.6)*0.045+beat*0.08-0.02
				b_head.rotation.z=sin(now*0.95+float(view.phase))*0.065*idle_w
			var hair_l:=view.get("hair_l") as Node3D
			var hair_r:=view.get("hair_r") as Node3D
			if is_instance_valid(hair_l) and is_instance_valid(hair_r):
				var hsway:=sin(now*3.8+float(view.phase))*0.11+mb*0.22
				hair_l.rotation.x=hsway+absf(step_sin)*0.16*mb
				hair_r.rotation.x=sin(now*3.8+float(view.phase)+0.6)*0.11+mb*0.22+absf(step_sin)*0.16*mb
				hair_l.rotation.z=sin(now*2.0)*0.045
				hair_r.rotation.z=-sin(now*2.0+0.4)*0.045
			if observed and mb>0.25 and float(view.step_dust_cd)<=0.0:
				var back_b:=-Vector3(sin(float(unit.yaw)),0.0,cos(float(unit.yaw)))
				effects.dust(unit.pos,back_b,true)
				view.step_dust_cd=0.42
			var h_out:=view.get("boss_halo_out") as Node3D
			if is_instance_valid(h_out):
				h_out.rotation=Vector3(PI*0.5+sin(now*1.4)*0.07,cos(now*0.9)*0.06,now*(0.9+bass*2.4))
				h_out.scale=Vector3.ONE*(1.0+bass*0.22+beat*0.18)
			var h_in:=view.get("boss_halo_in") as Node3D
			if is_instance_valid(h_in):
				h_in.rotation=Vector3(PI*0.5+cos(now*1.7)*0.09,sin(now*1.2)*0.08,-now*(1.4+mid*2.8))
				h_in.scale=Vector3.ONE*(1.0+mid*0.20+high*0.14)
			var mons:=view.get("boss_monoliths") as Node3D
			if is_instance_valid(mons):
				mons.rotation.y=now*(0.7+mid*1.6)
				mons.position.y=3.4+sin(now*3.1)*(0.22+mid*0.35)
			var bl:=view.get("boss_light") as OmniLight3D
			if is_instance_valid(bl):
				bl.light_energy=2.0+bass*3.8+beat*2.4
				bl.omni_range=15.0+bass*7.0
			var motes:=view.get("boss_motes") as Node3D
			if is_instance_valid(motes):
				var mote_boost:=1.0+bass*1.6+mid*0.9
				for mch in motes.get_children():
					var mn:=mch as Node3D
					if is_instance_valid(mn):
						var a0:=float(mn.get_meta("mote_ang",0.0))
						var r0:=float(mn.get_meta("mote_rad",1.7))
						var y0:=float(mn.get_meta("mote_y0",2.5))
						var spd:=float(mn.get_meta("mote_spd",1.0))*mote_boost
						var ang:=a0+now*spd
						mn.position=Vector3(cos(ang)*r0,y0+sin(now*2.4+a0)*(0.30+beat*0.28),sin(ang)*r0)
						mn.rotation.y=now*2.6+a0
						mn.rotation.x=now*1.7+a0
		elif view.kind in ["eva_mech","gendo_mech"] and not is_rover and is_instance_valid(view.get("pelvis")):
			var heave_m:float=float(view.heave)
			var heave_vm:float=float(view.heave_v)
			heave_vm+=(-76.0*heave_m-11.2*heave_vm)*sdt
			heave_m=clampf(heave_m+heave_vm*sdt,-0.05,0.40)
			view.heave=heave_m
			view.heave_v=clampf(heave_vm,-4.8,4.8)
			_animate_biped(view, unit, mb, now, kick, float(view.hit_jolt), true)
			if et>0.0 and str(view.emote_kind)=="promote":
				model.position.y=sin(em_prog*PI)*0.16
			if observed and mb>0.35 and float(view.step_dust_cd)<=0.0:
				var back_em:=-Vector3(sin(float(unit.yaw)),0.0,cos(float(unit.yaw)))
				effects.dust(unit.pos,back_em,true)
				view.step_dust_cd=0.38
		elif is_veh or view.kind=="scout" or is_rover:
			var k_rot:float=50.0 if is_veh else 66.0
			var c_rot:float=8.4 if is_veh else 10.2
			var pitch:float=float(view.pitch)
			var pitch_v:float=float(view.pitch_v)
			pitch_v+=(-k_rot*pitch-c_rot*pitch_v)*sdt
			pitch=clampf(pitch+pitch_v*sdt,-0.34,0.34)
			view.pitch=pitch
			view.pitch_v=clampf(pitch_v,-6.5,6.5)
			var roll:float=float(view.roll)
			var roll_v:float=float(view.roll_v)
			roll_v+=(-k_rot*roll-c_rot*roll_v)*sdt
			roll=clampf(roll+roll_v*sdt,-0.34,0.34)
			view.roll=roll
			view.roll_v=clampf(roll_v,-6.5,6.5)
			var heave:float=float(view.heave)
			var heave_v:float=float(view.heave_v)
			heave_v+=(-76.0*heave-11.2*heave_v)*sdt
			heave=clampf(heave+heave_v*sdt,-0.05,0.40)
			view.heave=heave
			view.heave_v=clampf(heave_v,-4.8,4.8)
			var st_m:=float(view.stride)*0.65
			var is_mech_kind:bool=view.kind in ["eva_mech","gendo_mech"]
			var mech_stomp:=absf(sin(st_m))*0.14*mb if is_mech_kind else 0.0
			var mech_sway:=sin(st_m)*0.07*mb if is_mech_kind else 0.0
			model.rotation.x=pitch-kick*(0.06 if is_veh else 0.03)+lunge*0.22
			model.rotation.z=roll+float(view.lean)
			model.position.y=maxf(0.0,heave)+mech_stomp
			model.rotation.y=mech_sway
			model.scale=Vector3.ONE
			if is_mech_kind and observed and mb>0.35 and float(view.step_dust_cd)<=0.0:
				var back_m:=-Vector3(sin(float(unit.yaw)),0.0,cos(float(unit.yaw)))
				effects.dust(unit.pos,back_m,true)
				view.step_dust_cd=0.38
			if is_veh and not is_mech_kind and observed and float(view.get("prev_speed",0.0))>0.65 and mb>0.25 and float(view.get("tread_cd",0.0))<=0.0:
				var is_heavy_veh:bool=view.kind in ["mammoth_zhek","craft","howitzer","neuro"]
				effects.spawn_tread_mark(unit.pos, float(unit.yaw), is_heavy_veh)
				view["tread_cd"]=0.22 if is_heavy_veh else 0.26
			if et>0.0 and str(view.emote_kind)=="promote":
				model.position.y=maxf(0.0,heave)+sin(em_prog*PI)*0.16
				model.rotation.x=pitch-kick*(0.06 if is_veh else 0.03)+lunge*0.22-sin(em_prog*PI)*0.12
		elif view.kind=="drone":
			_animate_biped(view, unit, mb, now, kick, float(view.hit_jolt), false)
			if observed and mb>0.35 and float(view.step_dust_cd)<=0.0:
				var back_d:=-Vector3(sin(float(unit.yaw)),0.0,cos(float(unit.yaw)))
				effects.dust(unit.pos,back_d,false)
				view.step_dust_cd=0.26
			var qnode:=view.get("quadrotor") as Node3D
			if is_instance_valid(qnode):
				var qp0:=Vector3(view.get("quad_pos0", qnode.position))
				var qbob:=sin(now*4.6+float(view.phase))*0.065
				qnode.position=Vector3(qp0.x, qp0.y+qbob, qp0.z)
				qnode.rotation.x=clampf(mb*0.24, 0.0, 0.28)-kick*0.08
				qnode.rotation.z=clampf(-float(view.turn_rate)*0.09, -0.30, 0.30)
				qnode.rotation.y=0.0
			if et>0.0:
				var dt_torso:=view.get("torso") as Node3D
				if str(view.emote_kind)=="promote":
					model.position.y=sin(em_prog*PI)*0.18
					if is_instance_valid(qnode):
						qnode.rotation.y=(1.0-em_prog)*TAU
				elif is_instance_valid(dt_torso):
					dt_torso.rotation.x-=sin(em_prog*PI)*0.22
					dt_torso.rotation.y+=sin(em_prog*TAU*2.0)*0.18
		else:
			_animate_biped(view, unit, mb, now, kick, float(view.hit_jolt), false)
			if et>0.0:
				var ft_torso:=view.get("torso") as Node3D
				if str(view.emote_kind)=="promote":
					model.position.y=sin(em_prog*PI)*0.22
					if is_instance_valid(ft_torso):
						ft_torso.rotation.y=(1.0-em_prog)*TAU
				elif is_instance_valid(ft_torso):
					ft_torso.rotation.x-=sin(em_prog*PI)*0.26
					ft_torso.rotation.y+=sin(em_prog*TAU*2.0)*0.22
			if observed and mb>0.35 and float(view.step_dust_cd)<=0.0:
				var back_f:=-Vector3(sin(float(unit.yaw)),0.0,cos(float(unit.yaw)))
				effects.dust(unit.pos,back_f,false)
				view.step_dust_cd=0.26
		if observed and float(unit.get("emp_timer",0.0))>0.05 and float(view.emp_cd)<=0.0:
			effects.spawn_emp_sparks(unit.pos+Vector3.UP*(0.85 if is_veh else 0.65))
			view.emp_cd=0.26
		# Articulated turrets, barrels, wheels, carrier deck & Mammoth spiral drill
		var turret_n:=view.get("turret") as Node3D
		var head_n:=view.get("head") as Node3D
		if is_instance_valid(turret_n) or is_instance_valid(head_n):
			var tgt_id:int=int(unit.get("target_id",-1))
			if tgt_id>=0:
				var tgt:Dictionary=sim._entity(str(unit.get("target_type","")),tgt_id)
				if not tgt.is_empty():
					var tpos:=Vector3.ZERO
					if tgt.has("pos"):
						tpos=Vector3(tgt.pos)
					elif tgt.has("rect") and is_instance_valid(sim.grid):
						var tr:Rect2i=tgt.rect
						tpos=(sim.grid.cell_center(tr.position)+sim.grid.cell_center(tr.end-Vector2i.ONE))*0.5
					if tpos!=Vector3.ZERO:
						var aim_d:=Vector3(tpos.x-float(unit.pos.x),0.0,tpos.z-float(unit.pos.z))
						if aim_d.length_squared()>0.04:
							view["aim_world_yaw"]=atan2(aim_d.x,aim_d.z)
							view["aim_hold"]=1.6
			var a_hold:float=maxf(0.0,float(view.get("aim_hold",0.0))-dt)
			view["aim_hold"]=a_hold
			var rel_yaw:=wrapf(float(view.get("aim_world_yaw",float(unit.yaw)))-float(view.body.rotation.y),-PI,PI) if a_hold>0.0 else 0.0
			if is_instance_valid(turret_n):
				turret_n.rotation.y=lerp_angle(turret_n.rotation.y,rel_yaw,clampf(dt*(7.5 if a_hold>0.0 else 3.5),0.0,1.0))
			if is_instance_valid(head_n):
				var idle_scan:=sin(now*1.8+float(view.phase))*0.14*(1.0-clampf(mb,0.0,1.0))
				var h_goal:=clampf(rel_yaw,-0.55,0.55) if a_hold>0.0 else idle_scan
				head_n.rotation.y=lerp_angle(head_n.rotation.y,h_goal,clampf(dt*6.0,0.0,1.0))
				if bool(view.get("is_zombie_5g",false)):
					head_n.rotation.z=sin(now*6.3+float(view.phase))*0.22
					head_n.rotation.x=0.16+cos(now*5.1+float(view.phase))*0.12
		var zh_n:=view.get("zombie_halo") as Node3D
		if is_instance_valid(zh_n):
			zh_n.position.y=1.54+sin(now*4.2+float(view.phase))*0.05
			zh_n.rotation.y+=dt*2.4
			zh_n.scale=Vector3.ONE*(0.92+0.12*sin(now*6.0+float(view.phase)))
		var recoil_dist:=0.26 if view.kind in ["craft","howitzer","mammoth_zhek"] else 0.15
		for b_entry:Dictionary in (view.get("barrels",[]) as Array):
			var bn:=b_entry.get("node") as Node3D
			if not is_instance_valid(bn):continue
			var bk:=maxf(0.0,float(b_entry.get("kick",0.0))-dt*5.2)
			b_entry["kick"]=bk
			bn.position=Vector3(b_entry.get("pos0",bn.position))+Vector3(0.0,0.0,-bk*recoil_dist)
		var wheel_rate:=4.6 if view.kind=="scout" else 3.2
		var spd_w:float=float(view.prev_speed)
		if spd_w>0.02:
			for wn:Node3D in (view.get("wheels",[]) as Array):
				if is_instance_valid(wn):
					wn.rotation.x+=spd_w*dt*wheel_rate
		var drill_n:=view.get("drill") as Node3D
		if is_instance_valid(drill_n):
			var d_spin:=9.5 if (mb>0.15 or float(view.get("aim_hold",0.0))>0.1) else 2.6
			drill_n.rotation.z+=dt*d_spin
			if observed and (mb>0.15 or float(view.get("aim_hold",0.0))>0.1) and randf()<dt*6.5:
				effects.spawn_drill_sparks(drill_n.global_position)
		var radar_n:=view.get("radar") as Node3D
		if is_instance_valid(radar_n):
			radar_n.rotation.y+=dt*2.3
		for r_n:Node3D in (view.get("rotors",[]) as Array):
			if is_instance_valid(r_n):
				r_n.rotation.y+=dt*24.0
		var md_arr:Array=view.get("minidrones",[])
		for mi in md_arr.size():
			var md_e:Dictionary=md_arr[mi]
			var md_n:=md_e.get("node") as Node3D
			if is_instance_valid(md_n):
				var p0:=Vector3(md_e.get("pos0",md_n.position))
				var ph:=now*4.2+float(view.phase)+float(mi)*2.1
				md_n.position=Vector3(p0.x,p0.y+sin(ph)*0.08,p0.z)
				md_n.rotation.z=sin(ph*0.7)*0.09
				md_n.rotation.x=cos(ph*0.6)*0.07
		if observed and float(unit.max_hp)>0.0:
			var ratio:=float(unit.hp)/float(unit.max_hp)
			if ratio<0.5 and float(view.smoke_cd)<=0.0:
				var critical:=ratio<0.25
				effects.damage_smoke(unit.pos+Vector3.UP*(0.85 if is_veh else 0.65),critical)
				view.smoke_cd=0.26 if critical else 0.52

func sync(selected:Array)->void:
	if not is_instance_valid(sim):return
	var now_ms:=Time.get_ticks_msec()
	for id in views.keys():
		if not sim.units.has(id):
			var dead_v:Dictionary=views[id]
			if str(dead_v.kind)=="rkn_boss" and is_instance_valid(dead_v.get("body")):
				var db_body:CharacterBody3D=dead_v.body
				db_body.collision_layer=0
				var sel_r:Node=db_body.get_node_or_null("Selected")
				if sel_r!=null:sel_r.visible=false
				var sh_r:Node=db_body.get_node_or_null("ContactShadow")
				if sh_r!=null:sh_r.visible=false
				dying_bosses.append({
					"body":db_body,
					"model":dead_v.get("model"),
					"wing_l":dead_v.get("wing_l"),
					"wing_r":dead_v.get("wing_r"),
					"age":0.0,
					"life":2.35,
					"next_fx":0.0
				})
				effects.spawn_ban_shockwave(db_body.position, 5.5)
				if is_instance_valid(sound):sound.play("ban_hammer", 0.0, 0.85, 0.25)
			else:
				_discard(dead_v.body)
			views.erase(id)
	var chosen:={}
	for id in selected:chosen[id]=true
	for id in sim.units:
		var unit:Dictionary=sim.units[id]
		var exp_ucs:int=int(unit.faction) if bool(unit.get("ally",false)) else int(sim.economy.color_for(int(unit.team)))
		if views.has(id) and (unit.kind!=views[id].kind or unit.faction!=views[id].faction or int(views[id].get("color_slot",-1))!=exp_ucs):
			_discard(views[id].body)
			views.erase(id)
		if not views.has(id):
			views[id]=_create(unit)
		var view:Dictionary=views[id]
		var body:CharacterBody3D=view.body
		var model:Node3D=view.model
		var old_pos:=body.position
		var distance:=old_pos.distance_to(unit.pos)
		var sync_dt:float=clampf(float(now_ms-int(view.last_sync_ms))*0.001,0.012,0.12)
		view.last_sync_ms=now_ms
		var observed:bool=fog==null or fog.entity_visible("unit",id)
		body.visible=observed
		body.collision_layer=4 if observed else 0
		if interpolate_remote and distance<4.0:
			body.position=old_pos.lerp(unit.pos,0.55)
			body.rotation.y=lerp_angle(body.rotation.y,float(unit.yaw),0.45)
		else:
			body.position=unit.pos
			body.rotation.y=unit.yaw
		view.team=unit.team
		view.ring.visible=int(unit.team)==int(sim.local_team) and chosen.has(id)
		var yaw_delta:=wrapf(float(unit.yaw)-float(view.prev_yaw),-PI,PI)
		view.prev_yaw=float(unit.yaw)
		var is_veh:bool=unit.kind in Models.VEHICLES
		var speed:float=clampf(distance/sync_dt,0.0,12.0) if distance<1.6 else 0.0
		var accel:float=speed-float(view.prev_speed)
		view.prev_speed=speed
		view.turn_rate=lerpf(float(view.turn_rate),clampf(yaw_delta/sync_dt,-8.0,8.0),0.45)
		var moving:=distance>0.002 and distance<1.6
		view.target_move=clampf(speed/5.0,0.0,1.35) if moving else 0.0
		if is_veh or unit.kind=="scout":
			if absf(accel)>0.45:
				var squat:float=clampf(accel,-6.0,6.0)
				view.pitch_v=float(view.pitch_v)-(squat*0.26 if squat>0.0 else squat*0.36)
			if absf(yaw_delta)>0.008:
				var target_lean:=clampf(-yaw_delta*(0.85 if unit.kind=="scout" else 0.35),-0.28,0.28)
				view.lean=lerpf(float(view.lean),target_lean,0.35)
				view.roll_v=float(view.roll_v)-clampf(yaw_delta*(1.0+speed*0.35),-1.8,1.8)
		if moving:
			view.stride=float(view.stride)+distance*(2.2 if unit.kind in ["eva_mech","gendo_mech"] else 5.4)
			view.phase+=distance*7.9
			if is_veh:
				view.heave_v=float(view.heave_v)+sin(view.phase*1.7)*0.16
			if observed and (is_veh or unit.kind=="scout") and float(view.dust_cd)<=0.0:
				var back:Vector3=(old_pos-Vector3(unit.pos)).normalized()
				var side_v:Vector3=Vector3(-back.z,0.0,back.x)*(0.42 if (int(unit.id+int(view.phase*4.0))%2==0) else -0.42)
				effects.dust(Vector3(unit.pos)+back*0.62+(side_v if is_veh else Vector3.ZERO),back,is_veh)
				view.dust_cd=(0.14 if effects.quality_level<=0 else 0.075) if is_veh else 0.14

func order_marker(pos:Vector3,attack:bool)->void:
	effects.marker(pos,attack)

func _fire(origin:Vector3,target:Vector3,weapon:String,faction:int)->void:
	if fog!=null and not fog.segment_visible(origin,target):return
	var best_id:int=-1
	var best_d2:=2.6
	for id in views:
		var d2:float=views[id].body.position.distance_squared_to(Vector3(origin.x,0.0,origin.z))
		if d2<best_d2:
			best_d2=d2
			best_id=id
	var is_boss_shot:bool=best_id>=0 and str(views[best_id].kind)=="rkn_boss"
	if is_boss_shot:
		var bv:Dictionary=views[best_id]
		var b_head:=bv.get("head") as Node3D
		var eye_l:Vector3
		var eye_r:Vector3
		if is_instance_valid(b_head):
			eye_l=b_head.to_global(Vector3(-0.112,0.42,0.25))
			eye_r=b_head.to_global(Vector3(0.112,0.42,0.25))
		else:
			var byaw:=float(bv.body.rotation.y)
			var fwd:=Vector3(sin(byaw),0.0,cos(byaw))
			var right:=Vector3(cos(byaw),0.0,-sin(byaw))
			var base_e:Vector3=bv.body.global_position+Vector3.UP*4.98+fwd*0.50
			eye_l=base_e-right*0.14
			eye_r=base_e+right*0.14
		# Twin laser beams straight from Roskomnadzor-chan's eyes!
		effects.fire(eye_l,target,"beam",faction)
		effects.fire(eye_r,target,"beam",faction)
		effects.spawn_emp_sparks((eye_l+eye_r)*0.5)
		if fog==null or fog.world_visible(target):
			effects.spawn_ban_shockwave(target, 2.8)
		if is_instance_valid(sound):
			sound.play("ban_hammer", -3.5 + sound.atten_for(target), 1.06, 0.25)
	else:
		effects.fire(origin,target,weapon,faction)
		if best_id>=0 and str(views[best_id].kind) in ["rkn_obelisk","gendo_mech"] and (fog==null or fog.world_visible(target)):
			effects.spawn_ban_shockwave(target, 2.1 if str(views[best_id].kind)=="gendo_mech" else 1.9)
	if is_instance_valid(sound):sound.play_weapon(weapon, origin)
	if best_id>=0:
		var v:Dictionary=views[best_id]
		var d_aim:=Vector3(target.x-origin.x,0.0,target.z-origin.z)
		if d_aim.length_squared()>0.01:
			v["aim_world_yaw"]=atan2(d_aim.x,d_aim.z)
			v["aim_hold"]=2.6
		var b_arr:Array=v.get("barrels",[])
		if b_arr.size()>=2:
			var b_idx:int=int(v.get("barrel_alt",0))%b_arr.size()
			b_arr[b_idx]["kick"]=1.0
			var other_idx:int=(b_idx+1)%b_arr.size()
			b_arr[other_idx]["kick"]=maxf(float(b_arr[other_idx].get("kick",0.0)),0.25)
			v["barrel_alt"]=b_idx+1
		elif b_arr.size()==1:
			b_arr[0]["kick"]=1.0
		var heavy_shot:bool=weapon in ["shell","beam"]
		if weapon=="blade" or str(v.kind)=="scout":
			v["lunge"]=1.0
			v.recoil=0.0
			v.pitch_v=float(v.pitch_v)+2.8
			v.heave_v=float(v.heave_v)+0.55
		elif str(v.kind)=="rkn_boss":
			v["hammer_swing"]=1.0
			v["lunge"]=0.65
			v.recoil=1.0
		else:
			v.recoil=1.0 if heavy_shot else 0.62
			var is_veh:bool=v.kind in Models.VEHICLES
			if is_veh or v.kind=="scout":
				v.pitch_v=float(v.pitch_v)-(3.8 if heavy_shot else 1.25)
				if heavy_shot:
					v.heave_v=float(v.heave_v)+0.65
	elif on_turret_fire.is_valid():
		on_turret_fire.call(origin)

func _explode(pos:Vector3,heavy:bool)->void:
	if fog!=null and not fog.world_visible(pos):return
	effects.burst(pos,heavy)
	if sim != null and is_instance_valid(sim.grid):
		var ec: Vector2i = sim.grid.world_to_cell(pos)
		var in_water: bool = bool(sim.grid.is_inside(ec)) and int(sim.grid.kind_at(ec)) == int(sim.grid.Tile.WATER)
		if not in_water and heavy:
			for dcell: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var nc := ec + dcell
				if bool(sim.grid.is_inside(nc)) and int(sim.grid.kind_at(nc)) == int(sim.grid.Tile.WATER):
					in_water = true
					break
		if in_water:
			effects.spawn_water_splash(Vector3(pos.x, -0.06, pos.z), heavy)
			if is_instance_valid(sound): sound.play_water_splash(heavy, pos)
	if is_instance_valid(sound):sound.play_burst(heavy, pos)
	var blast_rad:float=10.5 if heavy else 4.5
	var blast_pow:float=4.6 if heavy else 1.9
	for id in views:
		var v:Dictionary=views[id]
		if not (v.kind in Models.VEHICLES or v.kind=="scout"):continue
		var upos:Vector3=v.body.position
		var diff:=Vector3(upos.x-pos.x,0.0,upos.z-pos.z)
		var dist:=diff.length()
		if dist>blast_rad:continue
		var falloff:float=1.0-dist/blast_rad
		var yaw:float=float(v.body.rotation.y)
		var fwd:=Vector3(sin(yaw),0.0,cos(yaw))
		var rgt:=Vector3(cos(yaw),0.0,-sin(yaw))
		var dir:Vector3=diff/maxf(0.25,dist)
		v.pitch_v=float(v.pitch_v)-dir.dot(fwd)*blast_pow*falloff
		v.roll_v=float(v.roll_v)+dir.dot(rgt)*blast_pow*falloff
		v.heave_v=float(v.heave_v)+(1.8 if heavy else 0.7)*falloff
