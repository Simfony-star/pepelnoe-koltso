extends RefCounted

const Plan := preload("res://scripts/moscow_plan.gd")
const GroundShader := preload("res://scripts/moscow_paving.gdshader")
const FlowShader := preload("res://scripts/moskva_water.gdshader")
const Grain := preload("res://scripts/district_grain.tres")

static var atlas: ImageTexture

static func _points(line: PackedVector2Array) -> String:
	var pairs := PackedStringArray()
	for p in line:
		pairs.append("%.3f,%.3f"%[p.x,p.y])
	return " ".join(pairs)

static func _stroke(line: PackedVector2Array, width: float, color: String, extra: String = "") -> String:
	return '<polyline points="%s" fill="none" stroke="%s" stroke-width="%.3f" stroke-linejoin="round" %s/>' % [_points(line),color,width,extra]

static func _rect(x: float, y: float, w: float, h: float, color: String, extra: String = "") -> String:
	return '<rect x="%.3f" y="%.3f" width="%.3f" height="%.3f" fill="%s" %s/>' % [x,y,w,h,color,extra]

static func _poly(line: PackedVector2Array, color: String) -> String:
	return '<polygon points="%s" fill="%s"/>' % [_points(line),color]

static func _river_poly(plan: Plan) -> PackedVector2Array:
	var polygon := plan.north.duplicate()
	var back := plan.south.duplicate()
	back.reverse()
	polygon.append_array(back)
	return polygon

static func _circle(cx: float, cy: float, r: float, fill: String, extra: String = "") -> String:
	return '<circle cx="%.3f" cy="%.3f" r="%.3f" fill="%s" %s/>' % [cx,cy,r,fill,extra]

static func _offset_line(line: PackedVector2Array, offset: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := line.size()
	for i in n:
		var prev := line[maxi(0,i-1)]
		var next := line[mini(n-1,i+1)]
		var along := next-prev
		if along.length_squared() < 1e-6:
			out.append(line[i])
		else:
			out.append(line[i]+along.normalized().orthogonal()*offset)
	return out

static func _street_intersections(streets: Array[Dictionary]) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var add_hit := func(pos: Vector2, rad: float) -> void:
		for h in hits:
			if pos.distance_to(h.pos) < 1.05:
				h.rad = maxf(h.rad,rad)
				return
		hits.append({"pos":pos,"rad":rad})
	for i in streets.size():
		var si: Dictionary = streets[i]
		if si.type == "bridge":
			continue
		var li: PackedVector2Array = si.line
		var wi: float = si.width
		for j in range(i+1,streets.size()):
			var sj: Dictionary = streets[j]
			if sj.type == "bridge":
				continue
			var lj: PackedVector2Array = sj.line
			var wj: float = sj.width
			if maxf(wi,wj) < 1.15:
				continue
			var rad := clampf(maxf(wi,wj)*0.45,0.45,0.88)
			for ai in range(1,li.size()):
				var a0 := li[ai-1]
				var a1 := li[ai]
				for bi in range(1,lj.size()):
					var b0 := lj[bi-1]
					var b1 := lj[bi]
					var hit = Geometry2D.segment_intersects_segment(a0,a1,b0,b1)
					if hit is Vector2:
						add_hit.call(hit,rad)
			for end_a in [li[0],li[-1]]:
				for bi in range(1,lj.size()):
					if Geometry2D.get_closest_point_to_segment(end_a,lj[bi-1],lj[bi]).distance_to(end_a) < 0.35:
						add_hit.call(end_a,rad)
						break
			for end_b in [lj[0],lj[-1]]:
				for ai in range(1,li.size()):
					if Geometry2D.get_closest_point_to_segment(end_b,li[ai-1],li[ai]).distance_to(end_b) < 0.35:
						add_hit.call(end_b,rad)
						break
	return hits

static func _build_map(grid: Node) -> ImageTexture:
	var resolution := 2048 if OS.has_feature("web") else 4096
	var svg := PackedStringArray(['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 48 48">'%[resolution,resolution]])
	var plan: Plan = grid.plan
	svg.append(_rect(0,0,48,48,"#a9a093"))
	svg.append('<path d="M25 0 H48 V30 L31 26 L27 17 L24 9Z" fill="#91989e"/>')
	svg.append('<path d="M0 19 Q14 27 23 30 L18 48 H0Z" fill="#9c9487"/>')
	svg.append('<path d="M20 30 Q37 24 48 20 V48 H17Z" fill="#afa698"/>')
	for polygon: Array in plan.GARDENS:
		var poly := PackedVector2Array(polygon)
		svg.append(_poly(poly,"#426328"))
		var park_rng := RandomNumberGenerator.new()
		park_rng.seed = 4271 + polygon.size() * 17
		var min_p := poly[0]
		var max_p := poly[0]
		for pt in poly:
			min_p = min_p.min(pt)
			max_p = max_p.max(pt)
		for k in 18:
			var cp := Vector2(park_rng.randf_range(min_p.x,max_p.x),park_rng.randf_range(min_p.y,max_p.y))
			if Geometry2D.is_point_in_polygon(cp,poly):
				svg.append(_circle(cp.x,cp.y,park_rng.randf_range(0.65,1.55),"#50732e" if k % 2 == 0 else "#345020",'fill-opacity="0.82"'))
	# Worn earthy park footpaths along the Kremlin flank and through Zaryadye.
	for walk: Array in plan.GARDEN_WALKS:
		var wline := PackedVector2Array(walk)
		svg.append(_stroke(wline,0.68,"#745f44",'stroke-linecap="round" stroke-opacity="0.68"'))
		svg.append(_stroke(wline,0.40,"#8e7655",'stroke-linecap="round"'))
	# Organic RA3-style olive lawns, worn earth footpaths & grounded foundation AO skirts.
	var lawn_rng := RandomNumberGenerator.new()
	lawn_rng.seed = 1978
	var vysotka: Rect2i = plan.PLOTS["vysotka"]
	var vx0 := float(vysotka.position.x) - 0.68
	var vy0 := float(vysotka.position.y) - 0.68
	var vx1 := float(vysotka.end.x) + 0.68
	var vy1 := float(vysotka.end.y) + 0.68
	for k in 22:
		var t := float(k) / 22.0 * TAU
		var sx := cos(t)
		var sy := sin(t)
		var edge_x := clampf((vx0 + vx1) * 0.5 + sx * (vx1 - vx0) * 0.58, vx0, vx1)
		var edge_y := clampf((vy0 + vy1) * 0.5 + sy * (vy1 - vy0) * 0.58, vy0, vy1)
		var shade := "#426328" if k % 3 == 0 else ("#50732e" if k % 3 == 1 else "#345020")
		svg.append(_circle(edge_x + lawn_rng.randf_range(-0.18,0.18), edge_y + lawn_rng.randf_range(-0.18,0.18), lawn_rng.randf_range(0.66,1.02), shade, 'fill-opacity="0.92"'))
	for d_pt: Vector2 in [Vector2(vysotka.position.x-0.65,vysotka.end.y+0.42),Vector2(vysotka.end.x+0.55,vysotka.position.y-0.38)]:
		svg.append(_circle(d_pt.x,d_pt.y,0.75,"#7d6749",'fill-opacity="0.82"'))
	for fb_pos: Vector2 in [
		Vector2(vysotka.position.x-0.46,vysotka.position.y-0.36),
		Vector2(vysotka.end.x+0.46,vysotka.end.y+0.36)
	]:
		svg.append(_circle(fb_pos.x,fb_pos.y,0.44,"#345020"))
		svg.append(_circle(fb_pos.x,fb_pos.y,0.31,"#634c38"))
	for stop: Dictionary in grid.TRANSIT_STOPS:
		var st: Vector2i = stop.station
		var sx := float(st.x) + 0.5
		var sy := float(st.y) - 0.35
		for k in 5:
			var ang := float(k) * TAU / 5.0
			svg.append(_circle(sx+cos(ang)*0.52,sy+sin(ang)*0.42,0.58,"#426328" if k % 2 == 0 else "#50732e",'fill-opacity="0.85"'))
		svg.append(_circle(sx+0.45,sy,0.34,"#345020"))
		svg.append(_circle(sx+0.45,sy,0.24,"#634c38"))
	for lkey: String in ["kremlin","gum","basil","vysotka"]:
		var lp: Rect2i = plan.PLOTS[lkey]
		svg.append(_rect(lp.position.x-0.16,lp.position.y-0.16,lp.size.x+0.32,lp.size.y+0.32,"#524f4c",'fill-opacity="0.72"'))
	for plot: Rect2i in grid.ruins:
		if not ((plot.position.x < 8 and plot.position.y < 8) or (plot.position.x >= 38 and plot.position.y >= 38)):
			var cx := plot.position.x + plot.size.x * 0.5
			var cy := plot.position.y + plot.size.y * 0.5
			for k in 6:
				var a := lawn_rng.randf() * TAU
				var ox := cos(a) * (plot.size.x * 0.48 + lawn_rng.randf_range(-0.15, 0.25))
				var oy := sin(a) * (plot.size.y * 0.48 + lawn_rng.randf_range(-0.15, 0.25))
				var r := lawn_rng.randf_range(0.45, 0.85)
				var col_c := "#7d6749" if k == 0 else ("#426328" if k % 2 == 1 else "#50732e")
				svg.append(_circle(cx+ox,cy+oy,r,col_c,'fill-opacity="0.82"'))
		svg.append(_rect(plot.position.x-0.12,plot.position.y-0.12,plot.size.x+0.24,plot.size.y+0.24,"#524f4c",'fill-opacity="0.72"'))
		var col := "#989186" if plot.position.y < 25 else "#9e968b"
		svg.append(_rect(plot.position.x-0.06,plot.position.y-0.06,plot.size.x+0.12,plot.size.y+0.12,col))
	# Old slab yards, expansion joints and cast-iron manhole covers.
	for depot: Vector2 in [Vector2(0,0),Vector2(40,40)]:
		svg.append(_rect(depot.x,depot.y,8.0,7.5,"#a6a39c"))
		for j in 8:
			svg.append(_rect(depot.x+j,depot.y,0.025,7.5,"#777677"))
		for j in 6:
			svg.append(_rect(depot.x,depot.y+j*1.38,8.0,0.032,"#797a78"))
	# Freight sidings along the former factory frontage. Street paving
	# overlays the sleepers at level crossings.
	var sleepers := PackedVector2Array()
	for j in 35:
		var x := j * 0.46-0.8
		sleepers.append(Vector2(x,plan.bank_z(x,1)+2.35+0.38*sin(x*0.26)))
	svg.append(_stroke(sleepers,0.69,"#806858"))
	svg.append(_stroke(sleepers,0.57,"#614e44",'stroke-dasharray="0.11,0.14"'))
	for side in [-1,1]:
		var rail := PackedVector2Array()
		for j in sleepers.size():
			var along := sleepers[mini(j+1,sleepers.size()-1)]-sleepers[maxi(0,j-1)]
			rail.append(sleepers[j]+along.normalized().orthogonal()*side*0.17)
		svg.append(_stroke(rail,0.067,"#5b504e"))
		svg.append(_stroke(rail,0.024,"#bfa899"))
	# Pavement scars and blast dust are local to the damaged lots.
	var scar_rng := RandomNumberGenerator.new()
	scar_rng.seed = 1812
	for z: int in grid.CELLS:
		for x: int in grid.CELLS:
			var pos := Vector2(x+0.5,z+0.5)
			var kind: int = grid.kind_at(Vector2i(x,z))
			if kind == grid.Tile.CRATER:
				var border := PackedVector2Array()
				for k in 13:
					var radial := Vector2.RIGHT.rotated(TAU*k/13.0)
					border.append(pos+radial*scar_rng.randf_range(0.65,1.18))
				svg.append(_poly(border,"#786661"))
				for k in 4:
					var dir := Vector2.RIGHT.rotated(scar_rng.randf()*TAU)
					var bend := pos+dir*0.8+dir.orthogonal()*scar_rng.randf_range(-0.2,0.2)
					svg.append(_stroke(PackedVector2Array([pos,bend,bend+dir*0.7]),0.042,"#5a5554"))
			elif kind == grid.Tile.ASH and not grid.is_park(Vector2i(x,z)) and scar_rng.randf()<0.075:
				var dir := Vector2.RIGHT.rotated(scar_rng.randf()*TAU)
				var bend := pos+dir*0.28+dir.orthogonal()*0.13
				svg.append(_stroke(PackedVector2Array([pos-dir*0.65,pos,bend,bend+dir*0.3]),0.027,"#756e6b"))
	# Draw all sidewalk casings, granite curbs, recessed gutters and bitumen layers
	# across every street per pass so intersections merge cleanly without overlaps.
	var road_passes := [
		[0.62, "#8c8478"],
		[0.50, "#aba396"],
		[0.16, "#d0c8b8"],
		[0.04, "#323740"],
		[-0.05, "#3d434e"],
	]
	for pass_ in road_passes.size():
		var extra: float = road_passes[pass_][0]
		var col: String = road_passes[pass_][1]
		for street in plan.streets:
			var width: float = street.width
			svg.append(_stroke(street.line,maxf(0.25,width+extra),col,'stroke-linecap="round"'))
	for street in plan.streets:
		var width: float = street.width
		svg.append(_stroke(street.line,width*0.78,"#454c58",'stroke-linecap="round"'))
	# Subtle worn dual wheel-track bands along primary carriageways.
	for street in plan.streets:
		var width: float = street.width
		if street.type == "bridge" or width < 1.25:
			continue
		for side in [-1.0,1.0]:
			var track := _offset_line(street.line,side*width*0.22)
			svg.append(_stroke(track,width*0.17,"#363c46",'stroke-linecap="round" stroke-opacity="0.45"'))
	# Crisp Moscow lane dividers and road shoulder markings.
	for street in plan.streets:
		var width: float = street.width
		if street.type in ["quay","bridge"]:
			continue
		var line: PackedVector2Array = street.line
		if width >= 1.50:
			for side in [-1.0,1.0]:
				svg.append(_stroke(_offset_line(line,side*width*0.39),0.048,"#c9ccd1",'stroke-linecap="butt"'))
		if width >= 1.65:
			for side in [-1.0,1.0]:
				svg.append(_stroke(_offset_line(line,side*0.062),0.056,"#e8e9ec",'stroke-linecap="butt"'))
		elif width >= 1.15:
			svg.append(_stroke(line,0.064,"#e8e9ec",'stroke-dasharray="0.58,0.44" stroke-linecap="butt"'))
	# Clean asphalt pads clear overlapping centerline stripes at street junctions.
	var junctions := _street_intersections(plan.streets)
	for hit in junctions:
		svg.append(_circle(hit.pos.x,hit.pos.y,hit.rad,"#414854"))
	# Crisp ivory-white zebra crosswalks.
	for crossing: Array in [[Vector2(8.35,8.12),0.21],[Vector2(15.7,10.48),0.43],[Vector2(26.5,5.37),0.27],[Vector2(36.9,11.02),0.72],[Vector2(29.1,38.3),1.32],[Vector2(11.25,36.4),-0.1],[Vector2(38.55,36.2),1.68]]:
		var pos: Vector2 = crossing[0]
		var dir := Vector2.RIGHT.rotated(crossing[1])
		var normal := dir.orthogonal()
		for i in range(-3,4):
			var center := pos + normal * i * 0.175
			svg.append(_stroke(PackedVector2Array([center-dir*0.22,center+dir*0.22]),0.105,"#e8e9ec"))
	# Cast-iron inspection hatches along roadway shoulders, away from junctions.
	for street in plan.streets:
		if street.type in ["quay","bridge"] or street.width < 1.15:
			continue
		var line: PackedVector2Array = street.line
		var carry := 2.2
		var offset: float = street.width * 0.28
		for i in range(1,line.size()):
			var a := line[i-1]
			var b := line[i]
			var seg_len := a.distance_to(b)
			if seg_len < 1e-4:
				continue
			var dir := (b-a) / seg_len
			var norm := dir.orthogonal()
			while carry <= seg_len:
				var mp := a + dir * carry + norm * offset
				var near_junction := false
				for hit in junctions:
					if mp.distance_to(hit.pos) < 1.2:
						near_junction = true
						break
				if not near_junction:
					svg.append(_circle(mp.x,mp.y,0.115,"#454a54"))
					svg.append(_circle(mp.x,mp.y,0.088,"#22262d"))
				carry += 4.5
			carry -= seg_len
	# The square is continuous porphyry, with perimeter stone courses.
	var sq := plan.SQUARE
	svg.append(_rect(sq.position.x,sq.position.y,sq.size.x,sq.size.y,"#ceb6a1"))
	svg.append(_rect(sq.position.x+0.15,sq.position.y+0.15,sq.size.x-0.30,sq.size.y-0.30,"#8d7474"))
	for i in range(1,9):
		svg.append(_rect(sq.position.x+0.3,sq.position.y+1.3*i,sq.size.x-0.6,0.055,"#a69089"))
	# The saturated key cuts an actual channel in the ground mesh.
	svg.append(_poly(_river_poly(plan),"#ff00ff"))
	svg.append("</svg>")
	var sheet := Image.new()
	if sheet.load_svg_from_string("".join(svg)) != OK:
		push_error("Не удалось создать покрытие улиц Москвы.")
		return null
	sheet.generate_mipmaps()
	return ImageTexture.create_from_image(sheet)

static func _world(p: Vector2, height: float = 0.0) -> Vector3:
	return Vector3(p.x*2.0-48.0,height,p.y*2.0-48.0)

static func populate(parent: Node3D, grid: Node, art: RefCounted) -> void:
	if atlas == null:
		atlas = _build_map(grid)
	var paving := ShaderMaterial.new()
	paving.shader = GroundShader
	paving.set_shader_parameter("atlas",atlas)
	paving.set_shader_parameter("grain",Grain)
	preload("res://scripts/district_weather.gd").apply_paving_pbr(paving)
	var base := PlaneMesh.new()
	base.size = Vector2.ONE * grid.HALF_WORLD * 2.0
	var ground := MeshInstance3D.new()
	ground.name = "Улицы и площади"
	ground.mesh = base
	ground.material_override = paving
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ground)
	var plan: Plan = grid.plan
	var water := SurfaceTool.new()
	water.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,plan.north.size()):
		var a := _world(plan.north[i-1],-1.22)
		var b := _world(plan.north[i],-1.22)
		var c := _world(plan.south[i],-1.22)
		var d := _world(plan.south[i-1],-1.22)
		# UV.y runs from the north quay (0) to the south quay (1) for the bank shading.
		var across := [0.0,0.0,1.0,0.0,1.0,1.0]
		var corners := [a,b,c,a,c,d]
		for k in 6:
			water.set_normal(Vector3.UP)
			water.set_uv(Vector2(float(i),across[k]))
			water.add_vertex(corners[k])
	var channel := MeshInstance3D.new()
	channel.name = "Москва-река"
	channel.mesh = water.commit()
	var flow := ShaderMaterial.new()
	flow.shader = FlowShader
	channel.material_override = flow
	channel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(channel)
	_quays(plan,art)
	_bridges(parent,plan,art)
	_river_tram(parent,plan,art)

static func _span(art: RefCounted, a: Vector3, b: Vector3, width: float, height: float, col: Color) -> void:
	var direction := b-a
	var yaw := atan2(-direction.z,direction.x)
	art.part("paint",(a+b)*0.5,Vector3(direction.length()+0.025,height,width),col,Vector3(0,yaw,0))

static func _quays(plan: Plan, art: RefCounted) -> void:
	for side: int in [-1,1]:
		var points := plan.north if side == -1 else plan.south
		for i in range(1,points.size()):
			var a := _world(points[i-1])
			var b := _world(points[i])
			var stone := Color("#987c76") if (i/4)%3 == 0 else Color("#ae9386")
			var x := (points[i-1].x + points[i].x)*0.5
			var entrance := false
			for bridge in plan.BRIDGES.size():
				if absf(x-float(plan.BRIDGES[bridge])) < float(plan.BRIDGE_WIDTH[bridge])*0.5+0.08:
					entrance = true
			if entrance:
				# Keep granite retaining abutment strictly BELOW the bridge deck (top y=-0.12) so it never slices the road
				_span(art,a-Vector3.UP*0.78,b-Vector3.UP*0.78,0.36,1.32,stone)
				continue
			_span(art,a-Vector3.UP*0.69,b-Vector3.UP*0.69,0.36,1.48,stone)
			_span(art,a+Vector3.UP*0.13,b+Vector3.UP*0.13,0.43,0.23,Color("#d0bdb0"))
			_span(art,a+Vector3.UP*0.38,b+Vector3.UP*0.38,0.06,0.055,Color("#484b51"))
			if i % 2 == 0:
				art.part("paint",a+Vector3.UP*0.30,Vector3(0.13,0.49,0.13),Color("#58545a"))
			if i % 9 == 0:
				var p := a+Vector3(0,0,-0.23*side)
				art.part("paint",p+Vector3.UP*0.92,Vector3(0.08,1.78,0.08),Color("#403f46"))
				art.part("paint",p+Vector3.UP*1.68,Vector3(0.34,0.08,0.34),Color("#574d48"))
				art.part("city_lamp",p+Vector3.UP*1.87,Vector3(0.23,0.29,0.23),Color(1.0, 0.81, 0.50, 0.0))
				art.part("lamp_pool",p+Vector3.UP*0.032,Vector3(3.6,0.02,3.6),Color.WHITE)

static func _bridges(parent: Node3D, plan: Plan, art: RefCounted) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var add_quad := func(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, nrm: Vector3, col: Color) -> void:
		for v: Vector3 in [p0, p1, p2, p0, p2, p3]:
			st.set_color(col)
			st.set_normal(nrm)
			st.add_vertex(v)

	for i in plan.BRIDGES.size():
		var x: float = plan.BRIDGES[i]
		var half_cell_w: float = float(plan.BRIDGE_WIDTH[i]) * 0.5
		var steel: Color = [Color("#486674"),Color("#7f4745"),Color("#58675e")][i]
		# Exact 4 corners of the skewed bridge parallelogram sitting flush on both riverbanks
		var x_l := x - half_cell_w
		var x_r := x + half_cell_w
		var nw := _world(Vector2(x_l, plan.bank_z(x_l, -1) - 0.03), 0.014)
		var ne := _world(Vector2(x_r, plan.bank_z(x_r, -1) - 0.03), 0.014)
		var se := _world(Vector2(x_r, plan.bank_z(x_r,  1) + 0.03), 0.014)
		var sw := _world(Vector2(x_l, plan.bank_z(x_l,  1) + 0.03), 0.014)
		var drop := Vector3(0.0, -0.44, 0.0)
		# Seamless top asphalt deck matching street tone + side girder fascias
		add_quad.call(nw, ne, se, sw, Vector3.UP, Color("#3b414c"))
		add_quad.call(sw, nw, nw + drop, sw + drop, Vector3.LEFT, Color("#2b3038"))
		add_quad.call(ne, se, se + drop, ne + drop, Vector3.RIGHT, Color("#2b3038"))
		add_quad.call(nw, ne, ne + drop, nw + drop, Vector3.FORWARD, Color("#2b3038"))
		add_quad.call(se, sw, sw + drop, se + drop, Vector3.BACK, Color("#2b3038"))
		# Subtle dark-steel bridge expansion joint strips right along the skewed bank seams
		_span(art, nw + Vector3.UP * 0.008, ne + Vector3.UP * 0.008, 0.14, 0.016, Color("#565c66"))
		_span(art, sw + Vector3.UP * 0.008, se + Vector3.UP * 0.008, 0.14, 0.016, Color("#565c66"))

		# Center dashed road marking strictly inside the bridge centerline span
		var ca := _world(Vector2(x, plan.bank_z(x, -1)))
		var cb := _world(Vector2(x, plan.bank_z(x, 1)))
		var dz_cur := ca.z + 0.65
		while dz_cur <= cb.z - 0.65:
			art.part("paint", Vector3(ca.x, 0.028, dz_cur), Vector3(0.07, 0.014, 0.82), Color("#ebe0c2"))
			dz_cur += 1.65

		# Each railing, curb, bollard & pier conforms to its own exact riverbank intersection
		for side in [-1, 1]:
			var edge_cell_x := x + float(side) * (half_cell_w - 0.06)
			var sa := _world(Vector2(edge_cell_x, plan.bank_z(edge_cell_x, -1) - 0.02))
			var sb := _world(Vector2(edge_cell_x, plan.bank_z(edge_cell_x, 1) + 0.02))
			var smid := (sa + sb) * 0.5
			var slen := sb.z - sa.z
			art.part("paint", smid + Vector3.UP * 0.07, Vector3(0.34, 0.12, slen), Color("#cdb9a6"))
			art.part("paint", smid + Vector3.UP * 0.56, Vector3(0.09, 0.084, slen), steel)
			var n := maxi(4, roundi(slen / 1.12))
			for j in range(n + 1):
				var t := float(j) / float(n)
				var post := Vector3(smid.x, 0.0, lerpf(sa.z, sb.z, t))
				art.part("paint", post + Vector3.UP * 0.31, Vector3(0.105, 0.54, 0.105), steel)
				if j == 0 or j == n:
					art.part("paint", post + Vector3.UP * 0.41, Vector3(0.38, 0.85, 0.40), Color("#af9287"))
					art.part("city_lamp", post + Vector3.UP * 0.99, Vector3(0.21, 0.32, 0.21), Color(1.0, 0.88, 0.62, 0.0))
					art.part("lamp_pool", post + Vector3.UP * 0.04, Vector3(3.2, 0.02, 3.2), Color.WHITE)
				elif i == 1:
					var z2 := lerpf(sa.z, sb.z, (float(j) + 0.5) / float(n))
					if z2 < sb.z - 0.15:
						art.part("paint", Vector3(smid.x, 0.34, z2), Vector3(0.065, 0.34, 0.34), Color("#ab8366"), Vector3(PI * 0.25, 0.0, 0.0))
			var feet := Vector3(smid.x, -0.95, smid.z)
			for j in 2:
				var pier := feet + Vector3(0.0, 0.0, slen * (0.24 if j == 0 else -0.24))
				art.part("round", pier, Vector3(0.72, 1.54, 0.92), Color("#857b79"))

	var deck_mat := StandardMaterial3D.new()
	deck_mat.vertex_color_use_as_albedo = true
	deck_mat.vertex_color_is_srgb = true
	deck_mat.roughness = 0.88
	deck_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(deck_mat)
	var deck_node := MeshInstance3D.new()
	deck_node.name = "Мосты Москвы-реки"
	deck_node.mesh = st.commit()
	deck_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(deck_node)

static func _river_tram(parent: Node3D, plan: Plan, art: RefCounted) -> void:
	var x := 17.6
	var mooring := _world(Vector2(x,plan.bank_z(x,1)-0.94),-1.22)
	var angle := -atan2(plan.bank_z(x+0.1,1)-plan.bank_z(x-0.1,1),0.2)
	var pier := Transform3D(Basis(Vector3.UP,angle),mooring)
	# A moored 1950s-style Moscow river tram with a raked bow and a glazed saloon.
	var outline := [Vector2(-2.60,-0.43),Vector2(-2.24,-0.62),Vector2(1.37,-0.62),Vector2(2.12,-0.45),Vector2(2.76,0),Vector2(2.12,0.45),Vector2(1.37,0.62),Vector2(-2.24,0.62),Vector2(-2.60,0.43)]
	var skin := SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in outline.size():
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i+1)%outline.size()]
		var a0 := Vector3(a.x*0.95,-0.03,a.y*0.79)
		var b0 := Vector3(b.x*0.95,-0.03,b.y*0.79)
		var a1 := Vector3(a.x,0.33,a.y)
		var b1 := Vector3(b.x,0.33,b.y)
		for point: Vector3 in [a0,b0,b1,a0,b1,a1]:
			skin.set_color(Color("#9c433b"))
			skin.add_vertex(point)
		for point: Vector3 in [Vector3(0,0.33,0),a1,b1]:
			skin.set_color(Color("#cfa877"))
			skin.add_vertex(point)
	skin.generate_normals()
	var finish := StandardMaterial3D.new()
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = 0.7
	skin.set_material(finish)
	var hull := MeshInstance3D.new()
	hull.name = "Речной трамвай"
	hull.mesh = skin.commit()
	hull.transform = pier
	parent.add_child(hull)
	art.frame = pier
	art.part("paint",Vector3(-0.2,0.62,0),Vector3(3.49,0.58,0.92),Color("#e4d7b9"))
	art.part("paint",Vector3(-0.22,0.90,0),Vector3(3.60,0.105,1.08),Color("#d4c4a0"))
	art.part("paint",Vector3(1.02,0.98,0),Vector3(0.76,0.27,0.75),Color("#b9cec9"))
	art.part("paint",Vector3(-1.06,1.11,0),Vector3(0.20,0.38,0.24),Color("#a85a40"),Vector3(0,0,0.13))
	for side: int in [-1,1]:
		for i in 8:
			art.part("city_lamp",Vector3(-1.62+i*0.405,0.67,side*0.469),Vector3(0.31,0.255,0.026),Color(1.0, 0.78, 0.42, 0.0))
		art.part("paint",Vector3(-0.22,0.44,side*0.47),Vector3(3.48,0.06,0.028),Color("#375466"))
	art.frame = Transform3D.IDENTITY
	for sign_: int in [-1,1]:
		var anchor := pier*Vector3(sign_*1.88,0.38,0.6)
		var cell_x := (anchor.x+48.0)*0.5
		var bollard := _world(Vector2(cell_x,plan.bank_z(cell_x,1)),0.18)
		art.beam(anchor,bollard,0.034,0.034,Color("#735b49"),"paint")
