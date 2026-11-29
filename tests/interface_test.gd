extends SceneTree

const Main := preload("res://scenes/main.tscn")
const Rules := preload("res://core/match.gd")
const Store := preload("res://saves/storage.gd")

var app
var failures := 0
var checks := 0
var screenshots := OS.get_environment("MERIDIANOS_CAPTURAS")

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool, name: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(name)

func button(title: String, within: Node) -> Button:
	for child in within.get_children():
		if child is Button and child.text == title:
			return child
		var candidate := button(title, child)
		if candidate:
			return candidate
	return null

func click(title: String, within: Node) -> void:
	var item := button(title, within)
	expect(item != null and not item.disabled, "Botão acessível: %s" % title)
	if item and not item.disabled:
		item.pressed.emit()
	await process_frame

func map_click(id: int, shift := false) -> void:
	var point: Vector2 = app.map.get_global_transform_with_canvas() * (app.map.map_transform() * app.game.atlas.territories[id].center)
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	root.push_input(move, true)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.global_position = point
	event.shift_pressed = shift
	event.pressed = true
	root.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event, true)
	await process_frame

func capture(name: String) -> void:
	if screenshots.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(screenshots.path_join(name + ".png"))

func choose_opponents(count: int) -> void:
	var options: Array[Node] = app.overlay.find_children("*", "OptionButton", true, false)
	var selector: OptionButton = options[0]
	selector.select(count - 2)
	selector.item_selected.emit(count - 2)
	await process_frame

func wait_for_player() -> void:
	var speed: float = app.settings.speed
	app.settings.speed = 20.0
	var limit := 300
	while app.is_ai() and limit > 0:
		await create_timer(0.04).timeout
		limit -= 1
	app.settings.speed = speed
	expect(not app.is_ai(), "O controle retornou ao único jogador humano")

func run() -> void:
	app = Main.instantiate()
	root.add_child(app)
	await create_timer(0.18).timeout
	expect(app.view == "home", "Menu principal")
	expect(button("Multiplayer local", app.page) == null, "Menu oferece somente jogo individual")
	await capture("menu")
	await click("Configurações", app.page)
	expect(app.overlay != null, "Configurações abertas")
	await click("Cancelar", app.overlay)
	await click("Nova partida", app.page)
	expect(app.setup_view.seat_count == 4 and not app.setup_view.seats[0].ai, "Configuração individual")
	await choose_opponents(5)
	var options: Array[Node] = app.overlay.find_children("*", "OptionButton", true, false)
	expect(app.setup_view.seat_count == 6 and options.size() == 21, "Cinco adversários sem seletor de controle humano")
	await capture("configuracao")
	await choose_opponents(2)
	await click("Iniciar campanha", app.overlay)
	expect(app.view == "match" and app.game.players.size() == 3 and app.game.is_single_player(), "Partida com uma pessoa e duas IAs")
	await wait_for_player()
	expect(app.overlay == null and app.game.active == 0, "Turno humano sem troca de controle")
	await click("Objetivo", app.page)
	expect(app.overlay != null, "Objetivo secreto da facção")
	await click("Fechar", app.overlay)
	var origin: int = app.game.owner.find(app.game.active)
	await map_click(origin, true)
	expect(app.game.reserve == 0, "Fortificação por clique no atlas")
	await click("Iniciar ataque", app.page)
	await click("Ir para remanejamento", app.page)
	await click("Encerrar turno", app.page)
	expect(app.is_ai() and app.overlay == null, "Turno passa automaticamente à IA")
	await wait_for_player()
	await click("Pausar", app.page)
	await click("Salvar partida", app.overlay)
	var slot: String = app.game.slot
	expect(Store.restore("%s/%s.mdf" % [Store.DIRECTORY, slot]) != null, "Salvar pela interface")
	await click("Pausar", app.page)
	await click("Voltar ao menu principal", app.overlay)
	await click("Continuar partida", app.page)
	await click("Continuar", app.overlay)
	expect(app.game.slot == slot and app.overlay == null, "Continuar campanha individual pelo menu")
	var legacy = Store.restore("%s/%s.mdf" % [Store.DIRECTORY, slot])
	legacy.slot = "1700000000-777"
	legacy.players[1].ai = false
	expect(Store.save(legacy) == OK and Store.list_games().size() == 2 and Store.list_games(true).size() == 1, "Salvamento multiplayer anterior preservado no histórico")
	app.load_game(legacy)
	expect(app.game.slot == slot, "Salvamento multiplayer anterior indisponível para continuar")
	app.show_home()
	await click("Tutorial", app.page)
	await click("Começar", app.overlay)
	expect(app.game.mode == "tutorial" and app.game.is_single_player() and app.game.atlas.territories.size() == 42, "Campanha de tutorial individual")
	await capture("tabuleiro")
	var old_zoom: float = app.map.zoom
	await click("+", app.page)
	expect(app.map.zoom > old_zoom, "Ampliação do mapa")
	await click("↺", app.page)
	await map_click(0, true)
	expect(app.game.reserve == 0, "Todos os reforços no território Vigia")
	await click("Iniciar ataque", app.page)
	await map_click(0)
	await map_click(1)
	expect(app.overlay != null, "Combate aberto por seleção da origem e do alvo")
	if not app.overlay:
		finish()
		return
	await capture("combate")
	await click("Combate automático", app.overlay)
	await create_timer(1.5).timeout
	expect(app.game.owner[1] == app.game.active and not app.game.pending.is_empty(), "Conquista pelo botão de combate automático")
	if app.game.pending.is_empty():
		finish()
		return
	var pending = Store.restore("%s/%s.mdf" % [Store.DIRECTORY, app.game.slot])
	app.load_game(pending)
	expect(app.overlay != null, "Ocupação pendente reaberta ao continuar")
	await click("Confirmar transferência", app.overlay)
	expect(app.game.pending.is_empty() and app.game.armies[1] >= 1, "Ocupação pelo diálogo")
	await click("Ir para remanejamento", app.page)
	var armies_before: int = app.game.armies[0]
	await map_click(1)
	await map_click(0)
	expect(app.overlay != null, "Remanejamento com origem e destino próprios")
	await click("Confirmar transferência", app.overlay)
	expect(app.game.moved and app.game.armies[0] == armies_before + 1, "Transferência de tropas pelo mapa")
	await click("Encerrar turno", app.page)
	expect(app.game.players[0].hand.size() == 3, "Carta após encerrar o turno")
	await wait_for_player()
	expect(app.game.round_number == 2 and app.game.active == 0, "IA jogou e devolveu o turno")
	await click("Cartas  3", app.page)
	var cells: Array[Node] = app.overlay.find_children("*", "Button", true, false).filter(func(item): return item.text == "" and not item.tooltip_text.is_empty())
	expect(cells.size() == 3, "Mão com três cartas selecionáveis")
	for i in cells.size():
		var visible_cards: Array[Node] = app.overlay.find_children("*", "Button", true, false).filter(func(item): return item.text == "" and not item.tooltip_text.is_empty())
		visible_cards[i].pressed.emit()
		await process_frame
	await click("Trocar cartas", app.overlay)
	expect(app.game.players[0].hand.is_empty() and app.game.exchanges == 1, "Troca manual de cartas")
	await click("Pausar", app.page)
	await click("Histórico do turno", app.overlay)
	expect(app.overlay != null, "Relatório de histórico e evolução aberto")
	await capture("relatorio")
	finish()

func finish() -> void:
	print("INTERFACE · %d verificações, %d falhas." % [checks, failures])
	app.audio.music.stop()
	app.audio.cues.stop()
	await create_timer(0.06).timeout
	quit(0 if failures == 0 else 1)
