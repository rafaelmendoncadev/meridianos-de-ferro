extends Control

const Rules := preload("res://core/match.gd")
const Atlas := preload("res://board/atlas.gd")
const Store := preload("res://saves/storage.gd")
const Commander := preload("res://ai/commander.gd")
const Sound := preload("res://audio/sound.gd")
const MapView := preload("res://ui/map_view.gd")
const Widgets := preload("res://ui/widgets.gd")
const P := preload("res://ui/palette.gd")
const Deck := preload("res://cards/deck.gd")
const Objectives := preload("res://missions/objectives.gd")
const Dialogs := preload("res://ui/dialogs.gd")
const Setup := preload("res://ui/setup.gd")

const REFERENCE := Vector2(1440, 900)
const PHASE_NAMES := ["Fortificação", "Ataque", "Remanejamento", "Encerrada"]
const PHASE_ACTION := ["Iniciar ataque", "Ir para remanejamento", "Encerrar turno", "Ver resultado"]
const DEFAULTS := {"fullscreen": false, "resolution": 1, "music": 0.46, "sound": 0.75, "speed": 1.0,
	"effects": true, "quality": 1, "accessible": false, "text": 1.0}
const RESOLUTIONS := [Vector2i(1024, 640), Vector2i(1280, 800), Vector2i(1440, 900), Vector2i(1920, 1200)]

var stage := Control.new()
var page: Control
var overlay: Control
var map: Control
var roster: Control
var lower: Control
var phase_strip: Control
var live_label: Label
var zoom_label: Label
var notification: Label
var widgets := Widgets.new()
var audio := Sound.new()
var dialogs := Dialogs.new()
var setup_view := Setup.new()
var atlas := Atlas.new()
var commander := Commander.new()
var game
var selected := -1
var view := ""
var settings := DEFAULTS.duplicate()
var note_clock := 0.0
var ai_clock := 0.0
var busy := false
var status_text := ""

func _ready() -> void:
	add_child(audio)
	add_child(stage)
	stage.size = REFERENCE
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	stage.clip_contents = true
	dialogs.app = self
	setup_view.app = self
	var config := ConfigFile.new()
	if config.load("user://configuracoes.cfg") == OK:
		for key in settings:
			settings[key] = config.get_value("jogo", key, settings[key])
	apply_settings(true)
	resized.connect(scale_stage)
	scale_stage()
	show_home()

func scale_stage() -> void:
	var factor := minf(size.x / REFERENCE.x, size.y / REFERENCE.y)
	stage.scale = Vector2.ONE * factor
	stage.position = (size - REFERENCE * factor) * 0.5

func apply_settings(window: bool = false) -> void:
	widgets.text_scale = settings.text
	audio.settings(settings.music, settings.sound)
	if window and DisplayServer.get_name() != "headless":
		var win := get_window()
		win.min_size = Vector2i(820, 512)
		win.mode = Window.MODE_FULLSCREEN if settings.fullscreen else Window.MODE_WINDOWED
		if not settings.fullscreen:
			var area := DisplayServer.screen_get_usable_rect()
			win.size = RESOLUTIONS[settings.resolution].min(area.size - Vector2i(10, 64)).max(win.min_size)
			win.position = area.position + (area.size - win.size) / 2

func store_settings() -> void:
	var config := ConfigFile.new()
	for key in settings:
		config.set_value("jogo", key, settings[key])
	if config.save("user://configuracoes.cfg") != OK:
		notify("Não foi possível gravar as configurações.")
	apply_settings(true)

func rect(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(x, y, w, h)

func reset_page(kind: String) -> void:
	close_overlay()
	if is_instance_valid(page):
		stage.remove_child(page)
		page.queue_free()
	view = kind
	page = Control.new()
	widgets.place(stage, page, rect(0, 0, 1440, 900))
	var backdrop := ColorRect.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = preload("res://ui/ocean.gdshader")
	material.set_shader_parameter("effects", false)
	backdrop.material = material
	widgets.place(page, backdrop, rect(0, 0, 1440, 900))
	widgets.line(page, Vector2(30, 81), 1380)

func brand(parent: Control, subtitle: String = "ATLAS ESTRATÉGICO") -> void:
	widgets.icon(parent, rect(31, 19, 51, 51))
	widgets.label(parent, rect(94, 16, 285, 36), "Meridianos de Ferro", 24, P.TEXT, P.SERIF)
	widgets.label(parent, rect(95, 52, 295, 18), subtitle, 10, P.GOLD, P.MONO)

func show_home() -> void:
	reset_page("home")
	make_map(rect(570, 124, 837, 633), true)
	widgets.panel(page, rect(589, 147, 229, 42), Color("#0a1925e8"), P.EDGE)
	widgets.label(page, rect(603, 154, 201, 29), "ATLAS MUNDIAL", 13, P.GOLD, P.MONO)
	widgets.label(page, rect(589, 710, 335, 27), "42 TERRITÓRIOS  /  6 CONTINENTES", 11, P.MUTED, P.MONO)
	brand(page)
	widgets.label(page, rect(1064, 27, 332, 31), "ESTRATÉGIA POR TURNOS  /  OFFLINE", 12, P.MUTED, P.MONO, HORIZONTAL_ALIGNMENT_RIGHT)
	widgets.label(page, rect(59, 134, 451, 30), "CAMPANHA MUNDIAL", 14, P.GOLD, P.MONO)
	widgets.label(page, rect(55, 170, 493, 75), "Meridianos", 62, P.TEXT, P.SERIF)
	widgets.label(page, rect(56, 245, 495, 77), "de Ferro", 62, P.GOLD, P.SERIF)
	widgets.paragraph(page, rect(59, 343, 450, 80),
		"Reforce suas fronteiras, lance os dados e dispute o controle de seis continentes.", 21)
	widgets.line(page, Vector2(60, 424), 457)
	widgets.button(page, rect(60, 450, 457, 57), "Nova partida", func(): setup_view.open(false), "primary", 21)
	var resume := widgets.button(page, rect(60, 520, 457, 54), "Continuar partida", func(): dialogs.library(false), "", 19)
	resume.disabled = Store.list_games().filter(func(item): return item.game.phase != Rules.Phase.FINISHED).is_empty()
	widgets.button(page, rect(60, 587, 220, 51), "Multiplayer local", func(): setup_view.open(true))
	widgets.button(page, rect(296, 587, 221, 51), "Tutorial", start_tutorial)
	widgets.button(page, rect(60, 650, 220, 49), "Estatísticas", func(): dialogs.library(true))
	widgets.button(page, rect(296, 650, 221, 49), "Configurações", dialogs.preferences)
	widgets.button(page, rect(60, 711, 220, 46), "Créditos", dialogs.credits)
	widgets.button(page, rect(296, 711, 221, 46), "Sair", func(): get_tree().quit())
	widgets.line(page, Vector2(30, 813), 1380)
	widgets.label(page, rect(31, 825, 520, 34), "1–6 HUMANOS  /  3–6 PARTICIPANTES", 12, P.MUTED, P.MONO)
	widgets.label(page, rect(1028, 825, 379, 34), "EDIÇÃO LINUX     •     V1.0", 12, P.MUTED, P.MONO, HORIZONTAL_ALIGNMENT_RIGHT)

func make_map(bounds: Rect2, preview: bool) -> void:
	map = MapView.new()
	map.atlas = atlas if preview else game.atlas
	map.game = null if preview else game
	map.preview = preview
	map.accessible = settings.accessible
	map.text_scale = settings.text
	widgets.place(page, map, bounds)
	map.set_effects(settings.effects, settings.speed, settings.quality == 1)
	if not preview:
		map.territory_clicked.connect(on_territory)
		map.territory_hovered.connect(on_hover)
		map.zoom_changed.connect(func(percent): zoom_label.text = "%d%%" % percent)

func start_tutorial() -> void:
	var participants := [
		{"name": "Sua frota", "color": 0, "avatar": 0, "ai": false, "difficulty": 0},
		{"name": "Casa Dourada", "color": 1, "avatar": 1, "ai": true, "difficulty": 0},
		{"name": "Liga Ciano", "color": 3, "avatar": 3, "ai": true, "difficulty": 0},
	]
	start_game(participants, "tutorial", "ordenada", 48203)

func start_game(participants: Array, mode: String, distribution: String, seed_value: int = -1) -> void:
	var instance := Rules.new()
	instance.setup(participants, mode, distribution, seed_value)
	instance.animation_speed = settings.speed
	load_game(instance, true)

func load_game(instance, fresh: bool = false) -> void:
	game = instance
	settings.speed = game.animation_speed
	selected = -1
	busy = false
	ai_clock = 0.0
	status_text = ""
	show_match()
	if fresh:
		autosave()
	if game.phase != Rules.Phase.FINISHED and not is_ai() and (human_count() > 1 or not game.pending.is_empty()):
		private_turn()
	elif game.mode == "tutorial" and fresh:
		dialogs.help(true)

func show_match() -> void:
	reset_page("match")
	brand(page, "COMANDO DE CAMPANHA")
	make_map(rect(30, 115, 1062, 640), false)
	widgets.panel(page, rect(1107, 115, 303, 640), Color("#102330"), P.EDGE)
	widgets.label(page, rect(1126, 131, 267, 27), "Facções", 28, P.TEXT, P.SERIF)
	widgets.label(page, rect(1127, 166, 255, 19), "TERRITÓRIOS  /  EXÉRCITOS  /  CARTAS", 10, P.MUTED, P.MONO)
	widgets.line(page, Vector2(1126, 194), 265)
	widgets.label(page, rect(400, 30, 98, 22), "RODADA", 11, P.MUTED, P.MONO)
	widgets.label(page, rect(570, 30, 120, 22), "EM COMANDO", 11, P.MUTED, P.MONO)
	widgets.label(page, rect(856, 30, 100, 22), "FASE", 11, P.MUTED, P.MONO)
	phase_strip = Control.new()
	widgets.place(page, phase_strip, rect(472, 17, 646, 55))
	widgets.button(page, rect(1146, 23, 128, 44), "Configurações", dialogs.preferences, "", 14)
	widgets.button(page, rect(1285, 23, 125, 44), "Pausar", dialogs.pause, "", 15)
	widgets.panel(page, rect(47, 133, 315, 51), Color("#091a25ed"), P.EDGE)
	live_label = widgets.label(page, rect(58, 137, 293, 43), "Passe o mouse sobre um território", 13, P.MUTED)
	widgets.panel(page, rect(48, 694, 309, 43), Color("#0a1b27ef"), P.EDGE)
	widgets.label(page, rect(59, 703, 286, 25), "– –  ROTA MARÍTIMA   /   CONTORNOS: BÔNUS", 10, P.MUTED, P.MONO)
	widgets.button(page, rect(815, 694, 41, 43), "−", func(): map.set_zoom(map.zoom / 1.18), "", 20)
	zoom_label = widgets.label(page, rect(860, 694, 64, 43), "100%", 13, P.TEXT, P.MONO, HORIZONTAL_ALIGNMENT_CENTER)
	widgets.button(page, rect(929, 694, 41, 43), "+", func(): map.set_zoom(map.zoom * 1.18), "", 20)
	widgets.button(page, rect(977, 694, 41, 43), "↺", func(): map.reset_view(), "", 20)
	roster = Control.new()
	widgets.place(page, roster, rect(1124, 200, 269, 542))
	lower = Control.new()
	widgets.place(page, lower, rect(30, 769, 1380, 110))
	notification = widgets.label(page, rect(354, 119, 714, 34), "", 14, P.GOLD, P.MONO, HORIZONTAL_ALIGNMENT_CENTER)
	refresh()

func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func refresh() -> void:
	if view != "match":
		return
	clear(phase_strip)
	clear(roster)
	clear(lower)
	var active: Dictionary = game.players[game.active]
	var color := faction(game.active)
	widgets.label(phase_strip, rect(0, 0, 70, 55), "%02d" % game.round_number, 26, P.TEXT, P.MONO)
	widgets.label(phase_strip, rect(191, 0, 196, 55), active.name, 19, color.lightened(0.20))
	widgets.label(phase_strip, rect(436, 0, 203, 55), PHASE_NAMES[game.phase], 19)
	for pos in game.order.size():
		draw_player(roster, 4 + pos * 82, game.order[pos])
	var newest := ""
	if not game.events.is_empty():
		newest = game.events[-1].text
	widgets.line(roster, Vector2(2, 495), 265)
	widgets.label(roster, rect(4, 503, 252, 16), "ÚLTIMA AÇÃO", 10, P.GOLD, P.MONO)
	widgets.paragraph(roster, rect(4, 522, 259, 31), newest, 12)
	widgets.panel(lower, rect(0, 0, 1380, 109), Color("#20313a"), Color("#657477"))
	widgets.line(lower, Vector2(1, 3), 1378, Color("#7b6a5e"))
	widgets.panel(lower, rect(15, 15, 82, 79), color.darkened(0.67), color)
	widgets.label(lower, rect(15, 11, 82, 77), P.AVATARS[active.avatar], 37, color.lightened(0.30), P.MONO, HORIZONTAL_ALIGNMENT_CENTER)
	widgets.label(lower, rect(109, 14, 458, 36), PHASE_NAMES[game.phase], 26, P.TEXT, P.SERIF)
	widgets.paragraph(lower, rect(110, 54, 496, 48), instruction(), 15)
	widgets.panel(lower, rect(620, 16, 130, 78), Color("#101d27"), P.EDGE)
	widgets.label(lower, rect(627, 23, 116, 18), "REFORÇOS", 11, P.MUTED, P.MONO, HORIZONTAL_ALIGNMENT_CENTER)
	widgets.label(lower, rect(627, 41, 116, 46), "%02d" % game.reserve, 29, P.GOLD, P.MONO, HORIZONTAL_ALIGNMENT_CENTER)
	var objective := widgets.button(lower, rect(765, 28, 110, 54), "Objetivo", dialogs.objective, "", 15)
	var cards := widgets.button(lower, rect(884, 28, 115, 54), "Cartas  %d" % active.hand.size(), dialogs.hand, "", 15)
	var help := widgets.button(lower, rect(1008, 28, 56, 54), "?", func(): dialogs.help(false), "", 22)
	help.tooltip_text = "Ajuda e atalhos"
	var next := widgets.button(lower, rect(1076, 25, 288, 59), PHASE_ACTION[game.phase], advance, "primary", 18)
	var locked := busy or is_ai()
	objective.disabled = locked or game.phase == Rules.Phase.FINISHED
	cards.disabled = objective.disabled
	next.disabled = locked or (game.phase == Rules.Phase.REINFORCE and (game.reserve > 0 or game.must_trade())) or not game.pending.is_empty()
	map.selected = selected
	map.targets = possible_targets()
	map.queue_redraw()

func draw_player(parent: Control, y: float, id: int) -> void:
	var player: Dictionary = game.players[id]
	var color := faction(id)
	var current: bool = game.active == id
	var eliminated: bool = player.eliminated_by >= 0
	var fill := Color("#24363f") if current else Color("#132735")
	widgets.panel(parent, rect(0, y, 269, 72), fill, color if current else P.EDGE)
	widgets.panel(parent, rect(0, y + 10, 3, 52), color, color)
	widgets.panel(parent, rect(12, y + 13, 42, 43), color.darkened(0.65), color.darkened(0.15))
	widgets.label(parent, rect(12, y + 12, 42, 43), P.AVATARS[player.avatar], 21, color.lightened(0.25), P.MONO, HORIZONTAL_ALIGNMENT_CENTER)
	widgets.label(parent, rect(65, y + 6, 196, 26), player.name, 16, P.MUTED if eliminated else P.TEXT)
	var info := "%02d   /   %02d   /   %02d" % [game.territory_count(id), game.army_count(id), player.hand.size()]
	widgets.label(parent, rect(66, y + 34, 162, 29), "ELIMINADA" if eliminated else info, 11, color.lightened(0.30), P.MONO)
	var type := "IA" if player.ai else "LOCAL"
	widgets.label(parent, rect(218, y + 36, 42, 24), str(id + 1) if settings.accessible else type, 10, P.MUTED, P.MONO, HORIZONTAL_ALIGNMENT_RIGHT)

func faction(id: int) -> Color:
	return P.faction(game.players[id].color, settings.accessible)

func instruction() -> String:
	if game.phase == Rules.Phase.FINISHED:
		return "%s venceu. Confira a evolução da partida." % game.players[game.winner].name
	if is_ai():
		return "%s está executando o turno." % game.players[game.active].name
	if game.mode == "tutorial" and game.active == 0:
		match game.phase:
			Rules.Phase.REINFORCE:
				if game.round_number == 2 and game.players[0].hand.size() >= 3:
					return "Tutorial · Abra Cartas e troque as três âncoras por reforços."
				if game.round_number == 1 and game.reserve > 0:
					return "Tutorial · Coloque reforços em Vigia. Segure Shift para enviar todos de uma vez."
			Rules.Phase.ATTACK:
				if game.round_number == 1 and not game.captured:
					return "Tutorial · Selecione Vigia e depois Granito. Role os dados para disputar o território."
			Rules.Phase.MANEUVER:
				if game.round_number == 1 and not game.moved:
					return "Tutorial · Escolha dois territórios aliados vizinhos ou encerre para receber sua carta."
	match game.phase:
		Rules.Phase.REINFORCE:
			if game.must_trade():
				return "Troque uma combinação de cartas antes de iniciar o ataque."
			if game.reserve == 0:
				return "Reforços distribuídos. Você já pode iniciar a fase de ataque."
			return "Clique em um território aliado para reforçá-lo. Shift + clique envia todos os reforços."
		Rules.Phase.ATTACK:
			return "Selecione um território inimigo destacado para abrir o combate." if selected >= 0 else "Selecione um território aliado com pelo menos dois exércitos."
		_:
			if game.moved:
				return "Remanejamento concluído. Encerre o turno para passar o comando."
			return "Transfira tropas uma vez entre territórios aliados adjacentes. Deixe um exército na origem."

func possible_targets() -> Array:
	if selected < 0 or is_ai():
		return []
	return game.atlas.territories[selected].adjacent.filter(func(id): return game.can_attack(selected, id) or game.can_move(selected, id))

func on_hover(id: int) -> void:
	if id < 0:
		live_label.text = "Passe o mouse sobre um território"
		live_label.tooltip_text = ""
		return
	var territory: Dictionary = game.atlas.territories[id]
	var region: String = game.atlas.regions[territory.region].name
	live_label.text = "%s  ·  %d EX  ·  %s\n%s" % [territory.name.to_upper(), game.armies[id], region, game.players[game.owner[id]].name]
	live_label.tooltip_text = live_label.text

func on_territory(id: int, bulk: bool) -> void:
	if is_ai() or busy or is_instance_valid(overlay) or game.phase == Rules.Phase.FINISHED:
		return
	if id < 0 or (selected == id and game.phase != Rules.Phase.REINFORCE):
		selected = -1
	elif game.phase == Rules.Phase.REINFORCE and game.owner[id] == game.active:
		selected = id
		if game.place(id, game.reserve if bulk else 1):
			audio.cue("place")
			autosave()
	elif game.phase == Rules.Phase.ATTACK and game.can_attack(selected, id):
		dialogs.battle(selected, id)
		return
	elif game.phase == Rules.Phase.MANEUVER and game.can_move(selected, id):
		dialogs.transfer(selected, id, false)
		return
	elif game.owner[id] == game.active:
		audio.cue("select")
		selected = id
	else:
		notify("Escolha um território aliado ou um dos destinos destacados.")
	on_hover(id)
	refresh()

func is_ai() -> bool:
	return game != null and game.phase != Rules.Phase.FINISHED and game.players[game.active].ai

func human_count() -> int:
	return game.players.filter(func(player): return not player.ai).size()

func advance() -> void:
	if busy or is_ai():
		return
	if game.phase == Rules.Phase.FINISHED:
		dialogs.results(game)
		return
	var former: int = game.active
	var hand_size: int = game.players[former].hand.size()
	if game.advance():
		selected = -1
		var gained: bool = game.players[former].hand.size() > hand_size
		after_action(former)
		if gained and (game.active == former or human_count() == 1):
			notify("Você recebeu uma carta de território.")
			card_effect("CARTA RECEBIDA")

func after_action(former: int) -> void:
	if game.active != former or game.phase == Rules.Phase.FINISHED:
		selected = -1
		audio.cue("advance")
	refresh()
	autosave()
	if game.phase == Rules.Phase.FINISHED:
		audio.cue("defeat" if game.players[game.winner].ai else "victory")
		dialogs.results(game)
	elif game.active != former and not is_ai() and human_count() > 1:
		private_turn()

func private_turn() -> void:
	var sheet := modal("Passe o comando", Vector2(580, 270), false)
	widgets.paragraph(sheet, rect(25, 89, 530, 75), "É a vez de %s. Entregue o controle antes de abrir o objetivo ou as cartas." % game.players[game.active].name, 19)
	widgets.button(sheet, rect(315, 193, 235, 52), "Assumir o comando", func():
		close_overlay()
		if not game.pending.is_empty():
			dialogs.transfer(game.pending.origin, game.pending.target, true), "primary")

func _process(delta: float) -> void:
	if note_clock > 0:
		note_clock -= delta
		if is_instance_valid(notification):
			notification.modulate.a = clampf(note_clock * 2.0, 0, 1)
	if view == "match" and game.phase != Rules.Phase.FINISHED and (not is_instance_valid(overlay) or busy):
		game.elapsed += delta
	if view != "match" or not is_ai() or busy or is_instance_valid(overlay):
		return
	ai_clock += delta
	if ai_clock < (0.34 if settings.effects else 0.18) / settings.speed:
		return
	ai_clock = 0
	var former: int = game.active
	var action := commander.step(game)
	if action in ["trade", "place", "move", "attack", "occupy"]:
		audio.cue(action)
	if action == "attack" and not game.pending.is_empty():
		notify("%s conquistou %s." % [game.players[former].name, game.atlas.territories[game.pending.target].name])
	after_action(former)

func autosave() -> void:
	if Store.save(game) != OK:
		notify("Não foi possível gravar a partida.")

func notify(message: String) -> void:
	status_text = message
	if is_instance_valid(notification) and view == "match":
		notification.text = message
		notification.modulate.a = 1
		note_clock = 3.6

func card_effect(message: String) -> void:
	if not settings.effects:
		return
	var badge := widgets.panel(page, rect(901, 620, 155, 48), Color("#172b37"), P.GOLD)
	widgets.label(badge, rect(9, 6, 137, 36), message, 12, P.GOLD, P.MONO, HORIZONTAL_ALIGNMENT_CENTER)
	badge.modulate.a = 0.0
	var tween := badge.create_tween()
	tween.set_speed_scale(settings.speed)
	tween.tween_property(badge, "modulate:a", 1.0, 0.24)
	tween.parallel().tween_property(badge, "position:y", 603.0, 0.24).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.87)
	tween.tween_property(badge, "modulate:a", 0.0, 0.3)
	tween.tween_callback(badge.queue_free)

func modal(title: String, dimensions: Vector2, dismiss := true) -> Control:
	close_overlay()
	overlay = ColorRect.new()
	overlay.color = Color("#050c15c9")
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	widgets.place(stage, overlay, Rect2(Vector2.ZERO, REFERENCE))
	var sheet := widgets.panel(overlay, Rect2((REFERENCE - dimensions) * 0.5, dimensions), Color("#132632"), Color("#a47f61"))
	widgets.label(sheet, Rect2(24, 14, dimensions.x - 83, 48), title, 29, P.TEXT, P.SERIF)
	widgets.line(sheet, Vector2(24, 72), dimensions.x - 48)
	if dismiss:
		var close := widgets.button(sheet, rect(dimensions.x - 55, 22, 33, 33), "×", close_overlay, "", 19)
		close.tooltip_text = "Fechar"
		overlay.set_meta("close_button", close)
	overlay.set_meta("dismiss", dismiss)
	return sheet

func close_overlay() -> void:
	if is_instance_valid(overlay):
		stage.remove_child(overlay)
		overlay.queue_free()
		overlay = null

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		if is_instance_valid(overlay):
			if overlay.get_meta("dismiss") and not busy:
				close_overlay()
		elif view == "match":
			dialogs.pause()
		get_viewport().set_input_as_handled()
	if view == "match" and not is_instance_valid(overlay) and not is_ai() and not busy:
		if event.keycode == KEY_F5:
			var saved := Store.save(game) == OK
			notify("Partida salva." if saved else "Não foi possível gravar a partida.")
		elif event.keycode == KEY_F1:
			dialogs.help(false)
		elif event.keycode == KEY_C and game.phase != Rules.Phase.FINISHED:
			dialogs.hand()
		elif event.keycode == KEY_M and game.phase != Rules.Phase.FINISHED:
			dialogs.objective()
