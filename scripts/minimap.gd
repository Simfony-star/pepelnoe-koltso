extends Control

signal focused(point: Vector3)
signal order_issued(point: Vector3)

const UNKNOWN := Color("#121a21")
const FRIEND := Color("#4aa8ff")
const ENEMY := Color("#f28a69")
const TERRAIN := [Color("#6e5844"),Color("#3e454b"),Color("#94523e"),Color("#292423"),Color("#4cf5cc"),Color("#417b99")]
var grid: Node
var economy: Node
var combat: Node
var fog: Node
var rig: Node
var raster: Image
var surface: ImageTexture
var memory := PackedInt32Array()
var _rgba := PackedByteArray()
var _vis_lut := PackedByteArray()
var _shroud_lut := PackedByteArray()
var refresh_in := 0.0
var _last_fog_rev := -1
var _ore_refresh_in := 0.0
var drag := false
var pings: Array[Dictionary] = []
var spec_op_markers: Array[Dictionary] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tooltip_text = "ЛКМ — переместить камеру · ПКМ — отправить отряд"

func add_ping(world_pos: Vector3, color: Color = ENEMY) -> void:
	pings.append({"pos": world_pos, "color": color, "age": 0.0, "life": 2.4})
	if pings.size() > 10:
		pings.pop_front()
	queue_redraw()

func bind(grid_: Node, economy_: Node, combat_: Node, fog_: Node, rig_: Node) -> void:
	grid = grid_
	economy = economy_
	combat = combat_
	fog = fog_
	rig = rig_
	var side: int = grid.CELLS
	raster = Image.create_empty(side,side,false,Image.FORMAT_RGBA8)
	raster.fill(UNKNOWN)
	surface = ImageTexture.create_from_image(raster)
	memory.resize(side*side)
	memory.fill(-1)
	_rgba.resize(side * side * 4)
	_vis_lut.resize(TERRAIN.size() * 4)
	_shroud_lut.resize(TERRAIN.size() * 4)
	for k in TERRAIN.size():
		var vc: Color = TERRAIN[k]
		var sc: Color = vc.lerp(UNKNOWN, 0.64)
		var o := k * 4
		_vis_lut[o] = clampi(roundi(vc.r * 255.0), 0, 255)
		_vis_lut[o + 1] = clampi(roundi(vc.g * 255.0), 0, 255)
		_vis_lut[o + 2] = clampi(roundi(vc.b * 255.0), 0, 255)
		_vis_lut[o + 3] = 255
		_shroud_lut[o] = clampi(roundi(sc.r * 255.0), 0, 255)
		_shroud_lut[o + 1] = clampi(roundi(sc.g * 255.0), 0, 255)
		_shroud_lut[o + 2] = clampi(roundi(sc.b * 255.0), 0, 255)
		_shroud_lut[o + 3] = 255
	rebuild_terrain()
	queue_redraw()

func _process(delta: float) -> void:
	if fog == null or not is_visible_in_tree(): return
	var has_pings := not pings.is_empty()
	for i in range(pings.size() - 1, -1, -1):
		pings[i].age = float(pings[i].age) + delta
		if float(pings[i].age) >= float(pings[i].life):
			pings.remove_at(i)
	refresh_in -= delta
	_ore_refresh_in -= delta
	if refresh_in <= 0.0:
		var rev: int = int(fog.revision)
		if rev != _last_fog_rev or _ore_refresh_in <= 0.0:
			_last_fog_rev = rev
			_ore_refresh_in = 1.6
			rebuild_terrain()
		queue_redraw()
		refresh_in = 0.16
	elif has_pings:
		queue_redraw()

func rebuild_terrain() -> void:
	var side: int = grid.CELLS
	var n := side * side
	var exp_arr: PackedByteArray = fog.explored_cells
	var vis_arr: PackedByteArray = fog.visible_cells
	var tiles: PackedByteArray = grid._tiles
	if exp_arr.size() < n or vis_arr.size() < n or tiles.size() < n or _rgba.size() < n * 4:
		return
	var ore_map: Dictionary = economy.ore_left
	var lithium_id: int = grid.Tile.LITHIUM
	var ash_id: int = grid.Tile.ASH
	var max_t := TERRAIN.size() - 1
	for i in n:
		var off := i * 4
		if exp_arr[i] == 0:
			_rgba[off] = 0
			_rgba[off + 1] = 0
			_rgba[off + 2] = 0
			_rgba[off + 3] = 255
		else:
			var vis_now := vis_arr[i] != 0
			if vis_now or memory[i] < 0:
				var tile: int = tiles[i]
				if vis_now and tile == lithium_id:
					var cell := Vector2i(i % side, i / side)
					if int(ore_map.get(cell, 0)) <= 0:
						tile = ash_id
				memory[i] = tile
			var lut_off := clampi(memory[i], 0, max_t) * 4
			var lut := _vis_lut if vis_now else _shroud_lut
			_rgba[off] = lut[lut_off]
			_rgba[off + 1] = lut[lut_off + 1]
			_rgba[off + 2] = lut[lut_off + 2]
			_rgba[off + 3] = 255
	raster.set_data(side, side, false, Image.FORMAT_RGBA8, _rgba)
	surface.update(raster)

func to_map(world: Vector3) -> Vector2:
	var half: float = grid.HALF_WORLD
	return (Vector2(world.x,world.z)/half+Vector2.ONE)*size*0.5

func to_world(pixel: Vector2) -> Vector3:
	var half: float = grid.HALF_WORLD
	var p := (pixel.clamp(Vector2.ZERO,size)/size*2.0-Vector2.ONE)*half
	return Vector3(p.x,0.0,p.y)

func _gui_input(event: InputEvent) -> void:
	if grid == null: return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		drag = event.pressed
		if drag: focused.emit(to_world(event.position))
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		order_issued.emit(to_world(event.position))
		accept_event()
	elif event is InputEventMouseMotion and drag:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			focused.emit(to_world(event.position))
			accept_event()
		else:
			drag = false

func draw_marker(record: Dictionary, kind: String) -> void:
	var lt: int = int(economy.local_team)
	var is_jammer: bool = kind == "building" and str(record.get("kind", "")) in ["jammer", "sound_stage", "metro_feeder", "proxy_core", "gost_breaker"]
	var is_boss: bool = kind == "unit" and str(record.get("kind", "")) == "rkn_boss"
	if record.team != lt and not is_jammer and not is_boss and not fog.entity_visible(kind,record.id): return
	var is_ally: bool = bool(record.get("ally", false))
	var tint := Color("#f5cf47") if (is_jammer or is_boss) else (Color("#4ef2a1") if is_ally else (FRIEND if record.team == lt else ENEMY))
	if kind == "building":
		var lot: Rect2i = record.rect
		var border := Rect2(Vector2(lot.position)/float(grid.CELLS)*size,Vector2(lot.size)/float(grid.CELLS)*size)
		draw_rect(border.grow(0.7),UNKNOWN)
		draw_rect(border,tint)
		if is_jammer:
			var jp := border.get_center()
			draw_arc(jp, 5.2, 0.0, TAU, 14, Color("#ffe066", 0.92), 1.3)
		elif record.team != lt and fog != null and bool(fog.get("reveal_enemy_buildings")):
			draw_arc(border.get_center(), 4.6, 0.0, TAU, 12, Color("#ffd84d", 0.92), 1.2)
		elif record.kind == "yard":
			draw_rect(border.grow(1.7),tint,false,0.9)
	else:
		var p := to_map(record.pos)
		if is_boss:
			draw_circle(p, 3.0, tint)
			draw_arc(p, 5.4, 0.0, TAU, 16, Color("#ffe066", 0.92), 1.4)
		elif str(record.get("kind", "")) == "alisa_hero":
			draw_circle(p, 2.3, Color("#4ef2e0"))
			draw_arc(p, 4.4, 0.0, TAU, 12, Color("#aefcf2", 0.92), 1.2)
		elif kind == "harvester":
			draw_rect(Rect2(p-Vector2(1.8,1.8),Vector2(3.6,3.6)),tint)
		else:
			draw_circle(p,1.65,tint)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),UNKNOWN)
	if surface == null: return
	draw_texture_rect(surface,Rect2(Vector2.ZERO,size),false)
	for m: Dictionary in economy.metro_points:
		var mp := to_map(m.pos)
		var mc := Color("#4ae08a") if int(m.owner) < 0 else (FRIEND if int(m.owner) == int(economy.local_team) else ENEMY)
		draw_rect(Rect2(mp - Vector2(3.2, 3.2), Vector2(6.4, 6.4)), UNKNOWN)
		draw_rect(Rect2(mp - Vector2(2.2, 2.2), Vector2(4.4, 4.4)), mc)
	for c: Dictionary in economy.crates.values():
		if fog.cell_explored(c.cell):
			var cp := to_map(c.pos)
			draw_circle(cp, 2.2, Color("#ffd95e"))
	for b: Dictionary in economy.buildings.values():
		draw_marker(b,"building")
	for h: Dictionary in economy.harvesters.values():
		draw_marker(h,"harvester")
	for u: Dictionary in combat.units.values():
		draw_marker(u,"unit")
	for sm: Dictionary in spec_op_markers:
		var sp := to_map(Vector3(sm.pos))
		var sc: Color = Color(sm.color)
		draw_rect(Rect2(sp - Vector2(3.4, 3.4), Vector2(6.8, 6.8)), UNKNOWN)
		draw_rect(Rect2(sp - Vector2(2.4, 2.4), Vector2(4.8, 4.8)), sc)
		if bool(sm.get("pulse", false)):
			draw_arc(sp, 5.6, 0.0, TAU, 14, Color(sc.r, sc.g, sc.b, 0.85), 1.2)
	for ping: Dictionary in pings:
		var t := clampf(float(ping.age) / float(ping.life), 0.0, 1.0)
		var pulse := fmod(t * 2.5, 1.0)
		var p := to_map(ping.pos)
		var col := Color(ping.color, (1.0 - pulse) * (1.0 - t * 0.5))
		draw_arc(p, 3.0 + pulse * 14.0, 0.0, TAU, 20, col, 1.6)
	if rig.camera != null and rig.camera.is_inside_tree():
		var viewport_size := get_viewport_rect().size
		var frame := PackedVector2Array()
		for pixel: Vector2 in [Vector2.ZERO,Vector2(viewport_size.x,0),viewport_size,Vector2(0,viewport_size.y)]:
			frame.append(to_map(rig.ground_at(pixel)))
		frame.append(frame[0])
		var edge := PackedVector2Array([Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y)])
		for segment: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(frame,edge):
			if segment.size() > 1:
				draw_polyline(segment,Color("#dce8da"),1.0,true)
	draw_rect(Rect2(Vector2.ZERO,size),Color("#687e77"),false,1)
