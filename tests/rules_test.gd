extends SceneTree

const Rules := preload("res://core/match.gd")
const Deck := preload("res://cards/deck.gd")
const Dice := preload("res://combat/dice.gd")
const Objective := preload("res://missions/objectives.gd")
const Commander := preload("res://ai/commander.gd")
const Store := preload("res://saves/storage.gd")

var checks := 0
var failures := 0
var simulations := 0
var actions := 0

func _initialize() -> void:
	test_atlas()
	test_initial()
	test_combat()
	test_cards()
	test_missions()
	test_saves()
	test_ai()
	print("RESULTADO · %d verificações, %d falhas, %d partidas completas, %d decisões da IA." % [checks, failures, simulations, actions])
	quit(0 if failures == 0 else 1)

func expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)

func table(count := 3, mode := "missions", distribution := "dispersa", seed_value := 792) -> RefCounted:
	var game := Rules.new()
	var people := []
	for i in count:
		people.append({"name": "Facção %d" % i, "color": i, "avatar": i, "ai": true, "difficulty": i % 3})
	game.setup(people, mode, distribution, seed_value)
	return game

func test_atlas() -> void:
	var game := table()
	var atlas = game.atlas
	expect(atlas.territories.size() == 42 and atlas.regions.size() == 6, "Dimensões do mapa")
	var unique := {}
	for t in atlas.territories:
		expect(not unique.has(t.id), "ID duplicado")
		unique[t.id] = true
		expect(Geometry2D.is_point_in_polygon(t.center, t.polygon), "Marcador fora de %s" % t.name)
		expect(not Geometry2D.triangulate_polygon(t.polygon).is_empty(), "Polígono inválido em %s" % t.name)
		var neighbors := {}
		for target in t.adjacent:
			expect(atlas.valid(target) and t.id != target and atlas.adjacent(target, t.id), "Adjacência inválida ou assimétrica")
			expect(not neighbors.has(target), "Adjacência duplicada")
			neighbors[target] = true
		for other in atlas.territories:
			if t.id < other.id:
				expect(not Geometry2D.is_point_in_polygon(t.center, other.polygon), "Marcadores sobrepostos")
	var checked := {0:true}
	var pending := [0]
	while not pending.is_empty():
		var id: int = pending.pop_back()
		for neighbor in atlas.territories[id].adjacent:
			if not checked.has(neighbor):
				checked[neighbor] = true
				pending.append(neighbor)
	expect(checked.size() == 42, "Mapa desconectado")
	for route in atlas.routes:
		expect(atlas.adjacent(route[0], route[1]), "Rota marítima sem ligação lógica")

func test_initial() -> void:
	for mode in ["dispersa", "regional"]:
		for n in range(3,7):
			var game := table(n, "missions", mode)
			expect(game.order.size() == n and game.owner.size() == 42, "Distribuição %s / %d" % [mode,n])
			for player in n:
				expect(absi(game.territory_count(player) * n - 42) < n, "Distribuição injusta")
			expect(game.armies.count(2) == 42 and game.draw_pile.size() == 44 and game.round_number == 1, "Estado inicial")
			expect(not game.advance() and not game.place(-1), "Ações de fase ilegais")
			var id: int = game.owner.find(game.active)
			expect(not game.place(id, game.reserve + 1), "Reforços acima da reserva")
			expect(game.place(id, game.reserve) and game.advance() and game.phase == Rules.Phase.ATTACK, "Fortificação e avanço")
	var game := table()
	game.owner.fill(1)
	for i in 7:
		game.owner[i] = 0
	expect(game.region_owner(0) == 0 and game.reinforcements(0) == 8, "Mínimo + continente")
	expect(game.region_owner(1) == 1 and game.reinforcements(1) == 30, "Cálculo continental acumulado")
	game.owner[6] = 1
	expect(game.region_owner(0) == -1 and game.reinforcements(0) == 3, "Continente disputado / mínimo")

func test_combat() -> void:
	expect(Dice.compare([1,4,6], [4,6,1]).losses == Vector2i(3,0), "Desempate para o defensor")
	var result := Dice.compare([4,3,6], [2,5])
	expect(result.attack == [6,4,3] and result.defense == [5,2] and result.losses == Vector2i(0,2), "Ordenação e comparação")
	expect(is_equal_approx(Dice.new().conquest_probability(1, 1), 15.0/36.0), "Probabilidade exata")
	var game := table()
	game.phase = Rules.Phase.ATTACK
	game.owner.fill(game.active)
	var rival: int = (game.active + 1) % 3
	var ally: int = (game.active + 2) % 3
	game.owner[1] = rival
	game.owner[24] = ally
	game.armies[0] = 42
	game.armies[1] = 1
	game.players[rival].hand = [42]
	game.draw_pile.erase(42)
	expect(not game.can_attack(0,24) and not game.can_attack(0,0), "Ataque sem conexão ou entre aliados")
	expect(game.attack(0,1,0).is_empty(), "Rolagem com zero dados")
	while game.can_attack(0,1):
		var roll: Dictionary = game.attack(0,1)
		expect(roll.attack.size() <= 3 and roll.defense.size() == 1 and game.armies[0] >= 1, "Limites de dados e guarnição")
	expect(not game.pending.is_empty() and game.owner[1] == game.active, "Conquista")
	expect(game.players[rival].eliminated_by == game.active and 42 in game.players[game.active].hand, "Eliminação e espólio")
	expect(not game.advance() and not game.occupy(game.pending.max + 1), "Bloqueio da ocupação ilegal")
	expect(game.occupy(game.pending.max) and game.armies[0] == 1 and game.armies[1] > 1, "Transferência de ocupação")
	expect(game.advance() and not game.can_move(0,1), "Exército mínimo após ocupação")
	var target: int = game.atlas.territories[1].adjacent[0]
	expect(not game.maneuver(1,target,game.armies[1]), "Remanejamento deixa guarnição")
	expect(game.maneuver(1,target,2) and not game.maneuver(1,target,1), "Remanejamento único")
	var former: int = game.active
	var hand_size: int = game.players[former].hand.size()
	game.players[former].mission = {"kind": "dominion", "target": 42}
	expect(game.advance() and game.active == ally and game.phase == Rules.Phase.REINFORCE, "Alternância e pulo de eliminado")
	expect(game.players[former].hand.size() == hand_size + 1, "Carta por conquista")

func test_cards() -> void:
	expect(Deck.valid([0,3,6]) and Deck.valid([0,1,2]), "Trios naturais")
	expect(Deck.valid([0,1,42]) and Deck.valid([0,3,43]) and Deck.valid([42,43,1]), "Curingas")
	expect(not Deck.valid([0,3,2]) and not Deck.valid([0,0,42]) and not Deck.valid([-1,0,42]), "Trios inválidos")
	var game := table()
	game.players[game.active].hand = [0,3,6,1,2]
	for id in game.players[game.active].hand:
		game.draw_pile.erase(id)
	var reserve: int = game.reserve
	expect(game.must_trade() and not game.trade([12,15,18]), "Troca obrigatória / posse da carta")
	expect(game.trade([0,3,6]) and game.reserve == reserve + 4 and game.discarded == [0,3,6], "Troca válida")
	expect(Deck.value(1) == 6 and Deck.value(5) == 15 and Deck.value(8) == 30, "Reforços por troca progressivos")
	game.draw_pile.clear()
	game.captured = true
	game.phase = Rules.Phase.MANEUVER
	var former: int = game.active
	game.advance()
	expect(game.players[former].hand.size() == 3 and game.draw_pile.size() == 2 and game.discarded.is_empty(), "Reciclagem do baralho")

func test_missions() -> void:
	var game := table()
	var actor: int = game.active
	var rival: int = (actor + 1) % 3
	game.owner.fill(rival)
	for i in 24:
		game.owner[i] = actor
	expect(Objective.met({"kind":"dominion","target":24},actor,game), "Missão territorial")
	expect(Objective.met({"kind":"regions","regions":[0,1],"target":19},actor,game), "Missão regional")
	expect(not Objective.met({"kind":"regions","regions":[0,5],"target":19},actor,game), "Missão regional incompleta")
	game.armies.fill(1)
	expect(not Objective.met({"kind":"garrison","target":17},actor,game), "Missão de guarnição incompleta")
	for i in 17:
		game.armies[i] = 2
	expect(Objective.met({"kind":"garrison","target":17},actor,game), "Missão de guarnição")
	var elimination := {"kind":"eliminate","target":rival}
	expect(not Objective.met(elimination,actor,game), "Missão de eliminação pendente")
	game.players[rival].eliminated_by = (actor + 2) % 3
	expect(Objective.met(elimination,actor,game), "Missão alternativa")
	game.players[rival].eliminated_by = actor
	expect(Objective.met(elimination,actor,game), "Missão de eliminação concluída")
	game.players[actor].mission = elimination
	game.phase = Rules.Phase.MANEUVER
	expect(game.advance() and game.winner == actor and game.phase == Rules.Phase.FINISHED, "Vitória automática")

func test_saves() -> void:
	var game := table()
	game.slot = "9999999999-007"
	game.elapsed = 78.435
	game.phase = Rules.Phase.ATTACK
	var rival: int = (game.active + 1) % 3
	game.owner[0] = game.active
	game.owner[1] = rival
	game.armies[0] = 42
	game.armies[1] = 1
	while game.can_attack(0,1):
		game.attack(0,1)
	expect(Store.save(game) == OK and Store.save(game) == OK, "Salvamento e substituição atômica")
	var name := "%s/%s.mdf" % [Store.DIRECTORY, game.slot]
	var restored = Store.restore(name)
	expect(restored != null, "Recuperação")
	if restored:
		for key in Store.STATE:
			expect(restored.get(key) == game.get(key), "Recuperação de %s" % key)
		expect(restored.random.randi() == game.random.randi(), "Estado do gerador de dados")
		expect(restored.decision_rng.randi() == game.decision_rng.randi(), "Estado do gerador de decisões da IA")
		expect(restored.occupy(restored.pending.min), "Continuação após recarregar ocupação")
		expect(Store.list_games().any(func(item): return item.game.slot == game.slot), "Biblioteca de jogos")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(name))
	expect(Store.restore(name) == null, "Arquivo inexistente")

func test_ai() -> void:
	for n in range(3,7):
		for series in 3:
			var game := table(n, "world" if series == 0 else "missions", "regional" if series == 1 else "dispersa", 208 + n * 323 + series)
			var commander := Commander.new()
			game.decision_rng.seed = 439 + n + series
			var steps := 0
			while game.phase != Rules.Phase.FINISHED and steps < 30000:
				var phase: int = game.phase
				var reserve: int = game.reserve
				var actor: int = game.active
				var former: int = game.army_count(actor)
				var decision: String = commander.step(game)
				match decision:
					"place":
						expect(phase == Rules.Phase.REINFORCE and game.reserve == 0 and game.army_count(actor) == former + reserve, "IA · reforço legal")
					"attack":
						expect(phase == Rules.Phase.ATTACK, "IA · ataque na fase correta")
					"trade":
						expect(phase == Rules.Phase.REINFORCE and game.reserve > reserve, "IA · troca legal")
					"move":
						expect(phase == Rules.Phase.MANEUVER and game.moved, "IA · remanejamento legal")
					"occupy":
						expect(game.pending.is_empty(), "IA · ocupação concluída")
					"advance":
						expect(game.phase != phase or game.active != actor, "IA · avanço válido")
				expect(game.armies.min() >= 1 and game.owner.size() == 42, "IA · estado territorial válido")
				steps += 1
			if game.phase != Rules.Phase.FINISHED:
				print("IMPASSE · territórios ", game.evolution[-1].counts, " · exércitos ", range(n).map(func(i): return game.army_count(i)))
				print("IMPASSE · últimos eventos ", game.events.slice(-10))
			expect(game.phase == Rules.Phase.FINISHED and game.winner >= 0, "IA · campanha completa %d / %d" % [n, series])
			if game.phase == Rules.Phase.FINISHED:
				simulations += 1
				print("IA · %d facções / %s / %s · %d rodadas, %d ações" % [n, game.mode, game.initial, game.round_number, steps])
			actions += steps
