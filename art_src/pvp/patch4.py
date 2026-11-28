import sys
sys.path.insert(0, r'C:\Users\Simfony\Desktop\ms\art_src\pvp')
from patch1_lib import load, save, apply, D

# ------------------------------------------------------------ match_menu.gd
s, c = load(D + 'match_menu.gd')

def rep(o, n, cnt=1):
    global s
    assert o in s, o[:100]
    s = s.replace(o, n, cnt)

rep('signal music_toggled()\n', '''signal music_toggled()
signal pvp_quick_requested(faction: int)
signal pvp_create_requested(faction: int)
signal pvp_join_requested(code: String, faction: int)
signal pvp_cancel_requested()
''')
rep('var selected_survival := false\n', '''var selected_survival := false
var selected_pvp := false
var pvp_faction := 0
var pvp_state := "idle"
var pvp_code := ""
var pvp_join_code := ""
var pvp_message := ""
''')

a = s.index('\tlabel(content,"РЕЖИМ И СЛОЖНОСТЬ ПРОТИВНИКА"')
b = s.index('\tvar st := StatsStore.load_stats()')
new_block = '''\tlabel(content,"РЕЖИМ И СЛОЖНОСТЬ ПРОТИВНИКА" if not selected_pvp else "РЕЖИМ · ОНЛАЙН 1×1",Vector2(70,356),490,20,13,MINT,"mono")
	var mode_names := ["Схватка","Выживание","PvP 1×1"]
	for m in 3:
		var m_on: bool = (m == 0 and not selected_survival and not selected_pvp) or (m == 1 and selected_survival) or (m == 2 and selected_pvp)
		var m_acc: Color = COPPER if m_on else Color("#4a5c58")
		var mbtn := choice("Mode_%d" % m, Vector2(70 + m * 156, 380), 148, 32, m_acc, _select_mode.bind(m))
		var mlbl := label(mbtn, mode_names[m], Vector2(0, 0), 148, 30, 14, PAPER if m_on else MUTED, "headline")
		mlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if selected_pvp:
		_build_pvp_panel()
	else:
		for d in 3:
			var accent: Color = MINT if d == selected_difficulty else Color("#4a5c58")
			var dbtn := choice("Diff_%d" % d,Vector2(70+d*156,418),148,34,accent,_select_difficulty.bind(d))
			var lbl := label(dbtn,DIFFICULTIES[d],Vector2(0,0),148,32,15,PAPER if d == selected_difficulty else MUTED,"headline")
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			diff_buttons.append(dbtn)
		label(content,"ВЫБЕРИТЕ ПОКОЛЕНИЕ ДЛЯ НАЧАЛА МАТЧА",Vector2(70,460),490,20,13,COPPER,"mono")
		var descriptions := ["Влетают на самокатах, стримят бой и кидают дроны","Платили ипотеку 30 лет — не отдадут ни метра"]
		for i in 2:
			var accent: Color = MINT if i == 0 else COPPER
			var btn := choice("SyndicateStart" if i == 0 else "OrderStart",Vector2(70,486+i*78),460,69,accent,func(): start_requested.emit(i, selected_difficulty, selected_survival))
			btn.tooltip_text = "Начать матч за фракцию «%s»" % SIDES[i]
			label(btn,SIDES[i],Vector2(18,5),390,32,23,PAPER,"headline")
			label(btn,descriptions[i],Vector2(19,37),390,24,14,MUTED,"body")
			label(btn,"›",Vector2(424,10),26,47,36,accent,"headline")
			faction_buttons.append(btn)
'''
s = s[:a] + new_block + s[b:]

rep('''func _select_mode(surv: bool) -> void:
	selected_survival = surv
	show_start()
''', '''func _select_mode(m: int) -> void:
	if selected_pvp and m != 2 and pvp_state != "idle":
		pvp_cancel_requested.emit()
		pvp_state = "idle"
	selected_survival = m == 1
	selected_pvp = m == 2
	show_start()

func _build_pvp_panel() -> void:
	if pvp_state == "idle":
		label(content,"ВАША ФРАКЦИЯ",Vector2(70,422),300,20,13,COPPER,"mono")
		for i in 2:
			var on: bool = pvp_faction == i
			var accent: Color = MINT if i == 0 else COPPER
			var fb := choice("PvpFaction_%d" % i,Vector2(70+i*234,444),226,38,accent if on else Color("#4a5c58"),func(): _pvp_pick(i))
			var fl := label(fb,SIDES[i],Vector2(0,0),226,36,15,PAPER if on else MUTED,"headline")
			fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var quick := choice("PvpQuick",Vector2(70,496),460,56,MINT,func(): _pvp_go("quick"))
		label(quick,"Найти соперника",Vector2(18,3),380,32,23,PAPER,"headline")
		label(quick,"Быстрый бой 1×1 с первым свободным игроком",Vector2(19,34),400,20,13,MUTED,"body")
		label(quick,"›",Vector2(424,6),26,44,34,MINT,"headline")
		var create := choice("PvpCreate",Vector2(70,562),226,44,COPPER,func(): _pvp_go("create"))
		label(create,"Создать комнату",Vector2(14,2),200,40,17,PAPER,"headline")
		var le := LineEdit.new()
		le.name = "PvpCodeInput"
		le.position = Vector2(308,562)
		le.size = Vector2(118,44)
		le.max_length = 4
		le.placeholder_text = "КОД"
		le.text = pvp_join_code
		le.alignment = HORIZONTAL_ALIGNMENT_CENTER
		le.add_theme_font_override("font",fonts["mono"])
		le.add_theme_font_size_override("font_size",22)
		le.text_changed.connect(func(t: String) -> void: pvp_join_code = t.strip_edges().to_upper())
		le.text_submitted.connect(func(_t: String) -> void: _pvp_go("join"))
		content.add_child(le)
		var join := choice("PvpJoin",Vector2(432,562),98,44,MINT,func(): _pvp_go("join"))
		label(join,"Войти",Vector2(0,2),98,40,17,PAPER,"headline").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label(content,"Друг создаёт комнату и присылает 4-значный код · «Войти» подключает по коду",Vector2(70,612),470,32,12,MUTED,"body")
		if not pvp_message.is_empty():
			label(content,pvp_message,Vector2(70,640),470,22,13,COPPER,"body")
	else:
		var card := Panel.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.position = Vector2(70,430)
		card.size = Vector2(460,190)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#121c1ff0")
		style.border_width_left = 4
		style.border_color = MINT
		card.add_theme_stylebox_override("panel", style)
		content.add_child(card)
		if pvp_state == "waiting_room" and not pvp_code.is_empty():
			label(card,"КОД КОМНАТЫ — ПЕРЕДАЙТЕ ДРУГУ",Vector2(22,14),420,22,13,MINT,"mono")
			label(card,pvp_code,Vector2(22,38),300,70,62,PAPER,"headline")
			var copy := choice("PvpCopy",Vector2(70+310,430+52),130,40,COPPER,func(): _pvp_copy())
			label(copy,"Копировать",Vector2(0,2),130,36,15,PAPER,"headline").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label(card,"Ждём игрока по коду…",Vector2(22,114),420,24,16,MUTED,"body")
		else:
			label(card,"ПОИСК СОПЕРНИКА",Vector2(22,14),420,22,13,MINT,"mono")
			label(card,"Ищем соперника…" if pvp_state != "connecting" else "Подключаемся к серверу…",Vector2(22,46),420,44,28,PAPER,"headline")
			label(card,"Фракция: %s" % SIDES[pvp_faction],Vector2(22,98),420,24,15,MUTED,"body")
		var cancel := choice("PvpCancel",Vector2(70,430+190-48),180,38,COPPER,func(): _pvp_cancel())
		label(cancel,"Отмена",Vector2(0,1),180,36,16,PAPER,"headline").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _pvp_pick(i: int) -> void:
	pvp_faction = i
	show_start()

func _pvp_go(kind: String) -> void:
	pvp_message = ""
	if kind == "join":
		var code := pvp_join_code.strip_edges().to_upper()
		if code.length() != 4:
			pvp_message = "Введите 4-значный код комнаты"
			show_start()
			return
		pvp_state = "connecting"
		show_start()
		pvp_join_requested.emit(code, pvp_faction)
		return
	pvp_state = "connecting"
	show_start()
	if kind == "quick":
		pvp_quick_requested.emit(pvp_faction)
	else:
		pvp_create_requested.emit(pvp_faction)

func _pvp_cancel() -> void:
	pvp_state = "idle"
	pvp_code = ""
	pvp_cancel_requested.emit()
	show_start()

func _pvp_copy() -> void:
	if not pvp_code.is_empty():
		DisplayServer.clipboard_set(pvp_code)

func set_pvp_waiting(mode: String, code: String) -> void:
	pvp_state = "waiting_room" if mode == "room" else "waiting_quick"
	pvp_code = code
	pvp_message = ""
	if visible and not loading_screen and not end_screen:
		show_start()

func set_pvp_error(msg: String) -> void:
	pvp_state = "idle"
	pvp_code = ""
	pvp_message = msg
	if visible and not loading_screen and not end_screen:
		show_start()

func reset_pvp() -> void:
	pvp_state = "idle"
	pvp_code = ""
	pvp_message = ""
''')
save(D + 'match_menu.gd', s, c)

# ------------------------------------------------------------ match_shell.gd
s, c = load(D + 'match_shell.gd')
rep('const StatsStore := preload("res://scripts/stats_store.gd")\n', 'const StatsStore := preload("res://scripts/stats_store.gd")\nconst PvpClient := preload("res://scripts/pvp_client.gd")\n')
rep('var survival_mode := false\n', 'var survival_mode := false\nvar pvp_client: Node\nvar pvp_active := false\nvar pvp_info: Dictionary = {}\n')
rep('\tmenu.music_toggled.connect(_toggle_music)\n', '''\tmenu.music_toggled.connect(_toggle_music)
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
''')
rep('func start_match(side: int, level: int = 1, survival: bool = false) -> void:\n\tif loading', '''func _pvp_name() -> String:
	return "Игрок %d" % (randi() % 900 + 100)

func start_pvp_match(info: Dictionary) -> void:
	if loading or not in_menu:
		return
	pvp_info = info
	pvp_active = true
	var team: int = int(info.get("team", 0))
	var my_f: int = int(info.f0) if team == 0 else int(info.f1)
	start_match(my_f, 1, false)

func start_match(side: int, level: int = 1, survival: bool = false) -> void:
	if not pvp_active:
		pvp_client.leave_room()
	if loading''')
rep('\tgame.survival_mode = survival_mode\n', '''\tgame.survival_mode = survival_mode
	if pvp_active:
		var t: int = int(pvp_info.get("team", 0))
		var opp_f: int = int(pvp_info.f1) if t == 0 else int(pvp_info.f0)
		game.pvp_mode = true
		game.pvp_is_host = t == 0
		game.local_team = t
		game.enemy_faction = opp_f
		game.pvp_client = pvp_client
		game.pvp_opponent_name = str(pvp_info.n1) if t == 0 else str(pvp_info.n0)
''')
rep('func _restart() -> void:\n\tstart_match(faction, difficulty, survival_mode)', 'func _restart() -> void:\n\tif pvp_active:\n\t\topen_menu()\n\t\treturn\n\tstart_match(faction, difficulty, survival_mode)')
rep('func open_menu() -> void:\n\tif loading:\n\t\treturn\n', 'func open_menu() -> void:\n\tif loading:\n\t\treturn\n\tpvp_active = false\n\tpvp_client.leave_room()\n\tmenu.reset_pvp()\n')
rep('func _on_match_ended(won: bool) -> void:\n\tin_menu = true\n', 'func _on_match_ended(won: bool) -> void:\n\tin_menu = true\n\tif pvp_active:\n\t\tpvp_client.leave_room()\n')
rep('"kills": int(game.combat.match_stats.get("kills_0", 0)),\n\t\t"losses": int(game.combat.match_stats.get("losses_0", 0)),', '"kills": int(game.combat.match_stats.get("kills_%d" % game.local_team, 0)),\n\t\t"losses": int(game.combat.match_stats.get("losses_%d" % game.local_team, 0)),')
save(D + 'match_shell.gd', s, c)
print('menu/shell ok')
