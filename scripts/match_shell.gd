extends Node

const District := preload("res://scenes/district.tscn")
const Match := preload("res://scripts/main.gd")
const Menu := preload("res://scripts/match_menu.gd")
const StatsStore := preload("res://scripts/stats_store.gd")
const Achievements := preload("res://scripts/achievements.gd")
const LeaderboardClient := preload("res://scripts/leaderboard_client.gd")
const DailyOps := preload("res://scripts/daily_ops.gd")
const PvpClient := preload("res://scripts/pvp_client.gd")
const CampaignData := preload("res://scripts/campaign_data.gd")
const CampaignStore := preload("res://scripts/campaign_store.gd")
const CampaignMap := preload("res://scripts/campaign_map.gd")
const CampaignBriefing := preload("res://scripts/campaign_briefing.gd")
const FinaleCinematic := preload("res://scripts/finale_cinematic.gd")
const UnitModels := preload("res://scripts/unit_models.gd")
const BaseModels := preload("res://scripts/base_models.gd")
const SoundBank := preload("res://scripts/sound_bank.gd")
const SYNDICATE_STEALTH: Array[String] = [
	"res://assets/music/syndicate_stealth_1.mp3",
	"res://assets/music/syndicate_stealth_2.mp3",
]
const SYNDICATE_MAIN: Array[String] = [
	"res://assets/music/syndicate_main_1.mp3",
	"res://assets/music/syndicate_main_2.mp3",
]
const SYNDICATE_COMBAT: Array[String] = [
	"res://assets/music/syndicate_combat_1.mp3",
	"res://assets/music/syndicate_combat_2.mp3",
]
const ORDER_STEALTH: Array[String] = [
	"res://assets/music/order_stealth_1.mp3",
	"res://assets/music/order_stealth_2.mp3",
]
const ORDER_MAIN: Array[String] = [
	"res://assets/music/order_main_1.mp3",
	"res://assets/music/order_main_2.mp3",
]
const ORDER_COMBAT: Array[String] = [
	"res://assets/music/order_combat_1.mp3",
	"res://assets/music/order_combat_2.mp3",
]
const RKN_MAIN: Array[String] = [
	"res://assets/music/rkn_main_1.mp3",
	"res://assets/music/rkn_main_2.mp3",
]
const RKN_COMBAT: Array[String] = [
	"res://assets/music/rkn_combat_1.mp3",
	"res://assets/music/rkn_combat_2.mp3",
]
const F7_BOSS_TRACK := "res://assets/music/f7_boss_theme.mp3"

@onready var battlefield: Node = $Battlefield
@onready var menu: Menu = $FrontEnd/MatchMenu
var campaign_map: Control
var campaign_briefing: Control
var finale_cinematic: Control
var campaign_mission_id := ""
var game: Match
var music_player: AudioStreamPlayer
var music_tween: Tween
var campaign_music_player: AudioStreamPlayer
var campaign_music_tween: Tween
var battle_music_player: AudioStreamPlayer
var battle_music_tween: Tween
var stinger_player: AudioStreamPlayer
var _victory_stream: AudioStream
var _defeat_stream: AudioStream
var ui_sfx_player: AudioStreamPlayer
var _ui_click_stream: AudioStream
var _last_ui_click_ms := 0
var _battle_playlist: Array[String] = []
var _battle_track_idx := 0
var _audio_unlocked := false
var music_muted := false
var music_volume := 0.72
var sfx_volume := 1.0
var game_speed := 1.0
var locale := "ru"
var graphics_quality := 1
var cel_mode := 2
var battle_muted := false
var music_context := "menu"
var _default_campaign_stream: AudioStream
var _campaign_track_path := ""
var _radio_duck := false
var _pending_campaign_result: Dictionary = {}
var in_menu := true
var loading := false
var faction := 0
var difficulty := 1
var survival_mode := false
var daily_active := false
var daily_spec: Dictionary = {}
var pvp_client: Node
var leaderboard_client: Node
var pvp_active := false
var pvp_info: Dictionary = {}
var _prewarmed_audio: Array[Resource] = []

func _ready() -> void:
	if OS.get_cmdline_user_args().has("--map-viewer"):
		if is_instance_valid(menu):
			menu.hide()
		var viewer := preload("res://scripts/map_viewer.gd").new()
		viewer.name = "MapViewer"
		add_child(viewer)
		return
	if OS.has_feature("web"):
		Engine.max_physics_steps_per_frame = 3
	menu.campaign_requested.connect(_open_campaign_map)
	menu.start_requested.connect(func(side: int, level: int, survival: bool) -> void:
		campaign_mission_id = ""
		daily_active = false
		daily_spec = {}
		start_match(side, level, survival))
	menu.daily_requested.connect(start_daily_match)
	menu.restart_requested.connect(_restart)
	menu.menu_requested.connect(open_menu)
	menu.campaign_next_requested.connect(func(next_id: String) -> void:
		menu.hide()
		if next_id == "f7":
			var next_side := clampi(faction, 0, 1)
			if is_instance_valid(campaign_map):
				campaign_map.f7_faction = next_side
			CampaignStore.set_last(next_side, next_id)
		_set_campaign_music_for(next_id, "briefing")
		music_context = "briefing"
		_apply_music(true)
		campaign_briefing.set_muted(music_muted)
		campaign_briefing.start_sequence(next_id, "briefing", true))
	menu.campaign_map_requested.connect(_open_campaign_map)
	menu.music_toggled.connect(_toggle_music)
	menu.locale_toggled.connect(_toggle_locale)
	menu.fullscreen_toggled.connect(toggle_fullscreen)
	menu.graphics_toggled.connect(_cycle_graphics_quality)
	_setup_campaign_ui()
	pvp_client = PvpClient.new()
	pvp_client.name = "PvpClient"
	add_child(pvp_client)
	menu.pvp_quick_requested.connect(func(f: int) -> void: pvp_client.request_quick(f, _pvp_name()))
	menu.pvp_create_requested.connect(func(f: int) -> void: pvp_client.request_create(f, _pvp_name()))
	menu.pvp_join_requested.connect(func(code: String, f: int) -> void: pvp_client.request_join(code, f, _pvp_name()))
	menu.pvp_cancel_requested.connect(func() -> void: pvp_client.leave_room())
	pvp_client.waiting.connect(func(mode: String, code: String) -> void: menu.set_pvp_waiting(mode, code))
	pvp_client.room_error.connect(func(msg: String) -> void: menu.set_pvp_error(msg))
	pvp_client.disconnected.connect(func(reason: String) -> void:
		if in_menu and not loading:
			menu.set_pvp_error(reason))
	pvp_client.matched.connect(start_pvp_match)
	leaderboard_client = LeaderboardClient.new()
	leaderboard_client.name = "LeaderboardClient"
	add_child(leaderboard_client)
	menu.set_leaderboard_client(leaderboard_client)
	var saved_cfg := StatsStore.load_settings()
	Achievements.evaluate_all()
	music_muted = bool(saved_cfg.get("music_muted", false))
	music_volume = clampf(float(saved_cfg.get("music_volume", 0.72)), 0.0, 1.0)
	sfx_volume = clampf(float(saved_cfg.get("sfx_volume", 1.0)), 0.0, 1.0)
	game_speed = float(saved_cfg.get("game_speed", 1.0))
	locale = "en" if str(saved_cfg.get("locale", "ru")) == "en" else "ru"
	graphics_quality = clampi(int(saved_cfg.get("graphics_quality", StatsStore.detect_default_graphics_quality())), 0, 2)
	cel_mode = clampi(int(saved_cfg.get("cel_mode", 2)), 0, 2)
	TranslationServer.set_locale(locale)
	menu.set_music_muted(music_muted)
	menu.set_locale_state(locale)
	menu.set_graphics_quality(graphics_quality)
	_setup_music()
	_hook_frontend_buttons($FrontEnd)
	get_tree().node_added.connect(_on_tree_node_added)


func _hook_frontend_buttons(root: Node) -> void:
	if not is_instance_valid(root):
		return
	if root is BaseButton:
		_bind_ui_click(root as BaseButton)
	for ch in root.get_children():
		_hook_frontend_buttons(ch)


func _on_tree_node_added(node: Node) -> void:
	if node is BaseButton and is_instance_valid($FrontEnd) and $FrontEnd.is_ancestor_of(node):
		_bind_ui_click(node as BaseButton)


func _bind_ui_click(btn: BaseButton) -> void:
	if btn.name in ["Backdrop", "CodexBackdrop"]:
		return
	if not btn.pressed.is_connected(_play_ui_click):
		btn.pressed.connect(_play_ui_click)


func _play_ui_click() -> void:
	if not in_menu or loading or sfx_volume <= 0.01 or not is_instance_valid(ui_sfx_player) or _ui_click_stream == null:
		return
	var now := Time.get_ticks_msec()
	if now - _last_ui_click_ms < 45:
		return
	_last_ui_click_ms = now
	ui_sfx_player.stream = _ui_click_stream
	ui_sfx_player.volume_db = -9.5 + linear_to_db(sfx_volume)
	ui_sfx_player.pitch_scale = randf_range(0.96, 1.04)
	ui_sfx_player.play()

static func is_fullscreen() -> bool:
	var m := DisplayServer.window_get_mode()
	return m == DisplayServer.WINDOW_MODE_FULLSCREEN or m == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func toggle_fullscreen() -> void:
	if is_fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	if is_instance_valid(menu):
		menu.refresh_fullscreen_state()
	if is_instance_valid(game) and is_instance_valid(game.pause_menu):
		game.pause_menu.refresh_fullscreen_state()


# Menu & campaign music are ordinary Godot players on every platform. The web build ships
# both .mp3 tracks inside the .pck, so no page-level JavaScript is involved.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if kev.keycode == KEY_F11 or (kev.alt_pressed and (kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER)):
			toggle_fullscreen()
			get_viewport().set_input_as_handled()
			return
	if _audio_unlocked:
		return
	if event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch:
		if event.is_pressed():
			_audio_unlocked = true
			if music_context == "menu" and not music_muted and music_volume > 0.01 and is_instance_valid(music_player):
				if not music_player.playing:
					_apply_music(false)
				elif OS.has_feature("web") and music_player.get_playback_position() < 0.05:
					music_player.stop()
					_apply_music(false)

func _setup_music() -> void:
	var stream: AudioStream = load("res://assets/menu_theme.mp3")
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
		music_player = AudioStreamPlayer.new()
		music_player.name = "MenuMusic"
		music_player.bus = &"Master"
		music_player.stream = stream
		add_child(music_player)
	var cstream: AudioStream = load("res://assets/campaign_theme.mp3")
	if cstream is AudioStreamMP3:
		(cstream as AudioStreamMP3).loop = true
		_default_campaign_stream = cstream
		_campaign_track_path = "res://assets/campaign_theme.mp3"
		campaign_music_player = AudioStreamPlayer.new()
		campaign_music_player.name = "CampaignMusic"
		campaign_music_player.bus = &"Master"
		campaign_music_player.stream = cstream
		add_child(campaign_music_player)
	battle_music_player = AudioStreamPlayer.new()
	battle_music_player.name = "BattleMusic"
	battle_music_player.bus = &"Master"
	add_child(battle_music_player)
	battle_music_player.finished.connect(_on_battle_track_finished)
	if ResourceLoader.exists("res://assets/audio/sfx_victory.wav"):
		_victory_stream = load("res://assets/audio/sfx_victory.wav") as AudioStream
	if ResourceLoader.exists("res://assets/audio/sfx_defeat.wav"):
		_defeat_stream = load("res://assets/audio/sfx_defeat.wav") as AudioStream
	stinger_player = AudioStreamPlayer.new()
	stinger_player.name = "MatchStinger"
	stinger_player.bus = &"Master"
	add_child(stinger_player)
	if ResourceLoader.exists("res://assets/audio/sfx_click.wav"):
		_ui_click_stream = load("res://assets/audio/sfx_click.wav") as AudioStream
	ui_sfx_player = AudioStreamPlayer.new()
	ui_sfx_player.name = "FrontendUiSfx"
	ui_sfx_player.bus = &"Master"
	add_child(ui_sfx_player)
	music_context = "menu"
	_apply_music(false)

func _toggle_music() -> void:
	music_muted = not music_muted
	menu.set_music_muted(music_muted)
	if is_instance_valid(campaign_briefing):
		campaign_briefing.set_muted(music_muted)
	if is_instance_valid(finale_cinematic):
		finale_cinematic.set_muted(music_muted)
	_apply_music(false)
	_save_settings()


func _toggle_locale() -> void:
	_apply_locale("en" if locale == "ru" else "ru")


func _apply_locale(next_loc: String) -> void:
	locale = "en" if next_loc == "en" else "ru"
	TranslationServer.set_locale(locale)
	_save_settings()
	if is_instance_valid(menu):
		menu.set_locale_state(locale)
	if is_instance_valid(campaign_map):
		campaign_map.refresh()
	if is_instance_valid(game):
		game.initial_locale = locale
		game.refresh_locale_ui()


func _cycle_graphics_quality() -> void:
	graphics_quality = (graphics_quality + 1) % 3
	if is_instance_valid(menu):
		menu.set_graphics_quality(graphics_quality)
		if is_instance_valid(menu.codex_modal):
			menu.codex_modal.apply_graphics_quality(graphics_quality)
	_save_settings()


func _save_settings() -> void:
	StatsStore.update_settings({
		"music_muted": music_muted,
		"music_volume": music_volume,
		"sfx_volume": sfx_volume,
		"game_speed": game_speed,
		"locale": locale,
		"graphics_quality": graphics_quality,
		"cel_mode": cel_mode
	})

func _setup_campaign_ui() -> void:
	var fe := $FrontEnd
	campaign_map = CampaignMap.new()
	campaign_map.name = "CampaignMap"
	campaign_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	campaign_map.hide()
	fe.add_child(campaign_map)
	campaign_map.back_requested.connect(func() -> void:
		campaign_map.hide()
		music_context = "menu"
		_apply_music(true)
		menu.show_start())
	campaign_map.briefing_requested.connect(func(mid: String, launch_after: bool) -> void:
		var bm := CampaignData.get_mission(mid)
		if bm.is_empty() or not bool(bm.get("playable", false)):
			return
		if not CampaignStore.is_unlocked(mid, int(bm.faction), int(bm.index)):
			return
		campaign_map.hide()
		_set_campaign_music_for(mid, "briefing")
		music_context = "briefing"
		_apply_music(true)
		campaign_briefing.set_muted(music_muted)
		campaign_briefing.start_sequence(mid, "briefing", launch_after))
	campaign_map.quick_start_requested.connect(start_campaign_mission)
	campaign_map.finale_replay_requested.connect(func() -> void: _start_finale_cinematic(false))

	campaign_briefing = CampaignBriefing.new()
	campaign_briefing.name = "CampaignBriefing"
	campaign_briefing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	campaign_briefing.hide()
	fe.add_child(campaign_briefing)
	campaign_briefing.finished.connect(func(launch_battle: bool, mid: String) -> void:
		if launch_battle:
			start_campaign_mission(mid)
		elif not _pending_campaign_result.is_empty():
			var res: Dictionary = _pending_campaign_result.duplicate()
			_pending_campaign_result.clear()
			campaign_briefing.hide()
			music_context = "campaign_map"
			_apply_music(true)
			menu.show_campaign_result(res)
		else:
			_open_campaign_map())
	campaign_briefing.cancelled.connect(func() -> void:
		if not _pending_campaign_result.is_empty():
			var res: Dictionary = _pending_campaign_result.duplicate()
			_pending_campaign_result.clear()
			campaign_briefing.hide()
			music_context = "campaign_map"
			_apply_music(true)
			menu.show_campaign_result(res)
		else:
			_open_campaign_map())

	finale_cinematic = FinaleCinematic.new()
	finale_cinematic.name = "FinaleCinematic"
	finale_cinematic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	finale_cinematic.hide()
	fe.add_child(finale_cinematic)
	finale_cinematic.finished.connect(func(from_victory: bool) -> void:
		if from_victory:
			_set_campaign_music_for("f7", "epilogue")
			music_context = "briefing"
			_apply_music(true)
			campaign_briefing.set_muted(music_muted)
			campaign_briefing.start_sequence("f7", "epilogue_win", false)
		else:
			music_context = "campaign_map"
			_apply_music(true))


func _start_finale_cinematic(from_victory: bool) -> void:
	if not is_instance_valid(finale_cinematic):
		return
	music_context = "cinematic"
	_apply_music(false)
	if is_instance_valid(stinger_player):
		stinger_player.stop()
	finale_cinematic.play_finale(music_muted, from_victory)

func _set_campaign_music_for(mid: String, mode: String) -> void:
	if not is_instance_valid(campaign_music_player):
		return
	var want_f7 := (mid == "f7" and mode == "briefing" and ResourceLoader.exists(F7_BOSS_TRACK))
	var target_path := F7_BOSS_TRACK if want_f7 else "res://assets/campaign_theme.mp3"
	if _campaign_track_path == target_path:
		return
	_campaign_track_path = target_path
	campaign_music_player.stop()
	if want_f7:
		var s: AudioStream = load(F7_BOSS_TRACK)
		if s is AudioStreamMP3:
			(s as AudioStreamMP3).loop = true
		campaign_music_player.stream = s
	else:
		campaign_music_player.stream = _default_campaign_stream


func _open_campaign_map() -> void:
	menu.hide()
	if is_instance_valid(campaign_briefing):
		campaign_briefing.hide()
	battle_muted = false
	_radio_duck = false
	_set_campaign_music_for("", "map")
	music_context = "campaign_map"
	_apply_music(true)
	if is_instance_valid(campaign_map):
		campaign_map.refresh()
		campaign_map.show()

func start_campaign_mission(mid: String) -> void:
	var m := CampaignData.get_mission(mid)
	if m.is_empty() or not bool(m.get("playable", false)):
		return
	if not CampaignStore.is_unlocked(mid, int(m.faction), int(m.index)):
		return
	daily_active = false
	daily_spec = {}
	campaign_mission_id = mid
	var chosen_f7: int = campaign_map.f7_faction if is_instance_valid(campaign_map) else int(CampaignStore.load_progress().get("last_faction", 0))
	var side := clampi(chosen_f7, 0, 1) if int(m.faction) == 2 else int(m.faction)
	if int(m.faction) != 2 and is_instance_valid(campaign_map):
		campaign_map.f7_faction = clampi(side, 0, 1)
	CampaignStore.set_last(side, mid)
	if is_instance_valid(campaign_map):
		campaign_map.hide()
	if is_instance_valid(campaign_briefing):
		campaign_briefing.hide()
	if is_instance_valid(finale_cinematic):
		finale_cinematic.stop_and_hide()
	var m_diff := int(m.get("difficulty", 1))
	start_match(side, m_diff, false)

func _build_battle_playlist(side: int, mid: String, survival: bool) -> Array[String]:
	if side == 1:
		if mid in ["m2", "m6"]:
			return [ORDER_STEALTH[0], ORDER_STEALTH[1], ORDER_MAIN[0], ORDER_MAIN[1]]
		if survival or mid in ["m4", "m5", "f7"]:
			return [ORDER_COMBAT[0], ORDER_COMBAT[1], ORDER_MAIN[0], ORDER_MAIN[1]]
		return [ORDER_MAIN[0], ORDER_MAIN[1], ORDER_COMBAT[0], ORDER_STEALTH[0], ORDER_COMBAT[1], ORDER_STEALTH[1]]
	if side == 2:
		if survival or mid == "f7":
			return [RKN_COMBAT[0], RKN_COMBAT[1], RKN_MAIN[0], RKN_MAIN[1]]
		return [RKN_MAIN[0], RKN_MAIN[1], RKN_COMBAT[0], RKN_COMBAT[1]]
	if side != 0:
		return []
	if mid in ["z1", "z2", "z6"]:
		return [SYNDICATE_STEALTH[0], SYNDICATE_STEALTH[1], SYNDICATE_MAIN[0], SYNDICATE_MAIN[1]]
	if survival or mid in ["z4", "z5", "f7"]:
		return [SYNDICATE_COMBAT[0], SYNDICATE_COMBAT[1], SYNDICATE_MAIN[0], SYNDICATE_MAIN[1]]
	return [SYNDICATE_MAIN[0], SYNDICATE_MAIN[1], SYNDICATE_COMBAT[0], SYNDICATE_STEALTH[0], SYNDICATE_COMBAT[1], SYNDICATE_STEALTH[1]]

func _load_battle_track(idx: int) -> bool:
	if not is_instance_valid(battle_music_player) or idx < 0 or idx >= _battle_playlist.size():
		return false
	var stream: AudioStream = load(_battle_playlist[idx])
	if not (stream is AudioStreamMP3):
		return false
	(stream as AudioStreamMP3).loop = false
	battle_music_player.stream = stream
	return true

func _on_battle_track_finished() -> void:
	if music_context != "battle" or _battle_playlist.is_empty():
		return
	if music_muted or battle_muted or music_volume <= 0.01:
		return
	_battle_track_idx = (_battle_track_idx + 1) % _battle_playlist.size()
	if _load_battle_track(_battle_track_idx):
		_apply_music(true)

func _on_boss_phase_started() -> void:
	if not is_instance_valid(game):
		return
	if ResourceLoader.exists(F7_BOSS_TRACK):
		_battle_playlist = [F7_BOSS_TRACK]
	else:
		_battle_playlist = [SYNDICATE_COMBAT[0], SYNDICATE_COMBAT[1], SYNDICATE_MAIN[0]]
	_battle_track_idx = 0
	if is_instance_valid(game.sound):
		game.sound.has_battle_music = true
		game.sound._apply_volumes()
	if _load_battle_track(0):
		if ResourceLoader.exists(F7_BOSS_TRACK) and battle_music_player.stream is AudioStreamMP3:
			(battle_music_player.stream as AudioStreamMP3).loop = true
		if is_instance_valid(game.audio_arena) and game.audio_arena.has_method("set_music_player"):
			game.audio_arena.set_music_player(battle_music_player)
		music_context = "battle"
		battle_music_player.stop()
		_apply_music(true)

func _apply_music(smooth: bool = true) -> void:
	var audible := (not music_muted) and music_volume > 0.01
	var base_db := -8.0 + linear_to_db(clampf(music_volume / 0.72, 0.01, 1.5))
	var menu_active := audible and (music_context == "menu")
	var camp_active := audible and (music_context == "campaign_map" or music_context == "briefing")
	var camp_db := base_db - (1.2 if _campaign_track_path == F7_BOSS_TRACK else (3.0 if music_context == "briefing" else 0.0))
	var battle_audible := audible and (not battle_muted)
	var battle_active := battle_audible and (music_context == "battle") and is_instance_valid(battle_music_player) and battle_music_player.stream != null
	var boss_boost := 2.0 if (_battle_playlist.size() == 1 and _battle_playlist[0] == F7_BOSS_TRACK) else 0.0
	var battle_db := base_db - 2.5 + boss_boost - (7.5 if _radio_duck else 0.0)
	_apply_track(music_player, menu_active, base_db, smooth, "menu")
	_apply_track(campaign_music_player, camp_active, camp_db, smooth, "campaign")
	_apply_track(battle_music_player, battle_active, battle_db, smooth, "battle")

func _apply_track(player: AudioStreamPlayer, active: bool, target_db: float, smooth: bool, slot: String) -> void:
	if not is_instance_valid(player):
		return
	var tw: Tween = campaign_music_tween if slot == "campaign" else (battle_music_tween if slot == "battle" else music_tween)
	if tw != null and tw.is_valid():
		tw.kill()
	if not active:
		if not player.playing:
			return
		if smooth:
			tw = create_tween()
			tw.tween_property(player, "volume_db", -45.0, 0.45)
			tw.tween_callback(player.stop)
		else:
			player.stop()
		if slot == "campaign":
			campaign_music_tween = tw
		elif slot == "battle":
			battle_music_tween = tw
		else:
			music_tween = tw
		return
	if not player.playing:
		player.volume_db = -34.0 if smooth else target_db
		player.play()
	if smooth:
		tw = create_tween()
		tw.tween_property(player, "volume_db", target_db, 0.45)
	else:
		player.volume_db = target_db
	if slot == "campaign":
		campaign_music_tween = tw
	elif slot == "battle":
		battle_music_tween = tw
	else:
		music_tween = tw

func _pvp_name() -> String:
	var saved_name := str(StatsStore.load_settings().get("player_name", "")).strip_edges()
	if not saved_name.is_empty():
		return saved_name
	return TranslationServer.translate("Игрок %d") % (randi() % 900 + 100)

func start_daily_match() -> void:
	if loading:
		return
	campaign_mission_id = ""
	daily_spec = DailyOps.spec_for_date(DailyOps.today_utc_key())
	daily_active = true
	start_match(int(daily_spec.get("player_faction", 0)), int(daily_spec.get("difficulty", 1)), false)

func start_pvp_match(info: Dictionary) -> void:
	if loading or not in_menu:
		return
	daily_active = false
	daily_spec = {}
	pvp_info = info
	pvp_active = true
	var team: int = int(info.get("team", 0))
	var my_f: int = int(info.f0) if team == 0 else int(info.f1)
	start_match(my_f, 1, false)

func start_match(side: int, level: int = 1, survival: bool = false) -> void:
	if not pvp_active:
		pvp_client.leave_room()
	if loading or (is_instance_valid(game) and not game.match_over):
		return
	loading = true
	in_menu = false
	faction = clampi(side, 0, 2)
	if faction == 2 and (pvp_active or (campaign_mission_id.is_empty() and not CampaignStore.is_rkn_unlocked())):
		faction = 0
	difficulty = clampi(level, 0, 2)
	survival_mode = survival
	battle_muted = false
	_radio_duck = false
	music_context = "silent"
	_apply_music(true)
	var mission_lbl := ""
	if not pvp_active and not campaign_mission_id.is_empty():
		var cm := CampaignData.get_mission(campaign_mission_id)
		if not cm.is_empty():
			mission_lbl = "%s · %s" % [str(cm.get("code", "")), tr(str(cm.get("title", "")))]
	elif not pvp_active and daily_active and not daily_spec.is_empty():
		mission_lbl = "%s · %s" % [str(daily_spec.get("date_key", "")), tr(str(daily_spec.get("codename", "")))]
	menu.show_loading(faction, difficulty, mission_lbl)
	# Give the browser/WebGL compositor two frames to paint the loading card before heavy scene setup.
	await get_tree().process_frame
	await get_tree().process_frame
	_clear_match()
	menu.set_loading_progress(0.45, "Перекладываем плитку в центре Москвы…")
	await get_tree().process_frame
	game = District.instantiate() as Match
	game.faction = faction
	game.difficulty = difficulty
	game.survival_mode = survival_mode
	game.daily_mode = daily_active and not pvp_active and campaign_mission_id.is_empty()
	game.daily_spec = daily_spec.duplicate(true) if game.daily_mode else {}
	game.campaign_mission_id = "" if pvp_active else campaign_mission_id
	if game.campaign_mission_id.is_empty() and not pvp_active and not game.daily_mode:
		game.map_id = menu.selected_map_id
	game.initial_music_muted = music_muted
	game.initial_music_volume = music_volume
	game.initial_sfx_volume = sfx_volume
	game.initial_game_speed = game_speed
	game.initial_locale = locale
	game.initial_graphics_quality = graphics_quality
	game.initial_cel_mode = cel_mode
	game.music_volume_changed.connect(func(v: float):
		music_volume = clampf(v, 0.0, 1.0)
		_apply_music(false)
		_save_settings())
	game.sfx_volume_changed.connect(func(v: float):
		sfx_volume = clampf(v, 0.0, 1.0)
		_save_settings())
	game.game_speed_changed.connect(func(spd: float):
		game_speed = spd
		_save_settings())
	game.graphics_quality_changed.connect(func(q: int):
		graphics_quality = clampi(q, 0, 2)
		if is_instance_valid(menu):
			menu.set_graphics_quality(graphics_quality)
			if is_instance_valid(menu.codex_modal):
				menu.codex_modal.apply_graphics_quality(graphics_quality)
		_save_settings())
	game.cel_mode_changed.connect(func(m: int):
		cel_mode = clampi(m, 0, 2)
		if is_instance_valid(menu) and is_instance_valid(menu.codex_modal):
			menu.codex_modal.apply_cel_mode(cel_mode)
		_save_settings())
	game.locale_changed.connect(_apply_locale)
	game.fullscreen_toggled.connect(toggle_fullscreen)
	game.audio_mute_changed.connect(func(m: bool):
		battle_muted = m
		_apply_music(false))
	game.radio_duck_changed.connect(func(d: bool):
		_radio_duck = d
		_apply_music(true))
	if pvp_active:
		var t: int = int(pvp_info.get("team", 0))
		var opp_f: int = int(pvp_info.f1) if t == 0 else int(pvp_info.f0)
		game.pvp_mode = true
		game.pvp_is_host = t == 0
		game.local_team = t
		game.enemy_faction = opp_f
		game.pvp_client = pvp_client
		game.pvp_opponent_name = str(pvp_info.n1) if t == 0 else str(pvp_info.n0)
	game.match_ended.connect(_on_match_ended)
	game.match_ending_started.connect(_on_match_ending_started)
	game.boss_phase_started.connect(_on_boss_phase_started)
	game.restart_requested.connect(_restart)
	game.menu_requested.connect(open_menu)
	game.campaign_map_requested.connect(_return_to_campaign_map)
	_battle_playlist = _build_battle_playlist(faction, "" if pvp_active else campaign_mission_id, survival_mode)
	_battle_track_idx = 0
	var active_factions: Array[int] = [faction]
	var opp_f := game.enemy_faction if game.enemy_faction >= 0 else ((1 - faction) if faction < 2 else 0)
	if not active_factions.has(opp_f):
		active_factions.append(opp_f)
	if campaign_mission_id == "f7" and not pvp_active:
		active_factions = [0, 1, 2]
	var prewarm_units: Array[String] = UnitModels.kinds_for_factions(active_factions)
	var prewarm_bases: Array[String] = BaseModels.prewarm_paths_for(active_factions)
	var total_glbs := prewarm_units.size() + prewarm_bases.size()
	var done_glbs := 0
	var frame_t0 := Time.get_ticks_msec()
	for uk: String in prewarm_units:
		UnitModels.prewarm_one(uk)
		done_glbs += 1
		if Time.get_ticks_msec() - frame_t0 >= 40:
			menu.set_loading_progress(lerpf(0.45, 0.65, float(done_glbs) / maxf(1.0, float(total_glbs))), "Собираем технику и бойцов…")
			await get_tree().process_frame
			frame_t0 = Time.get_ticks_msec()
	for bp: String in prewarm_bases:
		BaseModels.prewarm_one(bp)
		done_glbs += 1
		if Time.get_ticks_msec() - frame_t0 >= 40:
			menu.set_loading_progress(lerpf(0.45, 0.65, float(done_glbs) / maxf(1.0, float(total_glbs))), "Готовим модули базы…")
			await get_tree().process_frame
			frame_t0 = Time.get_ticks_msec()
	menu.set_loading_progress(0.65, "Заряжаем самокаты и варим лавандовый раф…")
	await get_tree().process_frame
	if _prewarmed_audio.is_empty():
		var audio_paths := SoundBank.audio_asset_paths()
		var total_aud := audio_paths.size()
		var done_aud := 0
		frame_t0 = Time.get_ticks_msec()
		for ap: String in audio_paths:
			var res := load(ap)
			if res != null:
				_prewarmed_audio.append(res)
			done_aud += 1
			if Time.get_ticks_msec() - frame_t0 >= 40:
				menu.set_loading_progress(lerpf(0.65, 0.78, float(done_aud) / maxf(1.0, float(total_aud))), "Заряжаем самокаты и варим лавандовый раф…")
				await get_tree().process_frame
				frame_t0 = Time.get_ticks_msec()
	menu.set_loading_progress(0.80, "Строим кварталы Москвы…")
	await get_tree().process_frame
	battlefield.add_child(game)
	if is_instance_valid(game.sound):
		game.sound.has_battle_music = not _battle_playlist.is_empty()
		game.sound._apply_volumes()
	# Stagger 3D scene & shader compilation across small single-frame batches behind the loading screen
	# so even a brand-new visitor with an empty ANGLE shader cache never hits Chrome's unresponsive warning.
	game.rig.camera.size = 96.0
	game.rig.focus_on(Vector3.ZERO)
	var deferred_scenery: Array[Node3D] = []
	var scenery := game.get_node_or_null("Scenery") as Node3D
	if is_instance_valid(scenery):
		for ch: Node in scenery.get_children():
			if ch is Node3D and (String(ch.name).begins_with("District_") or String(ch.name) == "VegetationPlots"):
				var ch3 := ch as Node3D
				if ch3.visible:
					ch3.visible = false
					deferred_scenery.append(ch3)
	if is_instance_valid(game.base):
		game.base.visible = false
	if is_instance_valid(game.troops):
		game.troops.visible = false
	if is_instance_valid(game.fog):
		game.fog.visible = false
	menu.set_loading_progress(0.82, "Подготавливаем дороги и памятники…")
	await get_tree().process_frame
	for ds: Node3D in deferred_scenery:
		if is_instance_valid(ds):
			ds.visible = true
	menu.set_loading_progress(0.85, "Расставляем кварталы и парки…")
	await get_tree().process_frame
	if is_instance_valid(game.base):
		game.base.visible = true
	for view: Dictionary in game.base.structures.values():
		view.body.visible = true
	for view: Dictionary in game.base.vehicles.values():
		view.body.visible = true
	menu.set_loading_progress(0.87, "Прогреваем шейдеры базы…")
	await get_tree().process_frame
	if is_instance_valid(game.troops):
		game.troops.visible = true
	for view: Dictionary in game.troops.views.values():
		view.body.visible = true
	menu.set_loading_progress(0.89, "Прогреваем шейдеры войск…")
	await get_tree().process_frame
	if is_instance_valid(game.fog):
		game.fog.visible = true
	menu.set_loading_progress(0.91, "Поднимаем туман войны…")
	await get_tree().process_frame
	for fx_stage in 6:
		if game.troops.effects.prewarm_shader_batch(Vector3.ZERO, fx_stage):
			menu.set_loading_progress(lerpf(0.92, 0.98, float(fx_stage + 1) / 6.0), "Прогреваем шейдеры и отключаем врагу воду…")
			await get_tree().process_frame
	await get_tree().process_frame
	game.troops.effects.clear()
	game.base.sync()
	game.troops.sync(game.selected)
	game.rig.camera.size = 32.0
	game.go_home()
	menu.set_loading_progress(1.0, "Вход в район…")
	await get_tree().process_frame
	menu.hide()
	loading = false
	if not _battle_playlist.is_empty() and _load_battle_track(0):
		music_context = "battle"
		_apply_music(true)

func _restart() -> void:
	if loading:
		return
	if pvp_active:
		open_menu()
		return
	_pending_campaign_result.clear()
	if is_instance_valid(stinger_player):
		stinger_player.stop()
	if is_instance_valid(campaign_briefing):
		campaign_briefing.hide()
	if is_instance_valid(campaign_map):
		campaign_map.hide()
	if is_instance_valid(game):
		if is_instance_valid(game.sound):
			game.sound.silence()
		_clear_match()
	start_match(faction, difficulty, survival_mode)

func _leave_match_to_frontend() -> void:
	pvp_active = false
	daily_active = false
	daily_spec = {}
	campaign_mission_id = ""
	_pending_campaign_result.clear()
	if is_instance_valid(stinger_player):
		stinger_player.stop()
	pvp_client.leave_room()
	menu.reset_pvp()
	if is_instance_valid(campaign_map):
		campaign_map.hide()
	if is_instance_valid(campaign_briefing):
		campaign_briefing.hide()
	if is_instance_valid(finale_cinematic):
		finale_cinematic.stop_and_hide()
	in_menu = true
	battle_muted = false
	_radio_duck = false
	_clear_match()

func open_menu() -> void:
	if loading:
		return
	_leave_match_to_frontend()
	music_context = "menu"
	menu.show_start()
	_apply_music(true)

func _return_to_campaign_map() -> void:
	if loading:
		return
	_leave_match_to_frontend()
	_open_campaign_map()

func _clear_match() -> void:
	if is_instance_valid(battle_music_player):
		battle_music_player.stop()
		battle_music_player.stream = null
		battle_music_player.playback_type = AudioServer.PLAYBACK_TYPE_DEFAULT
	_battle_playlist.clear()
	if not is_instance_valid(game):
		return
	battlefield.remove_child(game)
	game.queue_free()
	game = null

func _on_match_ending_started(won: bool) -> void:
	_radio_duck = true
	_apply_music(true)
	if battle_muted or sfx_volume <= 0.01 or not is_instance_valid(stinger_player):
		return
	var st: AudioStream = _victory_stream if won else _defeat_stream
	if st == null:
		return
	stinger_player.stop()
	stinger_player.stream = st
	stinger_player.volume_db = (-1.5 if won else -2.0) + linear_to_db(sfx_volume)
	stinger_player.pitch_scale = 1.0
	stinger_player.play()

func _on_match_ended(won: bool) -> void:
	in_menu = true
	if pvp_active:
		pvp_client.leave_room()
	if not pvp_active and not campaign_mission_id.is_empty():
		var mid := campaign_mission_id
		var elapsed_s := game.commander.elapsed if is_instance_valid(game) and is_instance_valid(game.commander) else 0.0
		var summary: Dictionary = game.build_mission_summary(won) if is_instance_valid(game) else {}
		if won:
			summary["best_stars_prev"] = CampaignStore.get_stars(mid)
			CampaignStore.mark_completed(mid, elapsed_s, int(summary.get("stars", 1)))
		else:
			summary["best_stars_prev"] = CampaignStore.get_stars(mid)
		StatsStore.record_match(won, faction, elapsed_s, false, 0)
		var camp_achs := Achievements.evaluate_all(0)
		summary["new_achievements"] = camp_achs
		if won and is_instance_valid(leaderboard_client):
			leaderboard_client.submit_campaign_progress(faction)
		_pending_campaign_result = summary
		_clear_match()
		battle_muted = false
		_radio_duck = false
		if mid == "f7" and won and is_instance_valid(finale_cinematic):
			_start_finale_cinematic(true)
			return
		_set_campaign_music_for(mid, "epilogue")
		music_context = "briefing"
		_apply_music(true)
		campaign_briefing.set_muted(music_muted)
		campaign_briefing.start_sequence(mid, "epilogue_win" if won else "epilogue_lose", false)
		return
	var elapsed_m := game.commander.elapsed
	var waves_m := int(game.commander.waves_sent)
	var kills_m := int(game.combat.match_stats.get("kills_%d" % game.local_team, 0))
	StatsStore.record_match(won, faction, elapsed_m, survival_mode, waves_m)
	if daily_active and won and not daily_spec.is_empty():
		StatsStore.record_daily_win(str(daily_spec.get("date_key", DailyOps.today_utc_key())), elapsed_m)
	var newly_achs := Achievements.evaluate_all(waves_m if survival_mode else 0)
	if is_instance_valid(leaderboard_client):
		if survival_mode and waves_m >= 1:
			leaderboard_client.submit_score({
				"board": "survival",
				"faction": faction,
				"difficulty": difficulty,
				"waves": waves_m,
				"time_s": maxi(5, roundi(elapsed_m)),
				"stars": 0,
				"completed": 0,
				"kills": kills_m
			})
		elif daily_active and not pvp_active and won and elapsed_m >= 15.0:
			leaderboard_client.submit_score({
				"board": "daily",
				"faction": faction,
				"difficulty": difficulty,
				"waves": 0,
				"time_s": roundi(elapsed_m),
				"stars": 0,
				"completed": 0,
				"kills": kills_m
			})
		elif not pvp_active and not survival_mode and won and elapsed_m >= 15.0:
			leaderboard_client.submit_score({
				"board": "skirmish",
				"faction": faction,
				"difficulty": difficulty,
				"waves": 0,
				"time_s": roundi(elapsed_m),
				"stars": 0,
				"completed": 0,
				"kills": kills_m
			})
	var extra := {
		"kills": kills_m,
		"losses": int(game.combat.match_stats.get("losses_%d" % game.local_team, 0)),
		"ruins": int(game.session_ruins),
		"crates": int(game.session_crates),
		"new_achievements": newly_achs
	}
	menu.show_result(won,faction,elapsed_m,game.economy.unloaded_total,waves_m,extra)
	battle_muted = false
	_radio_duck = false
	music_context = "menu"
	_apply_music(true)

func _exit_tree() -> void:
	# A stream still playing when the tree is torn down is reported as a leaked
	# ObjectDB instance at exit; stop it and drop the reference here.
	if music_tween != null and music_tween.is_valid():
		music_tween.kill()
	if campaign_music_tween != null and campaign_music_tween.is_valid():
		campaign_music_tween.kill()
	if battle_music_tween != null and battle_music_tween.is_valid():
		battle_music_tween.kill()
	if is_instance_valid(music_player):
		music_player.stop()
		music_player.stream = null
	music_player = null
	if is_instance_valid(campaign_music_player):
		campaign_music_player.stop()
		campaign_music_player.stream = null
	campaign_music_player = null
	if is_instance_valid(battle_music_player):
		battle_music_player.stop()
		battle_music_player.stream = null
	battle_music_player = null
	if is_instance_valid(stinger_player):
		stinger_player.stop()
		stinger_player.stream = null
	stinger_player = null
	_victory_stream = null
	_defeat_stream = null
	if get_tree() != null and get_tree().node_added.is_connected(_on_tree_node_added):
		get_tree().node_added.disconnect(_on_tree_node_added)
	if is_instance_valid(ui_sfx_player):
		ui_sfx_player.stop()
		ui_sfx_player.stream = null
	ui_sfx_player = null
	_ui_click_stream = null
	_prewarmed_audio.clear()
