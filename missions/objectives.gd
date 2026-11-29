extends RefCounted

static func deal(player: int, total: int, mode: String, rng: RandomNumberGenerator) -> Dictionary:
	if mode == "world":
		return {"kind": "dominion", "target": 42}
	if mode == "tutorial":
		return {"kind": "dominion", "target": 21 if player == 0 else 29}
	var rolls := [
		{"kind": "regions", "regions": [0, 5], "target": 19},
		{"kind": "regions", "regions": [1, 4], "target": 19},
		{"kind": "regions", "regions": [2, 3], "target": 19},
		{"kind": "regions", "regions": [0, 3], "target": 19},
		{"kind": "dominion", "target": 24},
		{"kind": "garrison", "target": 17},
		{"kind": "eliminate", "target": (player + rng.randi_range(1, total - 1)) % total}
	]
	return rolls[rng.randi_range(0, rolls.size() - 1)]

static func describe(mission: Dictionary, game) -> String:
	match mission.kind:
		"regions":
			return "Controle %s e %s, com pelo menos %d territórios no total." % [
				game.atlas.regions[mission.regions[0]].name, game.atlas.regions[mission.regions[1]].name, mission.target]
		"garrison":
			return "Controle %d territórios com dois ou mais exércitos em cada um." % mission.target
		"eliminate":
			return "Elimine %s. Se outra facção o eliminar, controle 24 territórios." % game.players[mission.target].name
		_:
			return "Controle todos os 42 territórios do atlas." if mission.target == 42 else "Controle %d territórios." % mission.target

static func met(mission: Dictionary, player: int, game) -> bool:
	match mission.kind:
		"regions":
			for region in mission.regions:
				if game.region_owner(region) != player:
					return false
		"eliminate":
			var victor: int = game.players[mission.target].eliminated_by
			return victor == player or (victor >= 0 and game.territory_count(player) >= 24)
		"garrison":
			var held := 0
			for i in game.owner.size():
				if game.owner[i] == player and game.armies[i] >= 2:
					held += 1
			return held >= mission.target
	return game.territory_count(player) >= mission.target
