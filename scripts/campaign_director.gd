extends Node

# In-battle 3-act narrative director for campaign missions.

const CampaignData := preload("res://scripts/campaign_data.gd")

var main_ref: Node
var radio: Control
var mission: Dictionary = {}
var script_data: Dictionary = {}
var elapsed := 0.0
var fired: Dictionary = {}


func setup(main_node: Node, mission_id: String, radio_ctrl: Control) -> void:
	main_ref = main_node
	radio = radio_ctrl
	mission = CampaignData.get_mission(mission_id)
	script_data = mission.get("radio_script", {})
	elapsed = 0.0
	fired.clear()


func advance(delta: float) -> void:
	if mission.is_empty() or not is_instance_valid(radio):
		return
	elapsed += delta
	_check_beat("intro", 2.2)
	_check_beat("act1", 32.0)
	_check_beat("side", 90.0)
	_check_beat("act2", 195.0)
	_check_beat("act3", 330.0)


func _check_beat(key: String, at_s: float) -> void:
	if fired.has(key) or elapsed < at_s:
		return
	fired[key] = true
	var lines: Array = script_data.get(key, [])
	if not lines.is_empty() and is_instance_valid(radio):
		radio.enqueue_batch(lines)


func on_metro_captured() -> void:
	_fire_reactive("on_metro")


func on_factory_built() -> void:
	_fire_reactive("on_factory")


func on_barracks_built() -> void:
	_fire_reactive("on_barracks")


func on_ruin_cleared() -> void:
	_fire_reactive("on_ruin")


func on_base_attacked() -> void:
	_fire_reactive("on_attack")


func on_door_opened() -> void:
	_fire_reactive("on_door")


func on_door_opened_idx(idx: int) -> void:
	_fire_reactive("on_door_%d" % idx)
	_fire_reactive("on_door")


func on_pow_rescued() -> void:
	_fire_reactive("on_pow_rescued")


func on_terminal_2_smashed() -> void:
	_fire_reactive("on_terminal_2")


func on_vault_found() -> void:
	_fire_reactive("on_vault_found")


func on_jammer_destroyed(done_n: int, total: int) -> void:
	var key := "on_jammer_%d" % done_n
	if done_n >= total and script_data.has("on_jammer_3"):
		key = "on_jammer_3"
	_fire_reactive(key)


func _fire_reactive(key: String) -> void:
	if fired.has(key) or not is_instance_valid(radio):
		return
	var lines: Array = script_data.get(key, [])
	if lines.is_empty():
		return
	fired[key] = true
	radio.enqueue_batch(lines)
