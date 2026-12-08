extends Node3D

signal coverage_changed

const MASK_SHADER := preload("res://scripts/field_visibility.gdshader")
const SINGLE_CELL := 1 | (1 << 8)
const UNIT_VISION := {"scout":10,"drone":8,"streamer":7,"buggy":7,"neuro":8,"carrier":9,"eva_mech":10,"alisa_hero":9,"survivor":7,"barista":7,"engineer":6,"apc":7,"craft":8,"howitzer":9,"mammoth_zhek":9,"rkn_rover":7,"rkn_censor":8,"rkn_enforcer":7,"rkn_firewall":8,"rkn_obelisk":9,"rkn_boss":11,"gendo_mech":10}
const BUILDING_VISION := {"yard":7,"turret":7,"refinery":5,"generator":5,"barracks":5,"factory":6,"jammer":4,"sound_stage":4,"metro_feeder":4,"proxy_core":5,"gost_breaker":5}
const SOFT_BAND := 2.8

var grid:Node
var local_team:int=0
var economy:Node
var combat:Node
var visible_cells:=PackedByteArray()
var explored_cells:=PackedByteArray()
var revision:=0
var paused:=false

var _width:=0
var _mask_size:=0
var _emitters:Array[Vector4i]=[]
var _pixels:=PackedByteArray()
var _tgt_vis:=PackedFloat32Array()
var _tgt_exp:=PackedFloat32Array()
var _prev_tgt_vis:=PackedFloat32Array()
var _blend_parity:=0
var _blend_idle:=0
var _cur_vis:=PackedFloat32Array()
var _cur_exp:=PackedFloat32Array()
var _visual_sample_cd:=0.0
var _blend_accum:=0.0
var _visual_dirty:=false
var _image:Image
var _texture:ImageTexture
var _material:=ShaderMaterial.new()
var _screen:MeshInstance3D
var reveals:Array[Dictionary]=[]
var reveal_enemy_buildings:=false

func add_reveal(world_pos:Vector3,radius_cells:int,duration:float)->void:
	if not is_instance_valid(grid):return
	var c:Vector2i=grid.world_to_cell(world_pos)
	if not _inside(c):return
	for r:Dictionary in reveals:
		if str(r.get("key",""))=="" and Vector2i(r.cell)==c and int(r.radius)>=radius_cells:
			r.ttl=maxf(float(r.ttl),duration)
			return
	reveals.append({"cell":c,"radius":radius_cells,"ttl":duration})
	_visual_sample_cd=0.0
	refresh()

func upsert_reveal(key:String,world_pos:Vector3,radius_cells:int,duration:float)->void:
	if not is_instance_valid(grid):return
	var c:Vector2i=grid.world_to_cell(world_pos)
	if not _inside(c):return
	for r:Dictionary in reveals:
		if str(r.get("key",""))==key:
			r.ttl=maxf(float(r.ttl),duration)
			if Vector2i(r.cell)!=c or int(r.radius)!=radius_cells:
				r.cell=c
				r.radius=radius_cells
				_visual_sample_cd=0.0
				refresh()
			return
	reveals.append({"key":key,"cell":c,"radius":radius_cells,"ttl":duration})
	_visual_sample_cd=0.0
	refresh()

func tick_reveals(dt:float)->void:
	if reveals.is_empty():return
	var changed:=false
	for i in range(reveals.size()-1,-1,-1):
		reveals[i].ttl=float(reveals[i].ttl)-dt
		if float(reveals[i].ttl)<=0.0:
			reveals.remove_at(i)
			changed=true
	if changed:
		_visual_sample_cd=0.0
		refresh()

func setup(map:Node,base:Node,army:Node)->void:
	grid=map
	economy=base
	combat=army
	_width=int(grid.CELLS)
	_mask_size=_width*2
	visible_cells.resize(_width*_width)
	explored_cells.resize(visible_cells.size())
	var tex_len:=_mask_size*_mask_size
	_pixels.resize(tex_len*2)
	_tgt_vis.resize(tex_len)
	_tgt_exp.resize(tex_len)
	_cur_vis.resize(tex_len)
	_cur_exp.resize(tex_len)
	visible_cells.fill(0)
	explored_cells.fill(0)
	_pixels.fill(0)
	_tgt_vis.fill(0.0)
	_tgt_exp.fill(0.0)
	_cur_vis.fill(0.0)
	_cur_exp.fill(0.0)
	_emitters.clear()
	revision=0
	reveal_enemy_buildings=false
	_visual_sample_cd=0.0
	_blend_accum=0.0
	_visual_dirty=false
	_image=Image.create_from_data(_mask_size,_mask_size,false,Image.FORMAT_RG8,_pixels)
	_texture=ImageTexture.create_from_image(_image)
	_material.shader=MASK_SHADER
	_material.render_priority=126
	_material.set_shader_parameter("coverage_mask",_texture)
	_material.set_shader_parameter("field_span",float(grid.STEP)*_width)
	_material.set_shader_parameter("mask_texel",1.0/float(_mask_size))
	_material.set_shader_parameter("gl_depth",RenderingServer.get_current_rendering_method()=="gl_compatibility")
	if _screen==null:
		var quad:=QuadMesh.new()
		quad.size=Vector2(2,2)
		_screen=MeshInstance3D.new()
		_screen.name="ScoutingCover"
		_screen.mesh=quad
		_screen.material_override=_material
		_screen.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_screen.ignore_occlusion_culling=true
		_screen.custom_aabb=AABB(Vector3(-1000,-1000,-1000),Vector3(2000,2000,2000))
		add_child(_screen)
	refresh()
	_sample_visual_targets()
	_snap_visual()

func set_night(nf:float)->void:
	if _material!=null:
		_material.set_shader_parameter("night_factor",nf)

func cell_visible(cell:Vector2i)->bool:
	return _inside(cell) and visible_cells[cell.y*_width+cell.x]!=0

func cell_explored(cell:Vector2i)->bool:
	return _inside(cell) and explored_cells[cell.y*_width+cell.x]!=0

func world_visible(at:Vector3)->bool:
	return grid!=null and cell_visible(grid.world_to_cell(at))

func rect_visible(rect:Rect2i)->bool:
	if not rect.has_area() or not _inside(rect.position) or not _inside(rect.end-Vector2i.ONE):
		return false
	for z in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if visible_cells[z*_width+x]==0:return false
	return true

func entity_visible(kind:String,id:int)->bool:
	if not economy or not combat:return false
	var record:Dictionary
	match kind:
		"unit":record=combat.units.get(id,{})
		"building":record=economy.buildings.get(id,{})
		"harvester":record=economy.harvesters.get(id,{})
		_:return false
	if record.is_empty():return false
	var unfixed_repair := kind=="building" and bool(record.get("repair_target",false)) and float(record.get("hp",0.0)) < float(record.get("max_hp",1.0)) - 0.5
	if int(record.get("team",0))==local_team and not unfixed_repair:return true
	if kind!="building":return world_visible(record.pos)
	if reveal_enemy_buildings:return true
	var rect:Rect2i=record.rect
	for z in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if cell_visible(Vector2i(x,z)):return true
	return false

# Test every cell that the shot crosses. Friendly shots into a blind corner
# must not display a tracer leading to a target that the player cannot see.
func segment_visible(a:Vector3,b:Vector3)->bool:
	if not world_visible(a) or not world_visible(b):return false
	var step:float=grid.STEP
	var half:=step*_width*0.5
	var start:=(Vector2(a.x,a.z)+Vector2.ONE*half)/step
	var finish:=(Vector2(b.x,b.z)+Vector2.ONE*half)/step
	var c:=Vector2i(start.floor())
	var end:=Vector2i(finish.floor())
	var delta:=finish-start
	var direction:=Vector2i(signi(end.x-c.x),signi(end.y-c.y))
	var jump:=Vector2(INF,INF)
	var edge:=Vector2(INF,INF)
	if direction.x!=0:
		jump.x=absf(1.0/delta.x)
		edge.x=((c.x+1.0-start.x) if direction.x>0 else (start.x-c.x))*jump.x
	if direction.y!=0:
		jump.y=absf(1.0/delta.y)
		edge.y=((c.y+1.0-start.y) if direction.y>0 else (start.y-c.y))*jump.y
	while c!=end:
		if c.y==end.y or (c.x!=end.x and edge.x<edge.y):
			c.x+=direction.x
			edge.x+=jump.x
		elif c.x==end.x or edge.y<edge.x:
			c.y+=direction.y
			edge.y+=jump.y
		else:
			if not cell_visible(c+Vector2i(direction.x,0)) or not cell_visible(c+Vector2i(0,direction.y)):
				return false
			c+=direction
			edge+=jump
		if not cell_visible(c):return false
	return true

func refresh()->void:
	if not grid:return
	# Each observer is a rectangle and a radius measured from its closest cell.
	# Its signature changes only on crossing a grid edge or completing a building.
	var next:Array[Vector4i]=[]
	for b:Dictionary in economy.buildings.values():
		var is_mine:=int(b.get("team",0))==local_team and not (bool(b.get("repair_target",false)) and float(b.hp) < float(b.max_hp) - 0.5)
		if not is_mine and not reveal_enemy_buildings:continue
		var rect:Rect2i=b.rect
		var reach:int=(BUILDING_VISION.get(b.kind,5) if b.ready else 2) if is_mine else 2
		next.append(Vector4i(rect.position.x,rect.position.y,rect.size.x | (rect.size.y<<8),reach))
	for unit:Dictionary in combat.units.values():
		if int(unit.get("team",0))==local_team:
			var cell:Vector2i=grid.world_to_cell(unit.pos)
			if _inside(cell):
				next.append(Vector4i(cell.x,cell.y,SINGLE_CELL,int(UNIT_VISION.get(unit.kind,6))))
	for h:Dictionary in economy.harvesters.values():
		if int(h.get("team",0))==local_team:
			var cell:Vector2i=grid.world_to_cell(h.pos)
			if _inside(cell):next.append(Vector4i(cell.x,cell.y,SINGLE_CELL,5))
	for m:Dictionary in economy.metro_points:
		if int(m.owner)==local_team:
			var mc:Vector2i=m.cell
			if _inside(mc):next.append(Vector4i(mc.x,mc.y,SINGLE_CELL,5))
	for rev:Dictionary in reveals:
		var rc:Vector2i=rev.cell
		if _inside(rc):next.append(Vector4i(rc.x,rc.y,SINGLE_CELL,int(rev.radius)))
	if revision>0 and next==_emitters:return
	_emitters=next
	var previous:=visible_cells.duplicate()
	visible_cells.fill(0)
	for e:Vector4i in next:
		_reveal(e)
	if revision>0 and previous==visible_cells:return
	for i in visible_cells.size():
		if visible_cells[i]!=0:
			explored_cells[i]=1
	_visual_sample_cd=0.0
	revision+=1
	coverage_changed.emit()

func _process(delta:float)->void:
	if paused or _mask_size<=0 or not is_instance_valid(grid) or not is_instance_valid(economy) or not is_instance_valid(combat):
		return
	var dt:=minf(delta,0.1)
	_visual_sample_cd-=dt
	if _visual_sample_cd<=0.0:
		_sample_visual_targets()
		_visual_sample_cd=0.10
	if _visual_dirty:
		_blend_accum+=dt
		if _blend_accum>=0.08:
			var step_dt:=_blend_accum
			_blend_accum=0.0
			_blend_visual(step_dt)

func _sample_visual_targets()->void:
	if _mask_size<=0 or not is_instance_valid(grid) or not is_instance_valid(economy) or not is_instance_valid(combat):
		return
	_prev_tgt_vis=_tgt_vis.duplicate()
	_tgt_vis.fill(0.0)
	var step:float=float(grid.STEP)
	var span:float=step*float(_width)
	var half:float=span*0.5
	var world_to_tex:float=float(_mask_size)/span
	var cell_to_tex:float=float(_mask_size)/float(_width)
	for b:Dictionary in economy.buildings.values():
		var is_mine:=int(b.get("team",0))==local_team and not (bool(b.get("repair_target",false)) and float(b.hp) < float(b.max_hp) - 0.5)
		if not is_mine and not reveal_enemy_buildings:continue
		var rect:Rect2i=b.rect
		var reach:int=(BUILDING_VISION.get(b.kind,5) if b.ready else 2) if is_mine else 2
		var min_x:float=float(rect.position.x)*cell_to_tex-0.5
		var min_z:float=float(rect.position.y)*cell_to_tex-0.5
		var max_x:float=float(rect.end.x)*cell_to_tex-0.5
		var max_z:float=float(rect.end.y)*cell_to_tex-0.5
		_stamp_rect_soft(min_x,min_z,max_x,max_z,(float(reach)+0.55)*cell_to_tex)
	for unit:Dictionary in combat.units.values():
		if int(unit.get("team",0))==local_team:
			var up:Vector3=unit.pos
			var fx:float=(up.x+half)*world_to_tex-0.5
			var fz:float=(up.z+half)*world_to_tex-0.5
			var vis:float=float(UNIT_VISION.get(unit.kind,6))
			_stamp_circle_soft(fx,fz,(vis+0.55)*cell_to_tex)
	for h:Dictionary in economy.harvesters.values():
		if int(h.get("team",0))==local_team:
			var hp:Vector3=h.pos
			var fx:float=(hp.x+half)*world_to_tex-0.5
			var fz:float=(hp.z+half)*world_to_tex-0.5
			_stamp_circle_soft(fx,fz,(5.0+0.55)*cell_to_tex)
	for m:Dictionary in economy.metro_points:
		if int(m.owner)==local_team:
			var mp:Vector3=grid.cell_center(m.cell)
			var fx:float=(mp.x+half)*world_to_tex-0.5
			var fz:float=(mp.z+half)*world_to_tex-0.5
			_stamp_circle_soft(fx,fz,(5.0+0.55)*cell_to_tex)
	for rev:Dictionary in reveals:
		var rp:Vector3=grid.cell_center(rev.cell)
		var fx:float=(rp.x+half)*world_to_tex-0.5
		var fz:float=(rp.z+half)*world_to_tex-0.5
		_stamp_circle_soft(fx,fz,(float(rev.radius)+0.55)*cell_to_tex)
	if _tgt_vis==_prev_tgt_vis:
		return
	for i in _tgt_vis.size():
		if _tgt_vis[i]>_tgt_exp[i]:
			_tgt_exp[i]=_tgt_vis[i]
	_visual_dirty=true

func _stamp_circle_soft(fx:float,fz:float,r_tex:float)->void:
	var r2:=r_tex*r_tex
	var inner_r:=maxf(0.0,r_tex-SOFT_BAND)
	var inner_r2:=inner_r*inner_r
	var x0:=maxi(0,floori(fx-r_tex))
	var x1:=mini(_mask_size-1,ceili(fx+r_tex))
	var z0:=maxi(0,floori(fz-r_tex))
	var z1:=mini(_mask_size-1,ceili(fz+r_tex))
	for z in range(z0,z1+1):
		var dz:=float(z)-fz
		var dz2:=dz*dz
		var row:=z*_mask_size
		for x in range(x0,x1+1):
			var dx:=float(x)-fx
			var d2:=dx*dx+dz2
			if d2>=r2:continue
			var idx:=row+x
			if d2<=inner_r2:
				_tgt_vis[idx]=1.0
			else:
				var t:=clampf((r_tex-sqrt(d2))/SOFT_BAND,0.0,1.0)
				var val:=t*t*(3.0-2.0*t)
				if val>_tgt_vis[idx]:
					_tgt_vis[idx]=val

func _stamp_rect_soft(min_x:float,min_z:float,max_x:float,max_z:float,r_tex:float)->void:
	var r2:=r_tex*r_tex
	var inner_r:=maxf(0.0,r_tex-SOFT_BAND)
	var inner_r2:=inner_r*inner_r
	var x0:=maxi(0,floori(min_x-r_tex))
	var x1:=mini(_mask_size-1,ceili(max_x+r_tex))
	var z0:=maxi(0,floori(min_z-r_tex))
	var z1:=mini(_mask_size-1,ceili(max_z+r_tex))
	for z in range(z0,z1+1):
		var dz:=0.0
		if float(z)<min_z:dz=min_z-float(z)
		elif float(z)>max_z:dz=float(z)-max_z
		var dz2:=dz*dz
		var row:=z*_mask_size
		for x in range(x0,x1+1):
			var dx:=0.0
			if float(x)<min_x:dx=min_x-float(x)
			elif float(x)>max_x:dx=float(x)-max_x
			var d2:=dx*dx+dz2
			if d2>=r2:continue
			var idx:=row+x
			if d2<=inner_r2:
				_tgt_vis[idx]=1.0
			else:
				var t:=clampf((r_tex-sqrt(d2))/SOFT_BAND,0.0,1.0)
				var val:=t*t*(3.0-2.0*t)
				if val>_tgt_vis[idx]:
					_tgt_vis[idx]=val

func _snap_visual()->void:
	var total:=_mask_size*_mask_size
	for i in total:
		_cur_vis[i]=_tgt_vis[i]
		_cur_exp[i]=_tgt_exp[i]
		_pixels[i*2]=roundi(_cur_vis[i]*255.0)
		_pixels[i*2+1]=roundi(_cur_exp[i]*255.0)
	_upload_mask()
	_visual_dirty=false

func _blend_visual(dt:float)->void:
	# Interlaced: each call blends every other row (with doubled dt), so the cost per call is halved.
	var h:=dt*2.0
	var a_open:=1.0-exp(-6.8*h)
	var a_close:=1.0-exp(-2.4*h)
	var a_exp:=1.0-exp(-5.8*h)
	var any_moving:=false
	for z in range(_blend_parity,_mask_size,2):
		var row:=z*_mask_size
		for x in _mask_size:
			var i:=row+x
			var tv:=_tgt_vis[i]
			var cv:=_cur_vis[i]
			if tv==cv and _tgt_exp[i]==_cur_exp[i]:
				continue
			if absf(tv-cv)>0.0025:
				cv=lerpf(cv,tv,a_open if tv>cv else a_close)
				any_moving=true
			else:
				cv=tv
			_cur_vis[i]=cv
			var te:=_tgt_exp[i]
			var ce:=_cur_exp[i]
			if absf(te-ce)>0.0025:
				ce=lerpf(ce,te,a_exp)
				any_moving=true
			else:
				ce=te
			_cur_exp[i]=ce
			_pixels[i*2]=clampi(roundi(cv*255.0),0,255)
			_pixels[i*2+1]=clampi(roundi(ce*255.0),0,255)
	_blend_parity=1-_blend_parity
	_blend_idle=0 if any_moving else _blend_idle+1
	_upload_mask()
	if _blend_idle>=2:
		_visual_dirty=false

func _upload_mask()->void:
	if _texture!=null and _image!=null and _mask_size>0:
		_image.set_data(_mask_size,_mask_size,false,Image.FORMAT_RG8,_pixels)
		_texture.update(_image)

func _inside(c:Vector2i)->bool:
	return c.x>=0 and c.y>=0 and c.x<_width and c.y<_width

func _reveal(e:Vector4i)->void:
	var right:=e.x+(e.z&255)-1
	var bottom:=e.y+(e.z>>8)-1
	var r:=e.w
	for z in range(maxi(0,e.y-r),mini(_width,bottom+r+1)):
		var dz:=maxi(0,maxi(e.y-z,z-bottom))
		var radius_x:=floori(sqrt(float(r*r-dz*dz)))
		var row:=z*_width
		for x in range(maxi(0,e.x-radius_x),mini(_width,right+radius_x+1)):
			visible_cells[row+x]=1
