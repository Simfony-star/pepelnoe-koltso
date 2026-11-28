extends SceneTree

const District := preload("res://scenes/district.tscn")
const Codec := preload("res://scripts/pvp_codec.gd")


class FakeClient extends Node:
	signal cmd_received(cmd: Dictionary)
	signal snap_received(snap: Dictionary)
	signal ev_received(ev: Dictionary)
	signal chat_received(from_team: int, text: String)
	signal peer_left()
	signal disconnected(reason: String)
	var peer: FakeClient
	var team := 0
	var sent_bytes := 0
	var snaps := 0
	func _wire(d: Dictionary) -> Dictionary:
		# Round-trip through real JSON text exactly like the relay does.
		var txt: String = JSON.stringify(d)
		sent_bytes += txt.length()
		return JSON.parse_string(txt)
	func send_cmd(c: Dictionary) -> void:
		if peer: peer.cmd_received.emit(_wire(c))
	func send_snap(c: Dictionary) -> void:
		snaps += 1
		if peer: peer.snap_received.emit(_wire(c))
	func send_ev(c: Dictionary) -> void:
		if peer: peer.ev_received.emit(_wire(c))
	func send_chat(t: String) -> void:
		chat_received.emit(team, t)
		if peer: peer.chat_received.emit(team, t)


func _make(team: int, faction: int, enemy: int, client: FakeClient) -> Node:
	var g: Node = District.instantiate()
	g.faction = faction
	g.pvp_mode = true
	g.pvp_is_host = team == 0
	g.local_team = team
	g.enemy_faction = enemy
	g.pvp_client = client
	g.pvp_opponent_name = "Test"
	root.add_child(g)
	return g


var ca: FakeClient
var cb: FakeClient
var host: Node
var guest: Node
var _frames := 0

func _initialize() -> void:
	ca = FakeClient.new()
	cb = FakeClient.new()
	ca.peer = cb
	cb.peer = ca
	ca.team = 0
	cb.team = 1
	root.add_child(ca)
	root.add_child(cb)
	host = _make(0, 0, 0, ca)
	guest = _make(1, 0, 0, cb)

func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 4:
		_run()
	return _frames >= 6

func _run() -> void:
	for path: String in ["res://scripts/match_menu.gd", "res://scripts/match_shell.gd", "res://scripts/pvp_client.gd", "res://scripts/pvp_codec.gd", "res://scripts/main.gd"]:
		var sc: Resource = load(path)
		print("load ", path, " => ", sc != null and (sc as GDScript).can_instantiate())
	var ok := true
	var dt := 1.0 / 60.0
	for i in 180:
		host._physics_process(dt)
		guest._physics_process(dt)
	print("host peer_ready=", host._peer_ready, " guest got_snap=", guest._got_snap, " snaps=", ca.snaps)
	ok = ok and host._peer_ready and guest._got_snap
	print("buildings host=", host.economy.buildings.size(), " guest=", guest.economy.buildings.size())
	ok = ok and host.economy.buildings.size() == guest.economy.buildings.size() and host.economy.buildings.size() >= 2
	print("units host=", host.combat.units.size(), " guest=", guest.combat.units.size())
	ok = ok and host.combat.units.size() == guest.combat.units.size() and host.combat.units.size() >= 8
	# Fog: guest sees SE base, not NW base.
	var se: bool = guest.fog.cell_visible(Vector2i(44, 44))
	var nw: bool = guest.fog.cell_visible(Vector2i(3, 3))
	var hse: bool = host.fog.cell_visible(Vector2i(44, 44))
	var hnw: bool = host.fog.cell_visible(Vector2i(3, 3))
	print("fog guest se=", se, " nw=", nw, " | host se=", hse, " nw=", hnw)
	ok = ok and se and not nw and hnw and not hse
	# Guest economy view is its own.
	print("guest credits=", guest.economy.credits, " host credits=", host.economy.credits, " guest faction=", guest.economy.faction)
	# Guest builds a slab then a generator near its yard through the host.
	var guest_yard: Dictionary = {}
	for b: Dictionary in guest.economy.buildings.values():
		if int(b.team) == 1 and b.kind == "yard":
			guest_yard = b
	var yr: Rect2i = guest_yard.rect
	var anchor := Vector2i(yr.position.x - 2, yr.position.y)
	for dz in range(-6, 7):
		for dx in range(-6, 7):
			var cand := Vector2i(yr.position.x + dx, yr.position.y + dz)
			if bool(guest.economy.assess("slab", cand, 1).ok):
				anchor = cand
	var assess: Dictionary = guest.economy.assess("slab", anchor, 1)
	print("guest assess slab ", assess.ok, " ", assess.reason)
	var placed: bool = guest._cmd_place("slab", anchor)
	for i in 90:
		host._physics_process(dt)
		guest._physics_process(dt)
	print("slab placed=", placed, " host slabs=", host.economy.slabs.size(), " guest slabs=", guest.economy.slabs.size(), " bal host1=", host.economy.balances[1], " guest=", guest.economy.balances[1])
	ok = ok and placed and guest.economy.slabs.size() == host.economy.slabs.size() and host.economy.balances[1] < 1100
	# Guest orders a move for its own unit; enemy unit orders are rejected on the host.
	var gu: int = -1
	var hu: int = -1
	for u: Dictionary in guest.combat.units.values():
		if int(u.team) == 1 and gu < 0:
			gu = int(u.id)
		if int(u.team) == 0 and hu < 0:
			hu = int(u.id)
	var before: Vector3 = host.combat.units[gu].pos
	var cell: Vector2i = guest.grid.world_to_cell(before)
	for r in range(3, 8):
		var found := false
		for dx in [-r, r]:
			var cc: Vector2i = guest.grid.world_to_cell(before) + Vector2i(dx, 0)
			if guest.grid.is_walkable(cc):
				cell = cc
				found = true
				break
		if found:
			break
	var moved: bool = guest._cmd_move([gu, hu], cell, false)
	for i in 120:
		host._physics_process(dt)
		guest._physics_process(dt)
	var after: Vector3 = host.combat.units[gu].pos
	var host_unit_still: bool = host.combat.units[hu].order == "guard"
	print("guest move sent=", moved, " dist=", before.distance_to(after), " enemy untouched=", host_unit_still)
	ok = ok and moved and before.distance_to(after) > 1.0 and host_unit_still
	var gpos: Vector3 = guest.combat.units[gu].pos
	print("guest replica pos error=", gpos.distance_to(after))
	ok = ok and gpos.distance_to(after) < 2.0
	# Chat round trip.
	guest._send_chat("GG WP!")
	print("chat host log=", host._chat_log.size(), " guest log=", guest._chat_log.size())
	ok = ok and host._chat_log.size() == 1 and guest._chat_log.size() == 1
	# Training for guest (needs barracks - just verify reason path works w/o crash).
	print("train reason=", guest.combat.train_reason("survivor", 1), " / ", guest.combat.train_reason("scout", 1))
	print("snapshot bytes/s approx=", ca.sent_bytes / (390.0 / 60.0))
	# Match end propagation.
	host.combat.units.clear()
	for id: int in host.economy.buildings.keys():
		if int(host.economy.buildings[id].team) == 1:
			host.economy.remove_building(id)
	var ended := [false, false]
	var won_a := [false]
	var won_b := [false]
	host.match_ended.connect(func(w: bool) -> void: ended[0] = true; won_a[0] = w)
	guest.match_ended.connect(func(w: bool) -> void: ended[1] = true; won_b[0] = w)
	host.advance_match(dt)
	print("end host=", ended[0], " won=", won_a[0], " guest=", ended[1], " won=", won_b[0])
	ok = ok and ended[0] and won_a[0] and ended[1] and not won_b[0]
	print("SMOKE_PVP_OK" if ok else "SMOKE_PVP_FAIL")
	quit(0 if ok else 1)
