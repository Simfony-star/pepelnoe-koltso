extends Node

const RATE := 22050
const PROC_RATE := 11025
const POOL := 28
const VOICE_KEYS: Array[String] = [
	"syn_sel_1", "syn_sel_2", "syn_sel_3", "syn_move_1", "syn_move_2", "syn_move_3", "syn_atk_1", "syn_atk_2", "syn_ready", "syn_poke_1", "syn_poke_2",
	"ord_sel_1", "ord_sel_2", "ord_move_1", "ord_move_2", "ord_atk_1", "ord_atk_2", "ord_ready", "ord_poke_1", "ord_poke_2",
	"rkn_sel_1", "rkn_sel_2", "rkn_move_1", "rkn_move_2", "rkn_atk_1", "rkn_atk_2", "rkn_ready", "rkn_poke_1", "rkn_poke_2",
	"alert_attack", "alert_building", "alert_lowpower", "alert_crate"
]
const SFX_KEYS: Array[String] = [
	"rifle_1", "rifle_2", "rifle_3",
	"shell_1", "shell_2",
	"burst_small_1", "burst_small_2",
	"burst_heavy_1", "burst_heavy_2",
	"shock", "beam", "pulse", "flame", "blade",
	"hit_armor_1", "hit_armor_2", "grunt",
	"ruin_collapse", "wood_shatter", "build", "slab", "emp",
	"water_splash_1", "water_splash_2",
	"click", "order", "attack_order", "repair", "alert", "ready", "cash",
	"scream_1", "scream_2", "scream_4", "scream_wilhelm",
	"promotion", "streak", "uber_deploy", "victory", "defeat",
	"thunder", "metal_creak", "distant_battle",
]
const AMB_KEYS: Array[String] = ["wind", "rain", "metro_bed", "combat_bed", "battle_rhythm"]
const BOSS_SFX_SPECS: Array = [
	["ban_hammer", "res://assets/audio/sfx_ban_hammer.wav", 210.0],
	["rkn_siren", "res://assets/audio/sfx_rkn_siren.wav", 310.0],
	["orbital_emp", "res://assets/audio/sfx_orbital_emp.wav", 150.0],
]

var streams: Dictionary = {}
var voice_streams: Dictionary = {}
var voice_player: AudioStreamPlayer
var players: Array[AudioStreamPlayer] = []
var ambient: AudioStreamPlayer
var ambient_rain: AudioStreamPlayer
var ambient_combat: AudioStreamPlayer
var ambient_rhythm: AudioStreamPlayer
var cooldowns: Dictionary = {}
var muted := false
var sfx_volume := 1.0
var music_volume := 0.72
var has_battle_music := false
var _combat_heat := 0.0
var _smooth_heat := 0.0
var _rain_amount := 0.0
var _night_amount := 0.0
var underground := false
var _biome_id := "center"
var camera_focus := Vector2.ZERO
var _amb_timer := 3.5
var _next_player := 0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 4192837
	_build_streams()
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.name = "Sfx_%d" % i
		add_child(p)
		players.append(p)
	ambient = AudioStreamPlayer.new()
	ambient.name = "AmbientCity"
	ambient.stream = streams["wind"]
	ambient.volume_db = -25.5
	add_child(ambient)
	ambient.play()
	ambient_rain = AudioStreamPlayer.new()
	ambient_rain.name = "AmbientRain"
	ambient_rain.stream = streams["rain"]
	ambient_rain.volume_db = -80.0
	add_child(ambient_rain)
	ambient_rain.play()
	ambient_combat = AudioStreamPlayer.new()
	ambient_combat.name = "AmbientCombat"
	ambient_combat.stream = streams["combat_bed"]
	ambient_combat.volume_db = -80.0
	add_child(ambient_combat)
	ambient_combat.play()
	ambient_rhythm = AudioStreamPlayer.new()
	ambient_rhythm.name = "AmbientRhythm"
	ambient_rhythm.stream = streams["battle_rhythm"]
	ambient_rhythm.volume_db = -80.0
	add_child(ambient_rhythm)
	ambient_rhythm.play()
	voice_player = AudioStreamPlayer.new()
	voice_player.name = "VoiceRadioPlayer"
	add_child(voice_player)
	_apply_volumes()

func _process(delta: float) -> void:
	if muted:
		return
	_combat_heat = maxf(0.0, _combat_heat - delta * 0.095)
	_smooth_heat = lerpf(_smooth_heat, _combat_heat, clampf(delta * (2.6 if _combat_heat > _smooth_heat else 0.75), 0.0, 1.0))
	_amb_timer -= delta
	if _amb_timer <= 0.0:
		_amb_timer = _rng.randf_range(3.2, 6.8) if _smooth_heat >= 0.32 else _rng.randf_range(4.5, 9.5)
		if _smooth_heat >= 0.32:
			if not underground and _smooth_heat >= 0.62 and _rng.randf() < 0.35:
				play("siren_far", -16.5, _rng.randf_range(0.95, 1.05), 5.0)
			else:
				play("distant_battle", -14.5 + _smooth_heat * 4.5, _rng.randf_range(0.88, 1.10), 2.5)
		elif underground:
			play("distant_city" if _rng.randf() < 0.58 else "metal_creak", -14.5, _rng.randf_range(0.84, 1.04), 3.0)
		elif _rain_amount >= 0.65 and _rng.randf() < 0.22:
			play("thunder", -18.5, _rng.randf_range(0.84, 1.02), 28.0)
		elif _night_amount >= 0.55:
			play("cricket", -17.0, _rng.randf_range(0.92, 1.08), 2.5)
		elif _rng.randf() < 0.68:
			play("bird_1" if _rng.randf() < 0.55 else "bird_2", -15.0, _rng.randf_range(0.92, 1.12), 2.0)
		else:
			play("distant_city", -18.0, _rng.randf_range(0.90, 1.10), 3.0)
	_apply_volumes()

func set_biome(map_id: String, is_under: bool) -> void:
	_biome_id = map_id
	underground = is_under
	if is_instance_valid(ambient):
		ambient.stream = streams["metro_bed"] if is_under else streams["wind"]
		match map_id:
			"zil_factory": ambient.pitch_scale = 0.88
			"ostankino", "msu_hills": ambient.pitch_scale = 1.08
			"moscow_city": ambient.pitch_scale = 0.94
			_: ambient.pitch_scale = 1.0
		if not muted:
			ambient.play()
	_apply_volumes()

func set_environment(rain: float, night: float) -> void:
	_rain_amount = clampf(rain, 0.0, 1.0)
	_night_amount = clampf(night, 0.0, 1.0)
	_apply_volumes()

func atten_for(world_pos: Vector3) -> float:
	if world_pos == Vector3.ZERO:
		return 0.0
	var dist := Vector2(world_pos.x - camera_focus.x, world_pos.z - camera_focus.y).length()
	return lerpf(0.0, -8.5, clampf((dist - 16.0) / 36.0, 0.0, 1.0))

func notify_combat(weight: float = 0.35) -> void:
	_combat_heat = minf(1.0, _combat_heat + weight)

func play_infantry_scream(world_pos: Vector3 = Vector3.ZERO) -> void:
	var now := Time.get_ticks_msec() * 0.001
	if streams.has("scream_wilhelm") and _rng.randf() < 0.24 and now >= float(cooldowns.get("scream_wilhelm", 0.0)):
		play("scream_wilhelm", -3.0 + atten_for(world_pos), 1.0, 4.5)
	else:
		var picks := ["scream_1", "scream_2", "scream_4"]
		play(picks[_rng.randi_range(0, picks.size() - 1)], -3.5 + atten_for(world_pos), _rng.randf_range(0.86, 1.18), 0.14)
	notify_combat(0.22)

func play_robot_death(world_pos: Vector3 = Vector3.ZERO) -> void:
	var att := atten_for(world_pos)
	var rk := "robot_death_2" if _rng.randf() < 0.5 else "robot_death_1"
	play(rk, -3.8 + att, _rng.randf_range(0.90, 1.12), 0.12, "robot_death")
	play("hit_armor_2" if _rng.randf() < 0.5 else "hit_armor_1", -6.0 + att, _rng.randf_range(0.85, 1.08), 0.10, "robot_death_clank")
	notify_combat(0.22)

func play_hit(is_infantry: bool, heavy: bool, world_pos: Vector3 = Vector3.ZERO) -> void:
	var att := atten_for(world_pos)
	if is_infantry:
		play("grunt", (-4.0 if heavy else -6.0) + att, _rng.randf_range(0.90, 1.12), 0.11, "grunt")
	else:
		var hk := "hit_armor_2" if _rng.randf() < 0.5 else "hit_armor_1"
		play(hk, (-4.5 if heavy else -6.8) + att, _rng.randf_range(0.90, 1.12), 0.09, "hit_armor")

func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()

func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	_apply_volumes()

func _apply_volumes() -> void:
	var sfx_db := -80.0 if (muted or sfx_volume <= 0.01) else linear_to_db(sfx_volume)
	if is_instance_valid(ambient):
		if muted or sfx_volume <= 0.01:
			ambient.volume_db = -80.0
		else:
			var base_amb := lerpf(-20.0, -24.0, _rain_amount) if underground else lerpf(-25.5, -30.5, _rain_amount)
			ambient.volume_db = base_amb - _smooth_heat * (3.0 if underground else 3.5) + sfx_db
	if is_instance_valid(ambient_rain):
		if muted or sfx_volume <= 0.01 or _rain_amount <= 0.02:
			ambient_rain.volume_db = -80.0
		else:
			ambient_rain.volume_db = lerpf(-42.0, -21.5, _rain_amount) + sfx_db
	if is_instance_valid(ambient_combat):
		if muted or sfx_volume <= 0.01 or _smooth_heat <= 0.04:
			ambient_combat.volume_db = -80.0
		else:
			ambient_combat.volume_db = lerpf(-32.0, -10.5, pow(_smooth_heat, 0.85)) + sfx_db
	if is_instance_valid(ambient_rhythm):
		if muted or has_battle_music or music_volume <= 0.01 or _smooth_heat <= 0.38:
			ambient_rhythm.volume_db = -80.0
		else:
			ambient_rhythm.volume_db = lerpf(-30.0, -13.0, clampf((_smooth_heat - 0.38) / 0.62, 0.0, 1.0)) + linear_to_db(music_volume)

func set_muted(is_muted: bool) -> void:
	muted = is_muted
	_apply_volumes()
	if muted:
		for p in players:
			p.stop()
		if is_instance_valid(voice_player):
			voice_player.stop()

func toggle_mute() -> bool:
	set_muted(not muted)
	return muted

# The match is over: silence wind and leftovers before the outcome screen.
# Processing is disabled right after this, so nothing can fade them later.
func silence() -> void:
	for p in players:
		p.stop()
	if is_instance_valid(voice_player):
		voice_player.stop()
	if is_instance_valid(ambient):
		ambient.stop()
	if is_instance_valid(ambient_rain):
		ambient_rain.stop()
	if is_instance_valid(ambient_combat):
		ambient_combat.stop()
	if is_instance_valid(ambient_rhythm):
		ambient_rhythm.stop()

func _exit_tree() -> void:
	# A playing stream keeps its playback alive past the scene teardown and is
	# reported as a leaked ObjectDB instance; release both explicitly on exit.
	silence()
	if is_instance_valid(ambient):
		ambient.stream = null
	if is_instance_valid(ambient_rain):
		ambient_rain.stream = null
	if is_instance_valid(ambient_combat):
		ambient_combat.stream = null
	if is_instance_valid(ambient_rhythm):
		ambient_rhythm.stream = null
	for p in players:
		p.stream = null
	if is_instance_valid(voice_player):
		voice_player.stream = null
		voice_player = null
	players.clear()
	streams.clear()
	voice_streams.clear()
	ambient = null
	ambient_rain = null
	ambient_combat = null
	ambient_rhythm = null

func play(name_: String, vol_db: float = -5.0, pitch: float = 1.0, min_gap: float = 0.045, cooldown_key: String = "") -> void:
	if muted or sfx_volume <= 0.01:
		return
	if not streams.has(name_):
		_ensure_proc_stream(name_)
	if not streams.has(name_):
		return
	var cd_key := name_ if cooldown_key.is_empty() else cooldown_key
	var now := Time.get_ticks_msec() * 0.001
	if now < float(cooldowns.get(cd_key, 0.0)):
		return
	cooldowns[cd_key] = now + min_gap
	var p := players[_next_player]
	_next_player = (_next_player + 1) % POOL
	p.stream = streams[name_]
	p.volume_db = vol_db + linear_to_db(sfx_volume)
	var jitter := 1.0 if name_ in ["victory", "defeat", "scream_wilhelm"] else _rng.randf_range(0.94, 1.06)
	p.pitch_scale = clampf(pitch * jitter, 0.5, 2.0)
	p.play()

func play_weapon(weapon: String, world_pos: Vector3 = Vector3.ZERO) -> void:
	if weapon not in ["repair", "capture"]:
		notify_combat()
	var att := atten_for(world_pos)
	match weapon:
		"shell":
			var sk := "shell_2" if _rng.randf() < 0.5 else "shell_1"
			play(sk, -3.5 + att, 1.0, 0.09, "shell")
		"beam":
			play("beam", -4.5 + att, 1.0, 0.09, "beam")
		"flame":
			play("flame", -5.0 + att, 1.0, 0.14, "flame")
		"pulse":
			play("pulse", -2.5 + att, 1.0, 0.075, "pulse")
		"blade":
			play("blade", -5.0 + att, 1.0, 0.085, "blade")
		"repair", "capture":
			play("repair", -11.0 + att, 1.0, 0.22, "repair")
		_:
			var rk: String = ["rifle_1", "rifle_2", "rifle_3"][_rng.randi_range(0, 2)]
			play(rk, -5.5 + att, 1.0, 0.065, "rifle")

func play_burst(heavy: bool, world_pos: Vector3 = Vector3.ZERO) -> void:
	notify_combat(0.55 if heavy else 0.32)
	var att := atten_for(world_pos)
	if heavy:
		var hk := "burst_heavy_2" if _rng.randf() < 0.5 else "burst_heavy_1"
		play(hk, -4.5 + att, 1.0, 0.12, "burst_heavy")
		play("shock", -5.0 + att, 1.0, 0.11, "shock")
	else:
		var bk := "burst_small_2" if _rng.randf() < 0.5 else "burst_small_1"
		play(bk, -2.5 + att, 1.0, 0.085, "burst_small")
		play("shock", -10.0 + att, 1.14, 0.10, "shock")

func play_water_splash(heavy: bool, world_pos: Vector3 = Vector3.ZERO) -> void:
	notify_combat(0.18 if heavy else 0.08)
	var wk := "water_splash_2" if (heavy or _rng.randf() < 0.5) else "water_splash_1"
	play(wk, (-2.5 if heavy else -5.5) + atten_for(world_pos), 0.90 if heavy else 1.04, 0.14, "water_splash")

func play_unit_voice(category: String, faction: int = 0) -> void:
	if muted or sfx_volume <= 0.01 or not is_instance_valid(voice_player) or voice_streams.is_empty():
		return
	var now := Time.get_ticks_msec() * 0.001
	if now < float(cooldowns.get("voice_alert", 0.0)):
		return
	if voice_player.playing and category != "poke":
		return
	if category != "poke" and now < float(cooldowns.get("voice_unit", 0.0)):
		return
	if category in ["select", "ready"] and _rng.randf() > 0.35:
		return
	var pool: Array[String] = []
	if faction == 0:
		match category:
			"select": pool = ["syn_sel_1", "syn_sel_2", "syn_sel_3"]
			"move": pool = ["syn_move_1", "syn_move_2", "syn_move_3"]
			"attack": pool = ["syn_atk_1", "syn_atk_2"]
			"ready": pool = ["syn_ready"]
			"poke": pool = ["syn_poke_1", "syn_poke_2"]
	elif faction == 2:
		match category:
			"select": pool = ["rkn_sel_1", "rkn_sel_2"]
			"move": pool = ["rkn_move_1", "rkn_move_2"]
			"attack": pool = ["rkn_atk_1", "rkn_atk_2"]
			"ready": pool = ["rkn_ready"]
			"poke": pool = ["rkn_poke_1", "rkn_poke_2"]
	else:
		match category:
			"select": pool = ["ord_sel_1", "ord_sel_2"]
			"move": pool = ["ord_move_1", "ord_move_2"]
			"attack": pool = ["ord_atk_1", "ord_atk_2"]
			"ready": pool = ["ord_ready"]
			"poke": pool = ["ord_poke_1", "ord_poke_2"]
	var avail: Array[String] = []
	for k: String in pool:
		if voice_streams.has(k):
			avail.append(k)
	if avail.is_empty():
		return
	var pick := avail[_rng.randi_range(0, avail.size() - 1)]
	var cd := 4.5 if category == "poke" else (16.0 if category in ["select", "ready"] else 11.0)
	cooldowns["voice_unit"] = now + cd
	voice_player.stream = voice_streams[pick]
	voice_player.volume_db = (-7.0 if category == "poke" else -8.5) + linear_to_db(sfx_volume)
	voice_player.pitch_scale = 1.0
	voice_player.play()

func play_alert_voice(key: String) -> void:
	if muted or sfx_volume <= 0.01 or not is_instance_valid(voice_player) or voice_streams.is_empty():
		return
	var full_key := key if voice_streams.has(key) else ("alert_" + key)
	if not voice_streams.has(full_key):
		return
	if voice_player.playing:
		return
	var now := Time.get_ticks_msec() * 0.001
	var key_cd := "voice_alert_" + full_key
	if now < float(cooldowns.get("voice_alert", 0.0)) or now < float(cooldowns.get(key_cd, 0.0)):
		return
	cooldowns["voice_alert"] = now + 14.0
	cooldowns[key_cd] = now + 28.0
	cooldowns["voice_unit"] = maxf(float(cooldowns.get("voice_unit", 0.0)), now + 6.0)
	voice_player.stream = voice_streams[full_key]
	voice_player.volume_db = -8.0 + linear_to_db(sfx_volume)
	voice_player.pitch_scale = 1.0
	voice_player.play()

static func audio_asset_paths() -> Array[String]:
	var out: Array[String] = []
	for vk: String in VOICE_KEYS:
		var vp := "res://assets/audio/voices/%s.ogg" % vk
		if ResourceLoader.exists(vp):
			out.append(vp)
	for sfx_key: String in SFX_KEYS:
		var sp := "res://assets/audio/sfx_%s.wav" % sfx_key
		if ResourceLoader.exists(sp):
			out.append(sp)
	for amb_key: String in AMB_KEYS:
		var ap := "res://assets/audio/amb_%s.ogg" % amb_key
		if ResourceLoader.exists(ap):
			out.append(ap)
	for sk: Array in BOSS_SFX_SPECS:
		var bp := str(sk[1])
		if ResourceLoader.exists(bp):
			out.append(bp)
	return out


func _build_streams() -> void:
	voice_streams.clear()
	for vk: String in VOICE_KEYS:
		var vp := "res://assets/audio/voices/%s.ogg" % vk
		if ResourceLoader.exists(vp):
			var st := load(vp) as AudioStream
			if st != null:
				voice_streams[vk] = st
	# Real CC0 acoustic combat, impact, water, UI, vocal & event SFX (22050 Hz mono WAV)
	for sfx_key: String in SFX_KEYS:
		var sfx_path := "res://assets/audio/sfx_%s.wav" % sfx_key
		if ResourceLoader.exists(sfx_path):
			var loaded_sfx := load(sfx_path) as AudioStream
			if loaded_sfx != null:
				streams[sfx_key] = loaded_sfx
	for alias_pair: Array in [
		["rifle", "rifle_1"],
		["shell", "shell_1"],
		["burst_small", "burst_small_1"],
		["burst_heavy", "burst_heavy_1"],
		["hit_armor", "hit_armor_1"],
		["explosion", "burst_small_1"],
		["water_splash", "water_splash_1"],
	]:
		var dst_k := str(alias_pair[0])
		var src_k := str(alias_pair[1])
		if streams.has(src_k):
			streams[dst_k] = streams[src_k]
	# Mastered Ogg Vorbis ambient loops (seamless loop; synchronous procedural fallback if missing)
	for amb_key: String in AMB_KEYS:
		var amb_path := "res://assets/audio/amb_%s.ogg" % amb_key
		if ResourceLoader.exists(amb_path):
			var amb_st := load(amb_path) as AudioStream
			if amb_st != null:
				if amb_st is AudioStreamOggVorbis:
					(amb_st as AudioStreamOggVorbis).loop = true
				streams[amb_key] = amb_st
	if not streams.has("wind"):
		streams["wind"] = _make_soft_wind(6.4)
	if not streams.has("rain"):
		streams["rain"] = _make_soft_rain(7.2)
	# Underground subway drone bed fallback (seamless 4.8s loop)
	if not streams.has("metro_bed"):
		var metro_bed := _make_wav(4.8, func(t: float, d: float, st: Array) -> float:
			var n := _rng.randf_range(-1.0, 1.0)
			var s0 := lerpf(float(st[0]), n, 0.04)
			var s1 := lerpf(float(st[1]), s0, 0.04)
			st[0] = s0
			st[1] = s1
			var vent := sin(TAU * 50.0 * t) * 0.14 + sin(TAU * 100.0 * t) * 0.06
			var swell := 0.72 + 0.28 * sin(TAU * t / d)
			return clampf((s1 * 2.4 + vent) * swell, -1.0, 1.0)
		)
		metro_bed.loop_mode = AudioStreamWAV.LOOP_FORWARD
		metro_bed.loop_end = int(4.8 * RATE)
		streams["metro_bed"] = metro_bed
	# Adaptive combat tension bed fallback (~96 BPM tactical pulse + sub drone, seamless 4.8s loop)
	if not streams.has("combat_bed"):
		var combat_bed := _make_wav(4.8, func(t: float, d: float, st: Array) -> float:
			var n := _rng.randf_range(-1.0, 1.0)
			var s0 := lerpf(float(st[0]), n, 0.06)
			st[0] = s0
			var beat_t := fmod(t, 0.6) / 0.6
			var pulse := exp(-beat_t * 6.5) * sin(TAU * lerpf(78.0, 38.0, beat_t) * beat_t * 0.6) * 0.58
			var drone := (sin(TAU * 55.0 * t) * 0.22 + sin(TAU * 82.4 * t) * 0.12) * (0.75 + 0.25 * sin(TAU * t / d))
			return clampf(pulse + drone + s0 * 0.32, -1.0, 1.0)
		)
		combat_bed.loop_mode = AudioStreamWAV.LOOP_FORWARD
		combat_bed.loop_end = int(4.8 * RATE)
		streams["combat_bed"] = combat_bed
	# Driving industrial battle bass & snare pulse fallback synced to the 0.6s beat grid
	if not streams.has("battle_rhythm"):
		var battle_rhythm := _make_wav(4.8, func(t: float, _d: float, st: Array) -> float:
			var bar_step := int(floor(t / 0.15))
			var step_t := fmod(t, 0.15)
			var sub_u := step_t / 0.15
			var notes := [55.0, 55.0, 65.41, 55.0, 73.42, 65.41, 55.0, 82.41]
			var bf := float(notes[bar_step % notes.size()])
			var ph := float(st[0]) + TAU * bf / RATE
			st[0] = ph
			var saw := (sin(ph) * 0.55 + sin(ph * 2.0) * 0.30 + sin(ph * 3.0) * 0.18) * exp(-sub_u * 2.8)
			var snare := 0.0
			if bar_step % 4 == 2:
				snare = _rng.randf_range(-1.0, 1.0) * exp(-sub_u * 7.5) * 0.42
			elif bar_step % 2 == 1:
				snare = _rng.randf_range(-1.0, 1.0) * exp(-sub_u * 14.0) * 0.18
			return clampf(saw * 0.62 + snare, -1.0, 1.0)
		)
		battle_rhythm.loop_mode = AudioStreamWAV.LOOP_FORWARD
		battle_rhythm.loop_end = int(4.8 * RATE)
		streams["battle_rhythm"] = battle_rhythm
	# SoundCraft DSP-mastered signature boss & EMP SFX
	for sk: Array in BOSS_SFX_SPECS:
		var sname := str(sk[0])
		var spath := str(sk[1])
		var sfreq := float(sk[2])
		if ResourceLoader.exists(spath):
			var loaded_st := load(spath) as AudioStream
			if loaded_st != null:
				streams[sname] = loaded_st
				continue
		streams[sname] = _make_wav(0.55, func(t: float, d: float, _st: Array) -> float:
			return sin(TAU * sfreq * t) * exp(-(t / d) * 4.5) * 0.7
		)
	_ensure_proc_stream("honk")
	_ensure_proc_stream("siren_far")
	_ensure_proc_stream("robot_death_1")
	_ensure_proc_stream("robot_death_2")


func _finish_proc_wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = PROC_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _ensure_proc_stream(name_: String) -> void:
	if streams.has(name_):
		return
	var inv_rate := 1.0 / float(PROC_RATE)
	match name_:
		"honk":
			var n := int(0.38 * PROC_RATE)
			var data := PackedByteArray()
			data.resize(n * 2)
			for i in n:
				var t := float(i) * inv_rate
				var v := 0.0
				if t < 0.14 or t > 0.17:
					var lt := t if t < 0.14 else (t - 0.17)
					var f := 335.0 if t < 0.14 else 285.0
					var env := sin(minf(1.0, lt / 0.014) * PI * 0.5) * exp(-lt * 13.0)
					var nasal := sin(TAU * f * lt) * 0.45 + sin(TAU * f * 2.0 * lt) * 0.30 + sin(TAU * f * 3.0 * lt) * 0.16
					v = clampf(nasal * env, -1.0, 1.0)
				var s := clampi(int(roundf(v * 32767.0)), -32768, 32767)
				data[i * 2] = s & 0xFF
				data[i * 2 + 1] = (s >> 8) & 0xFF
			streams[name_] = _finish_proc_wav(data)
		"bird_1":
			var n := int(0.45 * PROC_RATE)
			var data := PackedByteArray()
			data.resize(n * 2)
			for i in n:
				var t := float(i) * inv_rate
				var v := 0.0
				if t < 0.14 or (t > 0.21 and t < 0.38):
					var lt := t if t < 0.14 else (t - 0.21)
					var dur := 0.14 if t < 0.14 else 0.17
					var u := lt / dur
					var f := lerpf(2400.0, 3250.0, u) if t < 0.14 else lerpf(3100.0, 2600.0, u)
					v = sin(TAU * f * lt) * sin(u * PI) * 0.28
				var s := clampi(int(roundf(v * 32767.0)), -32768, 32767)
				data[i * 2] = s & 0xFF
				data[i * 2 + 1] = (s >> 8) & 0xFF
			streams[name_] = _finish_proc_wav(data)
		"bird_2":
			var n := int(0.55 * PROC_RATE)
			var data := PackedByteArray()
			data.resize(n * 2)
			for i in n:
				var t := float(i) * inv_rate
				var seg := int(floor(t / 0.18))
				var v := 0.0
				if seg <= 2:
					var lt := fmod(t, 0.18)
					var u := lt / 0.14
					if u <= 1.0:
						var f := (2150.0 + float(seg) * 320.0) + 420.0 * sin(u * PI)
						v = sin(TAU * f * lt) * sin(u * PI) * 0.26
				var s := clampi(int(roundf(v * 32767.0)), -32768, 32767)
				data[i * 2] = s & 0xFF
				data[i * 2 + 1] = (s >> 8) & 0xFF
			streams[name_] = _finish_proc_wav(data)
		"cricket":
			var n := int(0.65 * PROC_RATE)
			var data := PackedByteArray()
			data.resize(n * 2)
			for i in n:
				var t := float(i) * inv_rate
				var pulse_i := int(floor(t / 0.11))
				var v := 0.0
				if pulse_i <= 4:
					var lt := fmod(t, 0.11)
					if lt <= 0.065:
						var u := lt / 0.065
						v = sin(TAU * 4250.0 * lt) * sin(u * PI) * (0.65 + 0.35 * sin(TAU * 90.0 * lt)) * 0.20
				var s := clampi(int(roundf(v * 32767.0)), -32768, 32767)
				data[i * 2] = s & 0xFF
				data[i * 2 + 1] = (s >> 8) & 0xFF
			streams[name_] = _finish_proc_wav(data)
		"distant_city":
			var dur := 1.4
			var n := int(dur * PROC_RATE)
			var data := PackedByteArray()
			data.resize(n * 2)
			var lp := 0.0
			for i in n:
				var t := float(i) * inv_rate
				var u := t / dur
				lp = lerpf(lp, _rng.randf_range(-1.0, 1.0), 0.05)
				var body := lp * 1.6 + sin(TAU * 62.0 * t) * 0.15 + sin(TAU * 93.0 * t) * 0.09
				var v := clampf(body * sin(u * PI) * 0.42, -1.0, 1.0)
				var s := clampi(int(roundf(v * 32767.0)), -32768, 32767)
				data[i * 2] = s & 0xFF
				data[i * 2 + 1] = (s >> 8) & 0xFF
			streams[name_] = _finish_proc_wav(data)
		"siren_far":
			var dur := 2.0
			var n := int(dur * PROC_RATE)
			var data := PackedByteArray()
			data.resize(n * 2)
			var ph := 0.0
			for i in n:
				var t := float(i) * inv_rate
				var u := t / dur
				var f := lerpf(340.0, 560.0, sin(u * PI))
				ph += TAU * f * inv_rate
				var v := clampf((sin(ph) * 0.52 + sin(ph * 2.0) * 0.15) * sin(u * PI) * 0.35, -1.0, 1.0)
				var s := clampi(int(roundf(v * 32767.0)), -32768, 32767)
				data[i * 2] = s & 0xFF
				data[i * 2 + 1] = (s >> 8) & 0xFF
			streams[name_] = _finish_proc_wav(data)
		"robot_death_1":
			var dur := 0.44
			var n := int(dur * PROC_RATE)
			var data := PackedByteArray()
			data.resize(n * 2)
			var ph := 0.0
			var ph2 := 0.0
			for i in n:
				var t := float(i) * inv_rate
				var u := t / dur
				var f := lerpf(740.0, 115.0, pow(u, 0.72))
				ph += TAU * f * inv_rate
				ph2 += TAU * (f * 1.47) * inv_rate
				var servo := (sin(ph) * 0.42 + sin(ph2) * 0.24) * exp(-u * 3.1)
				var buzz := (1.0 if sin(ph * 0.5) >= 0.0 else -1.0) * 0.14 * exp(-u * 5.2)
				var crackle := _rng.randf_range(-1.0, 1.0) * (0.48 * exp(-u * 14.0) + (0.28 if _rng.randf() < 0.07 else 0.0) * (1.0 - u))
				var v := clampf((servo + buzz + crackle) * 0.78, -1.0, 1.0)
				var s := clampi(int(roundf(v * 32767.0)), -32768, 32767)
				data[i * 2] = s & 0xFF
				data[i * 2 + 1] = (s >> 8) & 0xFF
			streams[name_] = _finish_proc_wav(data)
		"robot_death_2":
			var dur := 0.40
			var n := int(dur * PROC_RATE)
			var data := PackedByteArray()
			data.resize(n * 2)
			var ph := 0.0
			var ph_m := 0.0
			for i in n:
				var t := float(i) * inv_rate
				var u := t / dur
				var f := lerpf(520.0, 88.0, pow(u, 0.65))
				ph += TAU * f * inv_rate
				ph_m += TAU * 92.0 * inv_rate
				var ring_sig := sin(ph) * (0.55 + 0.45 * sin(ph_m)) * exp(-u * 3.4)
				var zap := _rng.randf_range(-1.0, 1.0) * exp(-u * 9.5) * 0.45
				var clang := sin(TAU * 1180.0 * t) * exp(-u * 18.0) * 0.28
				var v := clampf((ring_sig * 0.65 + zap + clang) * 0.80, -1.0, 1.0)
				var s := clampi(int(roundf(v * 32767.0)), -32768, 32767)
				data[i * 2] = s & 0xFF
				data[i * 2 + 1] = (s >> 8) & 0xFF
			streams[name_] = _finish_proc_wav(data)
		"kremlin_chimes":
			var n := int(3.8 * PROC_RATE)
			var data := PackedByteArray()
			data.resize(n * 2)
			var strikes := [[0.0, 392.0, 0.55], [0.58, 329.6, 0.52], [1.16, 349.2, 0.52], [1.74, 261.6, 0.58], [2.42, 130.8, 0.85]]
			for i in n:
				var t := float(i) * inv_rate
				var out := 0.0
				for st_row: Array in strikes:
					var t0 := float(st_row[0])
					if t < t0:
						continue
					var lt := t - t0
					var f := float(st_row[1])
					var att := minf(1.0, lt / 0.012)
					var dec := exp(-lt * (1.55 if f < 180.0 else 2.65))
					var bell := sin(TAU * f * lt) * 0.52 + sin(TAU * f * 2.0 * lt) * 0.28 + sin(TAU * f * 2.4 * lt) * 0.14 + sin(TAU * f * 3.0 * lt) * 0.08
					out += bell * att * dec * float(st_row[2])
				var v := clampf(out * 0.72, -1.0, 1.0)
				var s := clampi(int(roundf(v * 32767.0)), -32768, 32767)
				data[i * 2] = s & 0xFF
				data[i * 2 + 1] = (s >> 8) & 0xFF
			streams[name_] = _finish_proc_wav(data)
		"ghost_train":
			var dur := 3.2
			var n := int(dur * PROC_RATE)
			var data := PackedByteArray()
			data.resize(n * 2)
			var seed_i := 1337
			for i in n:
				var t := float(i) * inv_rate
				var env := sin(clampf(t / dur, 0.0, 1.0) * PI)
				var rumble := sin(TAU * 46.0 * t + sin(TAU * 3.5 * t) * 0.4) * 0.36 + sin(TAU * 71.0 * t) * 0.22
				var wh := fmod(t, 0.36)
				var clack := (exp(-wh * 34.0) + exp(-maxf(0.0, wh - 0.08) * 38.0) * (1.0 if wh >= 0.08 else 0.0)) * 0.28 * sin(TAU * 290.0 * wh)
				seed_i = int((seed_i * 1103515245 + 12345) & 0x7fffffff)
				var nz := (float(seed_i) / 1073741824.0) - 1.0
				var spark := nz * 0.22 if (fmod(t * 7.3, 1.0) < 0.09) else nz * 0.06
				var v := clampf((rumble + clack + spark) * env * 0.85, -1.0, 1.0)
				var s := clampi(int(roundf(v * 32767.0)), -32768, 32767)
				data[i * 2] = s & 0xFF
				data[i * 2 + 1] = (s >> 8) & 0xFF
			streams[name_] = _finish_proc_wav(data)

func _make_soft_wind(duration: float) -> AudioStreamWAV:
	var samples := int(duration * RATE)
	var xfade := int(0.50 * RATE)
	var raw := PackedFloat32Array()
	raw.resize(samples + xfade)
	var lp1 := 0.0
	var lp2 := 0.0
	for _w in 500:
		var nw := _rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, nw, 0.022)
		lp2 = lerpf(lp2, lp1, 0.048)
	for i in samples + xfade:
		var t := float(i) / float(RATE)
		var n := _rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, n, 0.022)
		lp2 = lerpf(lp2, lp1, 0.048)
		var gust := 0.65 + 0.25 * sin(TAU * t / duration) + 0.10 * sin(TAU * 2.0 * t / duration + 1.1)
		var air := 0.5 + 0.5 * sin(TAU * 2.0 * t / duration)
		var hum := sin(TAU * 55.0 * t) * 0.035
		raw[i] = clampf((lp2 * 1.15 + (lp1 - lp2) * 0.18 * air) * gust + hum, -1.0, 1.0)
	return _encode_loop_wav(raw, samples, xfade)


func _make_soft_rain(duration: float) -> AudioStreamWAV:
	var samples := int(duration * RATE)
	var xfade := int(0.45 * RATE)
	var raw := PackedFloat32Array()
	raw.resize(samples + xfade)
	var lp1 := 0.0
	var lp2 := 0.0
	for _w in 500:
		var nw := _rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, nw, 0.085)
		lp2 = lerpf(lp2, lp1, 0.065)
	for i in samples + xfade:
		var n := _rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, n, 0.085)
		lp2 = lerpf(lp2, lp1, 0.065)
		raw[i] = clampf(lp2 * 1.15 + (lp1 - lp2) * 0.26, -1.0, 1.0)
	return _encode_loop_wav(raw, samples, xfade)


func _encode_loop_wav(raw: PackedFloat32Array, samples: int, xfade: int) -> AudioStreamWAV:
	for i in xfade:
		var alpha := float(i) / float(xfade)
		var w_head := sin(alpha * PI * 0.5)
		var w_tail := cos(alpha * PI * 0.5)
		raw[i] = clampf(raw[i] * w_head + raw[samples + i] * w_tail, -1.0, 1.0)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var s := clampi(int(roundf(raw[i] * 32767.0)), -32768, 32767)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = samples
	return wav


func _make_wav(duration: float, synth: Callable) -> AudioStreamWAV:
	var samples := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var state := [0.0, 0.0]
	for i in samples:
		var t := float(i) / float(RATE)
		var v: float = clampf(float(synth.call(t, duration, state)), -1.0, 1.0)
		var s := clampi(int(roundf(v * 32767.0)), -32768, 32767)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
