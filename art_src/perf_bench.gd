extends SceneTree

# Headless CPU frame-time benchmark: 2x55 units fighting on the center map.
# Usage: godot --headless --path . --script perf_bench.gd

const DistrictScene := preload("res://scenes/district.tscn")
const WARMUP := 300
const FRAMES := 3600
const DT := 1.0 / 60.0

var game: Node
var subs: Array = []          # [{name, node, method, samples}]
var totals: PackedFloat64Array = PackedFloat64Array()
var per_frame: Array = []     # Array of PackedFloat64Array


func _find_by_script(root: Node, suffix: String) -> Node:
	var q: Array[Node] = [root]
	while not q.is_empty():
		var n: Node = q.pop_back()
		var sc: Script = n.get_script() as Script
		if sc != null and sc.resource_path.ends_with(suffix):
			return n
		for c in n.get_children():
			q.append(c)
	return null


func _ring_cells(center: Vector2i, count: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var grid: Node = game.grid
	var r := 0
	while out.size() < count and r < 14:
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var c := center + Vector2i(dx, dz)
				if grid.is_inside(c) and grid.is_walkable(c) and out.size() < count:
					out.append(c)
		r += 1
	return out


func _init() -> void:
	var inst := DistrictScene.instantiate()
	inst.faction = 0
	inst.difficulty = 2
	inst.campaign_mission_id = ""
	inst.survival_mode = false
	inst.initial_music_muted = true
	get_root().add_child(inst)
	game = inst
	for _i in 6:
		await process_frame

	var combat: Node = game.combat
	var kinds0 := ["scout", "drone", "streamer", "buggy", "neuro"]
	var kinds1 := ["survivor", "barista", "engineer", "apc", "craft"]
	var cells0 := _ring_cells(Vector2i(14, 24), 60)
	var cells1 := _ring_cells(Vector2i(34, 24), 60)
	var ids0: Array = []
	var ids1: Array = []
	for i in mini(55, cells0.size()):
		var u: Dictionary = combat._spawn(kinds0[i % kinds0.size()], 0, cells0[i])
		if not u.is_empty():
			ids0.append(int(u.id))
	for i in mini(55, cells1.size()):
		var u2: Dictionary = combat._spawn(kinds1[i % kinds1.size()], 1, cells1[i])
		if not u2.is_empty():
			ids1.append(int(u2.id))
	combat.command_attack_move(ids0, Vector2i(34, 24), false, 0)
	combat.command_attack_move(ids1, Vector2i(14, 24), false, 1)
	var sel: Array[int] = []
	for i in mini(20, ids0.size()):
		sel.append(int(ids0[i]))
	game.selected = sel
	var start_units: int = combat.units.size()

	# Take manual control so each subsystem can be timed.
	var fog: Node = game.fog
	var troops: Node = game.troops
	var effects: Node = troops.effects
	var tactics: Node = game.tactics
	var day_night: Node = game.day_night
	var sound: Node = game.sound
	var minimap: Node = _find_by_script(game, "minimap.gd")
	var economy: Node = game.economy
	var commander: Node = game.commander
	var base: Node = game.base
	var amb: Node = game.ambient_life
	var targets: Array = [
		["economy_adv", func(dt: float, _f: int): economy.advance(dt), true],
		["commander_adv", func(dt: float, _f: int): commander.advance(dt), true],
		["combat_adv", func(dt: float, _f: int): combat.advance(dt), true],
		["fog_tick", func(dt: float, _f: int): fog.tick_reveals(dt), true],
		["fog_refresh", func(_dt: float, f: int): _every7(f, fog.refresh), true],
		["report_contact", func(_dt: float, f: int): _every7(f, game._report_contact), true],
		["base_sync", func(_dt: float, _f: int): base.sync(), true],
		["troops_sync", func(_dt: float, _f: int): troops.sync(game.selected), true],
		["ambient_adv", func(dt: float, _f: int): _amb(amb, dt), true],
		["check_outcome", func(_dt: float, _f: int): game._check_outcome(), true],
		["troops_process", func(dt: float, _f: int): troops._process(dt), true],
		["effects_process", func(dt: float, _f: int): effects._process(dt), true],
		["fog_process", func(dt: float, _f: int): fog._process(dt), true],
		["minimap_process", func(dt: float, _f: int): _amb2(minimap, dt), true],
		["tactics_process", func(dt: float, _f: int): tactics._process(dt), true],
		["daynight_process", func(dt: float, _f: int): day_night._process(dt), true],
		["sound_process", func(dt: float, _f: int): sound._process(dt), true],
		["~resolve_overlaps", func(dt: float, _f: int): combat._motion.resolve_overlaps(dt, economy.harvesters), false],
	]
	for t in targets:
		subs.append({"name": t[0], "call": t[1], "in_total": t[2], "samples": []})
	for nd in [game, troops, effects, fog, minimap, tactics, day_night, sound]:
		if nd != null and is_instance_valid(nd):
			nd.set_process(false)
			nd.set_physics_process(false)
	for f in WARMUP + FRAMES:
		var row := PackedFloat64Array()
		var tot := 0.0
		for s in subs:
			var t0 := Time.get_ticks_usec()
			s.call.call(DT, f)
			var ms := float(Time.get_ticks_usec() - t0) / 1000.0
			row.append(ms)
			if s.in_total:
				tot += ms
		if f >= WARMUP:
			for i in subs.size():
				(subs[i].samples as Array).append(row[i])
			totals.append(tot)
			per_frame.append(row)
		await process_frame

	_report(start_units, combat.units.size())
	print("PERF_BENCH_DONE")
	quit(0)


func _pct(arr: PackedFloat64Array, p: float) -> float:
	var a := arr.duplicate()
	a.sort()
	if a.is_empty():
		return 0.0
	return a[clampi(int(floor(p * float(a.size() - 1))), 0, a.size() - 1)]


func _avg(arr: PackedFloat64Array) -> float:
	var s := 0.0
	for v in arr:
		s += v
	return s / maxf(1.0, float(arr.size()))


func _report(units_start: int, units_end: int) -> void:
	print("== PERF REPORT ==  frames=%d  units start=%d end=%d" % [totals.size(), units_start, units_end])
	print("%-18s %8s %8s %8s %8s %8s" % ["subsystem", "avg", "p95", "p99", "max", ">4ms"])
	for s in subs:
		var arr := PackedFloat64Array(s.samples)
		var over := 0
		for v in arr:
			if v > 4.0:
				over += 1
		print("%-18s %8.3f %8.3f %8.3f %8.3f %8d" % [s.name, _avg(arr), _pct(arr, 0.95), _pct(arr, 0.99), _pct(arr, 1.0), over])
	var o166 := 0
	var o33 := 0
	for v in totals:
		if v > 16.6:
			o166 += 1
		if v > 33.0:
			o33 += 1
	print("%-18s %8.3f %8.3f %8.3f %8.3f  >16.6ms=%d  >33ms=%d" % ["TOTAL", _avg(totals), _pct(totals, 0.95), _pct(totals, 0.99), _pct(totals, 1.0), o166, o33])
	# top-10 worst frames
	var idx: Array = []
	for i in totals.size():
		idx.append(i)
	idx.sort_custom(func(a, b): return totals[a] > totals[b])
	print("-- worst 10 frames --")
	for k in mini(10, idx.size()):
		var i2: int = idx[k]
		var parts := ""
		for j in subs.size():
			parts += " %s=%.2f" % [subs[j].name, (per_frame[i2] as PackedFloat64Array)[j]]
		print("frame %d total=%.2f%s" % [i2, totals[i2], parts])



func _every7(f: int, c: Callable) -> void:
	if f % 7 == 0:
		c.call()


func _amb(n: Node, dt: float) -> void:
	if n != null and is_instance_valid(n):
		n.advance(dt)


func _amb2(n: Node, dt: float) -> void:
	if n != null and is_instance_valid(n):
		n._process(dt)
