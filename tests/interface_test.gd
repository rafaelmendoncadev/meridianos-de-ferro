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

func run() -> void:
	app = Main.instantiate()
	root.add_child(app)
	await create_timer(0.18).timeout
	expect(app.view == "home", "Menu principal")
	await capture("menu")
	await click("Configurações", app.page)
	expect(app.overlay != null, "Configurações abertas")
	await click("Cancelar", app.overlay)
	await click("Nova partida", app.page)
	expect(app.setup_view.seat_count == 4 and app.setup_view.seats[1].ai, "Configuração individual")
	await capture("configuracao")
	await click("×", app.overlay)
	await click("Multiplayer local", app.page)
	expect(app.setup_view.seat_count == 3 and not app.setup_view.seats[1].ai, "Configuração local")
	await click("Iniciar campanha", app.overlay)
	expect(app.view == "match" and app.human_count() == 3 and app.overlay != null, "Passagem privada local")
	await click("Assumir o comando", app.overlay)
	await click("Objetivo", app.page)
	expect(app.overlay != null, "Objetivo secreto da facção")
	await click("Fechar", app.overlay)
	var origin: int = app.game.owner.find(app.game.active)
	await map_click(origin, true)
	expect(app.game.reserve == 0, "Fortificação por clique no atlas")
	await click("Iniciar ataque", app.page)
	await click("Ir para remanejamento", app.page)
	await click("Encerrar turno", app.page)
	expect(app.overlay != null and not app.overlay.get_meta("dismiss"), "Passagem privada entre duas pessoas")
	await click("Assumir o comando", app.overlay)
	await click("Pausar", app.page)
	await click("Salvar partida", app.overlay)
	var slot: String = app.game.slot
	expect(Store.restore("%s/%s.mdf" % [Store.DIRECTORY, slot]) != null, "Salvar pela interface")
	await click("Pausar", app.page)
	await click("Voltar ao menu principal", app.overlay)
	await click("Continuar partida", app.page)
	await click("Continuar", app.overlay)
	expect(app.game.slot == slot and app.overlay != null, "Continuar campanha local pelo menu")
	app.show_home()
	await click("Tutorial", app.page)
	await click("Começar", app.overlay)
	expect(app.game.mode == "tutorial" and app.game.atlas.territories.size() == 42, "Campanha de tutorial")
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
	app.settings.speed = 20.0
	var limit := 250
	while app.is_ai() and limit > 0:
		await create_timer(0.04).timeout
		limit -= 1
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
