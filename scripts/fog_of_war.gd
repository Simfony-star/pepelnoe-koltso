extends Node3D

signal coverage_changed

const MASK_SHADER := preload("res://scripts/field_visibility.gdshader")
const SINGLE_CELL := 1 | (1 << 8)
const UNIT_VISION := {"scout":10,"drone":8,"buggy":7,"neuro":7,"apc":7,"craft":7,"alisa_hero":9}
const BUILDING_VISION := {"yard":7,"turret":7,"refinery":5,"generator":5,"barracks":5,"factory":6,"jammer":4}

var grid:Node
var local_team:int=0
var economy:Node
var combat:Node
var visible_cells:=PackedByteArray()
var explored_cells:=PackedByteArray()
var revision:=0

var _width:=0
var _emitters:Array[Vector4i]=[]
var _pixels:=PackedByteArray()
var _texture:ImageTexture
var _material:=ShaderMaterial.new()
var _screen:MeshInstance3D
var reveals:Array[Dictionary]=[]

func add_reveal(world_pos:Vector3,radius_cells:int,duration:float)->void:
	if not is_instance_valid(grid):return
	var c:Vector2i=grid.world_to_cell(world_pos)
	if _inside(c):
		reveals.append({"cell":c,"radius":radius_cells,"ttl":duration})
		refresh()

func tick_reveals(dt:float)->void:
	if reveals.is_empty():return
	var changed:=false
	for i in range(reveals.size()-1,-1,-1):
		reveals[i].ttl=float(reveals[i].ttl)-dt
		if float(reveals[i].ttl)<=0.0:
			reveals.remove_at(i)
			changed=true
	if changed:refresh()

func setup(map:Node,base:Node,army:Node)->void:
	grid=map
	economy=base
	combat=army
	_width=int(grid.CELLS)
	visible_cells.resize(_width*_width)
	explored_cells.resize(visible_cells.size())
	_pixels.resize(visible_cells.size()*2)
	visible_cells.fill(0)
	explored_cells.fill(0)
	_pixels.fill(0)
	_emitters.clear()
	revision=0
	_texture=ImageTexture.create_from_image(Image.create_from_data(_width,_width,false,Image.FORMAT_RG8,_pixels))
	_material.shader=MASK_SHADER
	_material.render_priority=126
	_material.set_shader_parameter("coverage_mask",_texture)
	_material.set_shader_parameter("field_span",float(grid.STEP)*_width)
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
	if int(record.get("team",0))==local_team:return true
	if kind!="building":return world_visible(record.pos)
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
		if int(b.get("team",0))!=local_team:continue
		var rect:Rect2i=b.rect
		var reach:int=BUILDING_VISION.get(b.kind,5) if b.ready else 2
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
		_pixels[i*2]=255 if visible_cells[i]!=0 else 0
		_pixels[i*2+1]=255 if explored_cells[i]!=0 else 0
	_texture.update(Image.create_from_data(_width,_width,false,Image.FORMAT_RG8,_pixels))
	revision+=1
	coverage_changed.emit()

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
