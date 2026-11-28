extends SceneTree

const CampaignData := preload("res://scripts/campaign_data.gd")

var _frames := 0
var _cmd: Node
var _game: Node


func _init() -> void:
	for k: Variant in CampaignData.CHARACTERS.keys():
		var ch: Dictionary = CampaignData.CHARACTERS[k]
		var tex := load(str(ch.portrait)) as Texture2D
		assert(tex != null, "Missing portrait: %s" % str(ch.portrait))
	assert(CampaignData.MISSIONS.size() == 14, "Expected 14 missions")
	var seen := {}
	for m: Dictionary in CampaignData.MISSIONS:
		var mid := str(m.id)
		assert(not seen.has(mid), "Duplicate mission id: %s" % mid)
		seen[mid] = true
		assert((m.get("briefing", []) as Array).size() >= 1, "Empty briefing: %s" % mid)
		var art_tex := load(str(m.art)) as Texture2D
		assert(art_tex != null, "Missing mission art: %s" % str(m.art))

	var cmd_scene := load("res://scenes/command.tscn") as PackedScene
	_cmd = cmd_scene.instantiate()
	root.add_child(_cmd)

	var dist_scene := load("res://scenes/district.tscn") as PackedScene
	_game = dist_scene.instantiate()
	_game.faction = 0
	_game.difficulty = 1
	_game.campaign_mission_id = "z1"
	root.add_child(_game)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		var cmap: Control = _cmd.campaign_map
		assert(cmap != null, "CampaignMap not created")
		cmap.refresh()
		assert(cmap.station_buttons.size() == 14, "Expected 14 station buttons")
		var cbrief: Control = _cmd.campaign_briefing
		assert(cbrief != null, "CampaignBriefing not created")
		for mid in ["z1", "z2", "m1", "m2"]:
			cbrief.start_sequence(mid, "briefing", false)
			assert(cbrief.visible, "Briefing did not open for %s" % mid)
		cbrief.hide()
		assert(_game.campaign_director != null, "CampaignDirector missing")
		assert(_game.campaign_radio != null, "CampaignRadio missing")
		_game.campaign_director.advance(3.0)
		assert(_game.campaign_radio._active, "CampaignRadio did not activate on intro beat")
	if _frames >= 6:
		print("SMOKE_CAMPAIGN_OK")
		return true
	return false
