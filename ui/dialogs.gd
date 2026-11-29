extends RefCounted

const P := preload("res://ui/palette.gd")
const Rules := preload("res://core/match.gd")
const Store := preload("res://saves/storage.gd")
const Deck := preload("res://cards/deck.gd")
const Objectives := preload("res://missions/objectives.gd")
const Die := preload("res://ui/die_view.gd")
const Chart := preload("res://ui/chart.gd")

var app
var chosen: Array = []

func rect(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(x, y, w, h)

func pause() -> void:
	var w = app.widgets
	var sheet: Control = app.modal("Campanha pausada", Vector2(554, 389))
	w.button(sheet, rect(24, 94, 506, 49), "Retomar", app.close_overlay, "primary", 18)
	w.button(sheet, rect(24, 154, 506, 47), "Salvar partida", func():
		var saved := Store.save(app.game) == OK
		app.close_overlay()
		app.notify("Partida salva." if saved else "Não foi possível gravar a partida."))
	w.button(sheet, rect(24, 213, 248, 48), "Histórico do turno", func(): results(app.game))
	w.button(sheet, rect(282, 213, 248, 48), "Configurações", preferences)
	w.button(sheet, rect(24, 292, 506, 53), "Voltar ao menu principal", func():
		app.autosave()
		app.show_home())

func preferences() -> void:
	var w = app.widgets
	var original_map: Control = app.map
	var sheet: Control = app.modal("Configurações", Vector2(725, 602))
	var settings: Dictionary = app.settings
	var options := [
		["Modo da janela", ["Janela", "Tela cheia"], int(settings.fullscreen)],
		["Resolução em janela", ["1024 × 640", "1280 × 800", "1440 × 900", "1920 × 1200"], settings.resolution],
		["Qualidade gráfica", ["Padrão", "Detalhes altos"], settings.quality],
		["Efeitos visuais", ["Desativados", "Ativados"], int(settings.effects)],
		["Paleta e marcadores", ["Padrão", "Daltonismo / identificadores"], int(settings.accessible)],
		["Idioma", ["Português brasileiro"], 0],
	]
	var fields := []
	for i in options.size():
		var x := 24.0 + (i % 2) * 344
		var y := 88.0 + floori(i / 2.0) * 76
		w.label(sheet, rect(x, y, 322, 26), options[i][0], 16, P.GOLD)
		fields.append(w.choice(sheet, rect(x, y + 30, 330, 41), options[i][1], options[i][2]))
	var music_line: Label = w.label(sheet, rect(24, 321, 312, 27), "Música  %d%%" % roundi(settings.music * 100), 16)
	var sound_line: Label = w.label(sheet, rect(368, 321, 312, 27), "Efeitos sonoros  %d%%" % roundi(settings.sound * 100), 16)
	var text_line: Label = w.label(sheet, rect(24, 407, 312, 27), "Tamanho dos textos  %d%%" % roundi(settings.text * 100), 16)
	var time_line: Label = w.label(sheet, rect(368, 407, 312, 27), "Velocidade das animações  %.2f×" % settings.speed, 16)
	var music: HSlider = w.slider(sheet, rect(24, 352, 326, 30), 0, 100, settings.music * 100)
	var sound: HSlider = w.slider(sheet, rect(368, 352, 326, 30), 0, 100, settings.sound * 100)
	var text_size: HSlider = w.slider(sheet, rect(24, 438, 326, 30), 90, 120, settings.text * 100, 5)
	var speed: HSlider = w.slider(sheet, rect(368, 438, 326, 30), 0.5, 2, settings.speed, 0.25)
	music.value_changed.connect(func(value): music_line.text = "Música  %d%%" % roundi(value))
	sound.value_changed.connect(func(value): sound_line.text = "Efeitos sonoros  %d%%" % roundi(value))
	text_size.value_changed.connect(func(value): text_line.text = "Tamanho dos textos  %d%%" % roundi(value))
	speed.value_changed.connect(func(value): time_line.text = "Velocidade das animações  %.2f×" % value)
	w.line(sheet, Vector2(24, 497), 677)
	w.button(sheet, rect(24, 519, 202, 52), "Cancelar", app.close_overlay)
	w.button(sheet, rect(448, 519, 253, 52), "Aplicar configurações", func():
		var old_zoom: float = original_map.zoom
		var old_pan: Vector2 = original_map.pan
		settings.fullscreen = fields[0].selected == 1
		settings.resolution = fields[1].selected
		settings.quality = fields[2].selected
		settings.effects = fields[3].selected == 1
		settings.accessible = fields[4].selected == 1
		settings.music = music.value / 100.0
		settings.sound = sound.value / 100.0
		settings.text = text_size.value / 100.0
		settings.speed = speed.value
		app.store_settings()
		if app.view == "match":
			app.game.animation_speed = settings.speed
			app.autosave()
			app.show_match()
			app.map.set_zoom(old_zoom)
			app.map.pan = old_pan
			app.map.queue_redraw()
		else:
			app.show_home(), "primary")

func credits() -> void:
	var w = app.widgets
	var sheet: Control = app.modal("Créditos", Vector2(610, 307))
	w.paragraph(sheet, rect(24, 93, 560, 157),
		"Meridianos de Ferro é um jogo independente de estratégia por turnos. Cartografia, interface e áudio foram criados para este jogo.\n\nMotor Godot Engine · MIT\nTipografia Ubuntu Sans e DejaVu · licenças incluídas na distribuição.", 18)
	w.button(sheet, rect(415, 234, 166, 46), "Fechar", app.close_overlay)

func objective() -> void:
	var game = app.game
	if app.is_ai() or game.phase == Rules.Phase.FINISHED:
		return
	var w = app.widgets
	var sheet: Control = app.modal("Objetivo secreto", Vector2(615, 288))
	w.label(sheet, rect(25, 92, 551, 32), game.players[game.active].name, 14, app.faction(game.active), P.MONO)
	w.paragraph(sheet, rect(25, 139, 560, 77), Objectives.describe(game.players[game.active].mission, game), 23, P.TEXT)
	w.button(sheet, rect(424, 216, 161, 45), "Fechar", app.close_overlay)

func help(intro: bool) -> void:
	var w = app.widgets
	var title := "Seu primeiro turno" if intro else "Guia de campo"
	var sheet: Control = app.modal(title, Vector2(755, 547))
	var tips := [
		["Fortificação", "Clique em aliados para receber reservas. Use Shift + clique para investir todos os reforços num território."],
		["Ataque", "Selecione a origem e um inimigo destacado. Role de um a três dados. Empates favorecem a defesa. Ao vencer, transfira tropas para ocupar."],
		["Remanejamento", "Escolha uma origem e um aliado adjacente. Transfira uma vez por turno, mantendo um exército na origem."],
		["Cartas e objetivos", "Uma conquista dá direito a uma carta no fim do turno. Na fortificação, troque trios de símbolos iguais ou distintos. Abra Objetivo para ver sua missão."],
	]
	for i in tips.size():
		var y := 91 + i * 87
		w.label(sheet, rect(26, y, 703, 24), tips[i][0], 17, P.GOLD)
		w.paragraph(sheet, rect(26, y + 26, 697, 56), tips[i][1], 15)
	w.label(sheet, rect(26, 443, 703, 27), "F1 Ajuda   /   F5 Salvar   /   C Cartas   /   M Objetivo   /   Esc Pausar", 12, P.MUTED, P.MONO)
	w.button(sheet, rect(501, 478, 226, 45), "Começar" if intro else "Voltar ao mapa", app.close_overlay, "primary")

func library(history: bool) -> void:
	var w = app.widgets
	var sheet: Control = app.modal("Histórico de campanhas" if history else "Continuar partida", Vector2(768, 620))
	var items: Array = Store.list_games(not history)
	if items.is_empty():
		w.paragraph(sheet, rect(24, 105, 720, 62), "As partidas salvas neste computador aparecerão aqui.", 18)
		return
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	w.place(sheet, scroll, rect(24, 94, 720, 474))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for item in items:
		var saved = item.game
		var row := Control.new()
		row.custom_minimum_size = Vector2(698, 70)
		list.add_child(row)
		var date := Time.get_datetime_dict_from_unix_time(int(item.modified) + Time.get_time_zone_from_system().bias * 60)
		var formatted := "%02d/%02d/%04d  %02d:%02d" % [date.day, date.month, date.year, date.hour, date.minute]
		var name: String = saved.players[saved.active].name
		var status := "Encerrada" if saved.phase == Rules.Phase.FINISHED else "Em curso"
		if not saved.is_single_player():
			status = "Histórico de multiplayer local"
		w.panel(row, rect(0, 0, 698, 69), Color("#142d3a"), P.EDGE)
		w.label(row, rect(14, 6, 480, 31), "%s  ·  Rodada %d" % [name, saved.round_number], 18)
		w.label(row, rect(15, 37, 480, 22), formatted + "  /  " + status, 12, P.MUTED, P.MONO)
		w.button(row, rect(514, 12, 170, 46), "Ver campanha" if history else "Continuar", func():
			if history:
				results(saved)
			else:
				app.load_game(saved), "primary" if not history else "")

func hand(reset := true) -> void:
	var game = app.game
	if app.is_ai() or game.phase == Rules.Phase.FINISHED:
		return
	if reset:
		chosen.clear()
	var w = app.widgets
	var cards: Array = game.players[game.active].hand
	var sheet: Control = app.modal("Cartas da facção", Vector2(830, 573))
	w.label(sheet, rect(23, 83, 780, 28), "Selecione três cartas. A próxima troca vale %d reforços." % Deck.value(game.exchanges), 16, P.MUTED)
	if cards.is_empty():
		w.label(sheet, rect(24, 134, 760, 45), "Conquiste ao menos um território para receber uma carta no fim do turno.", 16)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	w.place(sheet, scroll, rect(24, 123, 780, 323))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 9)
	grid.add_theme_constant_override("v_separation", 9)
	scroll.add_child(grid)
	for id in cards:
		var cell := Control.new()
		cell.custom_minimum_size = Vector2(143, 126)
		grid.add_child(cell)
		var symbol := Deck.symbol(id)
		var name: String = game.atlas.territories[id].name if id < 42 else "Carta curinga"
		var active: bool = id in chosen
		var selection: Button = w.button(cell, rect(0, 0, 143, 124), "", func():
			if id in chosen:
				chosen.erase(id)
			elif chosen.size() < 3:
				chosen.append(id)
			hand(false), "primary" if active else "")
		selection.tooltip_text = name
		w.label(cell, rect(5, 13, 133, 44), Deck.ICONS[symbol], 33, P.BG if active else P.GOLD, P.MONO, HORIZONTAL_ALIGNMENT_CENTER)
		w.label(cell, rect(5, 61, 133, 24), name, 15, P.BG if active else P.TEXT, P.MAIN, HORIZONTAL_ALIGNMENT_CENTER)
		w.label(cell, rect(5, 91, 133, 22), Deck.SYMBOLS[symbol], 11, P.BG if active else P.MUTED, P.MONO, HORIZONTAL_ALIGNMENT_CENTER)
	w.line(sheet, Vector2(24, 464), 780)
	var valid := Deck.valid(chosen)
	var in_reinforce: bool = game.phase == Rules.Phase.REINFORCE
	var info := "Trocas disponíveis durante a fortificação."
	if in_reinforce:
		info = "Combinação válida" if valid else "Troque três símbolos iguais ou três diferentes."
	w.label(sheet, rect(24, 477, 524, 54), info, 15, P.TEAL if valid and in_reinforce else P.MUTED)
	var exchange: Button = w.button(sheet, rect(567, 478, 235, 56), "Trocar cartas", func():
		if game.trade(chosen):
			app.close_overlay()
			app.audio.cue("trade")
			app.notify("Cartas trocadas. Distribua os novos reforços.")
			app.card_effect("CARTAS TROCADAS")
			app.refresh()
			app.autosave(), "primary")
	exchange.disabled = not (valid and in_reinforce)

func transfer(origin: int, target: int, conquest: bool) -> void:
	var game = app.game
	var w = app.widgets
	var sheet: Control = app.modal("Ocupar território" if conquest else "Remanejar exércitos", Vector2(613, 321), not conquest)
	var low: int = game.pending.min if conquest else 1
	var high: int = game.pending.max if conquest else game.armies[origin] - 1
	var origin_name: String = game.atlas.territories[origin].name
	var target_name: String = game.atlas.territories[target].name
	w.label(sheet, rect(25, 90, 563, 41), "%s  →  %s" % [origin_name, target_name], 23, P.GOLD, P.SERIF)
	var number: Label = w.label(sheet, rect(25, 143, 563, 37), "%d exércitos" % low, 17, P.TEXT)
	var slider: HSlider = w.slider(sheet, rect(25, 190, 563, 33), low, high, low)
	slider.editable = high > low
	slider.value_changed.connect(func(value): number.text = "%d exércitos" % roundi(value))
	w.button(sheet, rect(358, 248, 230, 49), "Confirmar transferência", func():
		var count := roundi(slider.value)
		var ok: bool = game.occupy(count) if conquest else game.maneuver(origin, target, count)
		if ok:
			app.audio.cue("move")
			app.map.animate_movement(origin, target, app.faction(game.active), app.settings.speed)
			app.close_overlay()
			app.selected = target
			app.autosave()
			app.refresh(), "primary")

func battle(origin: int, target: int, previous: Dictionary = {}) -> void:
	var game = app.game
	if not game.can_attack(origin, target):
		return
	var w = app.widgets
	var sheet: Control = app.modal("Combate territorial", Vector2(780, 490))
	sheet.set_meta("target", target)
	var attacker: int = game.owner[origin]
	var defender: int = game.owner[target]
	var a: String = game.atlas.territories[origin].name
	var b: String = game.atlas.territories[target].name
	var shown := [[], []]
	for i in 2:
		var x := 24 + i * 371
		var id := origin if i == 0 else target
		var player := attacker if i == 0 else defender
		var side := app.faction(player) as Color
		w.panel(sheet, rect(x, 91, 361, 231), side.darkened(0.77), side.darkened(0.14))
		w.label(sheet, rect(x + 13, 104, 334, 23), "ORIGEM / ATAQUE" if i == 0 else "DESTINO / DEFESA", 11, side.lightened(0.34), P.MONO)
		w.label(sheet, rect(x + 13, 131, 334, 37), a if i == 0 else b, 25, P.TEXT, P.SERIF)
		var army_count: int = game.armies[id]
		w.label(sheet, rect(x + 13, 169, 334, 34), "%s  ·  %d %s" % [game.players[player].name, army_count, "exército" if army_count == 1 else "exércitos"], 15)
		var maximum: int = mini(3, game.armies[id] - int(i == 0))
		var values: Array = previous.get("attack" if i == 0 else "defense", [])
		for die_index in maxi(maximum, values.size()):
			var die := Die.new()
			die.tint = side.lightened(0.30)
			die.value = values[die_index] if die_index < values.size() else 1
			die.awaiting = die_index >= values.size()
			die.visible = die_index < maxi(maximum, values.size())
			w.place(sheet, die, rect(x + 20 + die_index * 67, 229, 55, 59))
			shown[i].append(die)
	var count: int = mini(3, game.armies[origin] - 1)
	w.label(sheet, rect(26, 329, 192, 31), "Dados de ataque", 15, P.MUTED)
	var count_options: OptionButton = w.choice(sheet, rect(167, 328, 96, 35), range(1, count + 1), count - 1)
	var detail := "O defensor usa até três dados."
	if not previous.is_empty():
		detail = "Baixas na rodada: %d no ataque · %d na defesa" % [previous.losses.x, previous.losses.y]
	var report: Label = w.label(sheet, rect(275, 326, 477, 40), detail, 15, P.MUTED)
	var buttons := []
	var cease := {"stop": false}
	var stopped: Button = w.button(sheet, rect(24, 408, 127, 55), "Interromper", func(): cease.stop = true)
	stopped.hide()
	buttons.append(w.button(sheet, rect(24, 408, 127, 55), "Retirar", app.close_overlay))
	buttons.append(w.button(sheet, rect(162, 408, 224, 55), "Combate automático", func():
		roll(origin, target, count_options.selected + 1, true, shown, buttons, stopped, cease, report, count_options), "", 15))
	buttons.append(w.button(sheet, rect(400, 408, 354, 55), "Rolar os dados", func():
		roll(origin, target, count_options.selected + 1, false, shown, buttons, stopped, cease, report, count_options), "primary", 18))

func roll(origin: int, target: int, chosen_dice: int, automatic: bool, shown: Array, buttons: Array,
		stop: Button, cease: Dictionary, report: Label, count_options: OptionButton) -> void:
	var game = app.game
	if app.busy or not game.can_attack(origin, target):
		return
	app.busy = true
	app.overlay.get_meta("close_button").disabled = true
	count_options.disabled = true
	for button in buttons:
		button.disabled = true
	if automatic:
		buttons[0].hide()
		stop.show()
	var former_color: Color = app.faction(game.owner[target])
	var result := {}
	while game.can_attack(origin, target):
		var attack_count: int = mini(chosen_dice, game.armies[origin] - 1)
		var defense_count: int = mini(3, game.armies[target])
		for side in 2:
			for i in shown[side].size():
				shown[side][i].visible = i < [attack_count, defense_count][side]
				shown[side][i].awaiting = false
				shown[side][i].rolling = app.settings.effects
		app.audio.cue("dice")
		await app.get_tree().create_timer((0.32 if app.settings.effects else 0.05) / app.settings.speed).timeout
		result = game.attack(origin, target, attack_count, defense_count)
		for side in 2:
			var values: Array = result.attack if side == 0 else result.defense
			for i in values.size():
				shown[side][i].rolling = false
				shown[side][i].value = values[i]
				shown[side][i].queue_redraw()
		report.text = "Baixas na rodada: %d no ataque · %d na defesa" % [result.losses.x, result.losses.y]
		app.audio.cue("attack")
		app.refresh()
		app.autosave()
		if result.captured or not automatic or cease.stop:
			break
		await app.get_tree().create_timer(0.19 / app.settings.speed).timeout
		if cease.stop:
			break
	if app.settings.effects and result.get("captured", false):
		await app.get_tree().create_timer(0.55 / app.settings.speed).timeout
	app.busy = false
	if result.get("captured", false):
		app.audio.cue("occupy")
		app.map.animate(target, former_color, app.settings.speed)
		app.notify("%s conquistado." % game.atlas.territories[target].name)
		transfer(origin, target, true)
	elif game.can_attack(origin, target):
		battle(origin, target, result)
	else:
		var w = app.widgets
		var sheet: Control = app.modal("Ataque encerrado", Vector2(600, 352))
		w.paragraph(sheet, rect(25, 91, 548, 64), "O exército de origem chegou à guarnição mínima. Baixas na última rolagem: %d no ataque e %d na defesa." % [result.losses.x, result.losses.y], 18)
		for side in 2:
			var values: Array = result.attack if side == 0 else result.defense
			for i in values.size():
				var die := Die.new()
				die.tint = app.faction(game.owner[origin if side == 0 else target])
				die.value = values[i]
				die.awaiting = false
				w.place(sheet, die, rect(32 + side * 283 + i * 65, 173, 55, 59))
		w.button(sheet, rect(355, 267, 215, 55), "Voltar ao mapa", app.close_overlay, "primary")
	app.refresh()

func results(game) -> void:
	var w = app.widgets
	var ended: bool = game.phase == Rules.Phase.FINISHED
	var sheet: Control = app.modal("Resultado da campanha" if ended else "Relatório da campanha", Vector2(1055, 739))
	var title: String = "%s venceu" % game.players[game.winner].name if ended else "Rodada %d em andamento" % game.round_number
	w.label(sheet, rect(25, 84, 999, 37), title, 25, P.GOLD, P.SERIF)
	var detail := "Histórico e desempenho acumulados dos participantes."
	if ended:
		detail = "Conquista mundial: todos os territórios sob o mesmo comando." if game.territory_count(game.winner) == 42 \
			else Objectives.describe(game.players[game.winner].mission, game)
	var seconds := int(game.elapsed)
	var span := "%dh %02dm %02ds" % [int(seconds / 3600.0), int(seconds / 60.0) % 60, seconds % 60]
	w.label(sheet, rect(25, 124, 999, 30), "%s   ·   Rodada %d   ·   %s" % [span, game.round_number, detail], 15, P.MUTED)
	w.panel(sheet, rect(24, 169, 579, 245), Color("#10202c"), P.EDGE)
	w.label(sheet, rect(37, 179, 526, 25), "EVOLUÇÃO DO DOMÍNIO TERRITORIAL", 11, P.GOLD, P.MONO)
	var graph := Chart.new()
	graph.game = game
	graph.accessible = app.settings.accessible
	w.place(sheet, graph, rect(35, 212, 555, 183))
	w.panel(sheet, rect(616, 169, 414, 245), Color("#10202c"), P.EDGE)
	w.label(sheet, rect(628, 179, 393, 25), "ACONTECIMENTOS", 11, P.GOLD, P.MONO)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	w.place(sheet, scroll, rect(627, 212, 392, 189))
	var log_list := VBoxContainer.new()
	log_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(log_list)
	for i in range(game.events.size() - 1, -1, -1):
		var event: Dictionary = game.events[i]
		var item := Label.new()
		item.text = "%02d  %s" % [event.round, event.text]
		item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item.add_theme_font_override("font", P.MAIN)
		item.add_theme_font_size_override("font_size", roundi(14 * w.text_scale))
		item.add_theme_color_override("font_color", P.MUTED)
		log_list.add_child(item)
	var columns := [["FACÇÃO", 36, 257], ["CONQUISTAS", 291, 133], ["PERDAS", 427, 115],
		["BAIXAS RIVAIS", 552, 144], ["ROLAGENS", 700, 122], ["VANTAGEM", 833, 141]]
	w.label(sheet, rect(25, 428, 999, 22), "DESEMPENHO POR FACÇÃO", 11, P.GOLD, P.MONO)
	for col in columns:
		w.label(sheet, rect(col[1], 455, col[2], 24), col[0], 10, P.MUTED, P.MONO)
	for i in game.players.size():
		var player: Dictionary = game.players[i]
		var stats: Dictionary = player.stats
		var y: float = 481 + i * 30
		var advantage := int(100.0 * stats.successful / maxi(1, stats.attacks))
		var values := [player.name, str(stats.conquered), str(stats.lost), str(stats.kills), str(stats.attacks), "%d%%" % advantage]
		w.panel(sheet, rect(24, y, 1005, 29), Color("#1b303d"), P.EDGE)
		for j in columns.size():
			var spec: Array = columns[j]
			w.label(sheet, rect(spec[1], y, spec[2], 28), values[j], 14,
				P.faction(player.color, app.settings.accessible).lightened(0.27) if j == 0 else P.TEXT)
		w.panel(sheet, rect(882, y + 12, 114, 5), Color("#263b46"), Color("#263b46"))
		if advantage > 0:
			var tint := P.faction(player.color, app.settings.accessible)
			w.panel(sheet, rect(882, y + 12, 114 * advantage / 100.0, 5), tint, tint)
	w.button(sheet, rect(819, 675, 210, 44), "Fechar relatório", app.close_overlay)
