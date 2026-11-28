extends SceneTree

const District := preload("res://scenes/district.tscn")
var g: Node
var _f := 0

func _initialize() -> void:
	g = District.instantiate()
	g.faction = 1
	root.add_child(g)

func _process(_d: float) -> bool:
	_f += 1
	if _f == 4:
		for i in 600:
			g._physics_process(1.0 / 60.0)
		var enemy: int = 0
		for u: Dictionary in g.combat.units.values():
			if int(u.team) == 1:
				enemy += 1
		print("sp units=", g.combat.units.size(), " enemy=", enemy, " buildings=", g.economy.buildings.size(), " credits=", g.economy.credits, " faction=", g.economy.faction, " foe=", g.economy.faction_for(1), " elapsed=", snappedf(g.commander.elapsed, 0.1), " match_over=", g.match_over)
		var ok: bool = g.combat.units.size() >= 8 and g.economy.faction_for(1) == 0 and not g.match_over and g.commander.elapsed > 5.0
		print("SMOKE_SP_OK" if ok else "SMOKE_SP_FAIL")
	return _f >= 6