extends RefCounted

const Rules := preload("res://core/match.gd")
const Deck := preload("res://cards/deck.gd")
const Dice := preload("res://combat/dice.gd")
var dice := Dice.new()

func step(game) -> String:
	var difficulty: int = game.players[game.active].difficulty
	match game.phase:
		Rules.Phase.REINFORCE:
			var set_ids := Deck.first_set(game.players[game.active].hand)
			if not set_ids.is_empty() and (difficulty != 2 or game.must_trade() or game.exchanges >= 2 or game.territory_count(game.active) <= 12):
				game.trade(set_ids)
				return "trade"
			if game.reserve > 0:
				var front := get_front(game)
				var best := best_post(game, front, difficulty)
				if difficulty > 0 and game.territory_count(game.active) >= 20 and game.round_number >= 12:
					var plan := plan_siege(game, front)
					if plan.x >= 0:
						best = plan.x
						game.ai_siege = plan.y
				game.place(best, game.reserve)
				return "place"
		Rules.Phase.ATTACK:
			if not game.pending.is_empty():
				var origin: int = game.pending.origin
				var target: int = game.pending.target
				var transfer: int = game.pending.min
				if pressure(game, target) >= pressure(game, origin) or (game.ai_siege == target and pressure(game, target) > 0):
					transfer = game.pending.max
				game.occupy(transfer)
				return "occupy"
			if game.ai_attacks < maxi([7, 22, 42][difficulty], int(game.reinforcements(game.active) * 1.8)):
				var order := best_attack(game, get_front(game), difficulty)
				if order != Vector2i(-1, -1):
					var volume: int = mini(game.armies[order.x] - 1, game.armies[order.y])
					var volley := clampi(floori(volume / 15.0), 1, 20)
					for _roll in volley:
						if not game.can_attack(order.x, order.y):
							break
						game.attack(order.x, order.y)
					game.ai_attacks += 1
					return "attack"
		Rules.Phase.MANEUVER:
			if relocate(game):
				return "move"
	game.advance()
	return "advance"

func get_front(game) -> Array:
	var front := []
	for id in game.owner.size():
		if game.owner[id] == game.active and pressure(game, id) > 0:
			front.append(id)
	return front

func pressure(game, id: int) -> int:
	var threat := 0
	for neighbor in game.atlas.territories[id].adjacent:
		if game.owner[neighbor] != game.active:
			threat = maxi(threat, game.armies[neighbor])
	return threat

func best_post(game, front: Array, difficulty: int) -> int:
	if front.is_empty():
		return game.owner.find(game.active)
	if difficulty == 0:
		return front[game.decision_rng.randi_range(0, front.size() - 1)]
	var best: int = front[0]
	var high := -INF
	for id in front:
		for target in game.atlas.territories[id].adjacent:
			if game.owner[target] == game.active:
				continue
			var score := attack_value(game, id, target, difficulty, game.reserve)
			score += 0.27 * minf(10.0, pressure(game, id) - game.armies[id])
			if score > high:
				high = score
				best = id
	return best

func best_attack(game, front: Array, difficulty: int) -> Vector2i:
	var best := Vector2i(-1, -1)
	var high: float = [0.9, 1.5, 1.68][difficulty]
	for id in front:
		for target in game.atlas.territories[id].adjacent:
			if game.can_attack(id, target):
				var score := attack_value(game, id, target, difficulty)
				if target == game.ai_siege:
					score += 0.35
				if score > high:
					high = score
					best = Vector2i(id, target)
	return best

func attack_value(game, origin: int, target: int, difficulty: int, extra: int = 0) -> float:
	var strength: int = game.armies[origin] - 1 + extra
	var defense: int = game.armies[target]
	if difficulty == 0:
		return float(strength - defense) * 0.6 + game.decision_rng.randf()
	var chance := dice.conquest_probability(mini(strength, 32), mini(defense, 32))
	if strength > 32 or defense > 32:
		# Com três dados por lado, o atacante perde em média 1,71 por baixa rival.
		var expected_cost := (defense - 2) * 1.71 + 0.8
		var uncertainty := maxf(2.6, sqrt(defense) * 1.82)
		chance = 0.5 + 0.5 * tanh((strength - expected_cost) / uncertainty)
	var score := chance * 4.2 - 1.7 - float(defense) / maxf(6.0, strength * 0.9)
	var region: int = game.atlas.territories[target].region
	var controlled := 0
	for id in range(region * 7, region * 7 + 7):
		controlled += int(game.owner[id] == game.active)
	score += 0.13 * controlled
	score += 0.9 if not game.captured else 0.0
	if difficulty == 2:
		if game.region_owner(region) >= 0:
			score += 0.7
		var mission: Dictionary = game.players[game.active].mission
		if (mission.kind == "regions" and region in mission.regions) or (mission.kind == "eliminate" and mission.target == game.owner[target]):
			score += 0.55
		var exits := 0
		for neighbor in game.atlas.territories[target].adjacent:
			exits += int(game.owner[neighbor] != game.active)
		score += 0.13 if exits >= 2 and strength > defense + 3 else 0.0
	return score

func plan_siege(game, front: Array) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_cost := INF
	for origin in front:
		for target in game.atlas.territories[origin].adjacent:
			var defender: int = game.owner[target]
			if defender == game.active:
				continue
			var units: int = game.armies[target]
			var needed := maxf(0.0, units * 1.85 + 4.0 - game.armies[origin])
			var rival_support: int = game.territory_count(defender)
			var cost := needed + minf(15.0, units * 0.06) + rival_support * 5.5
			if cost < best_cost:
				best_cost = cost
				best = Vector2i(origin, target)
	return best

func relocate(game) -> bool:
	if game.moved:
		return false
	var best := Vector2i(-1, -1)
	var high := 0.0
	for origin in game.owner.size():
		for target in game.atlas.territories[origin].adjacent:
			if not game.can_move(origin, target):
				continue
			var score: float = pressure(game, target) - 1.5 * pressure(game, origin) + 0.1 * game.armies[origin]
			if pressure(game, target) > pressure(game, origin) and score > high:
				high = score
				best = Vector2i(origin, target)
	return best.x >= 0 and game.maneuver(best.x, best.y, game.armies[best.x] - 1)
