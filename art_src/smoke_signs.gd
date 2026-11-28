extends SceneTree

func _init() -> void:
	var grid: Node = preload("res://scripts/district_grid.gd").new()
	root.add_child(grid)
	grid.setup()
	var holder := Node3D.new()
	root.add_child(holder)
	var props: GDScript = preload("res://scripts/moscow_humor_props.gd")
	props.populate(holder, grid)
	var ok := true
	var count := 0
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "DejaVu Sans", "Arial"])
	font.font_weight = 700
	for lbl in holder.find_children("*", "Label3D", true, false):
		var l: Label3D = lbl
		count += 1
		var bw := 0.0
		var bh := 0.0
		for c in l.get_parent().get_children():
			if c is MeshInstance3D:
				var sc: Vector3 = (c as MeshInstance3D).transform.basis.get_scale()
				if sc.x > bw and sc.z < 0.08:
					bw = sc.x
					bh = sc.y
		bw -= 0.12
		bh -= 0.12
		var maxw := 0.0
		var lines: PackedStringArray = l.text.split("\n")
		for line in lines:
			maxw = maxf(maxw, font.get_string_size(line, HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size).x * l.pixel_size)
		var th: float = (float(l.font_size) * 1.12 * lines.size()) * l.pixel_size
		var chh: float = l.font_size * l.pixel_size
		print("SIGN ", l.text.replace("\n", "|"), " board=", snappedf(bw, 0.01), "x", snappedf(bh, 0.01), " w_ratio=", snappedf(maxw / bw, 0.01), " h_ratio=", snappedf(th / bh, 0.01), " char_h=", snappedf(chh, 0.001), " px=", snappedf(l.pixel_size, 0.0001))
		if maxw / bw > 0.93 or th / bh > 0.88 or chh < 0.22:
			ok = false
	print("signs=", count)
	print("SMOKE_SIGNS_OK" if ok and count >= 7 else "SMOKE_SIGNS_FAIL")
	quit(0 if ok else 1)