extends RefCounted

const Atlas := preload("res://board/atlas.gd")
const Dice := preload("res://combat/dice.gd")
const Deck := preload("res://cards/deck.gd")
const Objectives := preload("res://missions/objectives.gd")

enum Phase { REINFORCE, ATTACK, MANEUVER, FINISHED }

var atlas := Atlas.new()
var random := RandomNumberGenerator.new()
var decision_rng := RandomNumberGenerator.new()
var ai_attacks := 0
var ai_siege := -1
var animation_speed := 1.0
var players: Array = []
var owner: Array = []
var armies: Array = []
var mode := "missions"
var order: Array = []
var turn := 0
var active: int:
	get: return order[turn] if not order.is_empty() else 0
var round_number := 1
var phase := Phase.REINFORCE
var reserve := 0
var pending := {}
var captured := false
var moved := false
var exchanges := 0
var draw_pile: Array = []
var discarded: Array = []
var events: Array = []
var evolution: Array = []
var winner := -1
var started := 0
var finished := 0
var elapsed := 0.0
var slot := ""
var initial := "dispersa"

func setup(participants: Array, condition: String, distribution: String, seed_value: int = -1) -> void:
	if seed_value < 0:
		random.randomize()
	else:
		random.seed = seed_value
	decision_rng.seed = random.seed ^ 734630766
	mode = condition
	initial = distribution
	started = int(Time.get_unix_time_from_system())
	slot = "%d-%d-%d" % [started, random.randi_range(100000, 999999), Time.get_ticks_usec()]
	order = Deck.shuffled(range(participants.size()), random) if mode != "tutorial" else range(participants.size())
	for index in participants.size():
		var player: Dictionary = participants[index].duplicate(true)
		player.merge({"hand": [], "mission": Objectives.deal(index, participants.size(), mode, random),
			"eliminated_by": -1, "stats": {"attacks": 0, "successful": 0, "lost": 0, "kills": 0, "conquered": 0, "trades": 0}})
		players.append(player)
	owner.resize(atlas.territories.size())
	armies.resize(owner.size())
	var assignment := range(owner.size())
	if distribution == "dispersa":
		assignment = Deck.shuffled(assignment, random)
	elif distribution == "regional":
		var groups := Deck.shuffled(range(atlas.regions.size()), random)
		assignment.clear()
		for group in groups:
			assignment.append_array(Deck.shuffled(range(group * 7, (group + 1) * 7), random))
	for index in assignment.size():
		var player_index := index % players.size()
		if distribution == "regional":
			player_index = int(float(index * players.size()) / assignment.size())
		owner[assignment[index]] = order[player_index]
		armies[assignment[index]] = 2
	if mode == "tutorial":
		armies[0] = 5
		armies[1] = 1
		players[0].hand = [3, 15]
	var excluded: Array = [3, 15, 18] if mode == "tutorial" else []
	draw_pile = Deck.shuffled(range(44).filter(func(id): return id not in excluded), random)
	if mode == "tutorial":
		draw_pile.append(18)
	record_round()
	begin_turn()

func is_single_player() -> bool:
	return players.filter(func(player): return not player.ai).size() == 1

func territory_count(player: int) -> int:
	return owner.count(player)

func army_count(player: int) -> int:
	var total := 0
	for i in owner.size():
		if owner[i] == player:
			total += armies[i]
	return total

func region_owner(region: int) -> int:
	var candidate: int = owner[region * 7]
	for i in range(region * 7 + 1, (region + 1) * 7):
		if owner[i] != candidate:
			return -1
	return candidate

func reinforcements(player: int) -> int:
	var total := maxi(3, int(territory_count(player) / 3.0))
	for i in atlas.regions.size():
		if region_owner(i) == player:
			total += atlas.regions[i].bonus
	return total

func begin_turn() -> void:
	phase = Phase.REINFORCE
	ai_attacks = 0
	ai_siege = -1
	reserve = reinforcements(active)
	captured = false
	moved = false
	pending = {}
	log_event("%s recebeu %d reforços." % [players[active].name, reserve], active)

func must_trade() -> bool:
	return players[active].hand.size() >= 5 and not Deck.first_set(players[active].hand).is_empty()

func trade(ids: Array) -> bool:
	if phase != Phase.REINFORCE or not Deck.valid(ids):
		return false
	var player: Dictionary = players[active]
	for id in ids:
		if id not in player.hand:
			return false
	for id in ids:
		player.hand.erase(id)
		discarded.append(id)
	var gain := Deck.value(exchanges)
	exchanges += 1
	reserve += gain
	player.stats.trades += 1
	log_event("%s trocou cartas por %d reforços." % [player.name, gain], active)
	return true

func place(id: int, amount: int = 1) -> bool:
	if phase != Phase.REINFORCE or not atlas.valid(id) or owner[id] != active or amount < 1 or amount > reserve:
		return false
	armies[id] += amount
	reserve -= amount
	return true

func can_attack(origin: int, target: int) -> bool:
	return phase == Phase.ATTACK and pending.is_empty() and atlas.adjacent(origin, target) \
		and owner[origin] == active and owner[target] != active and armies[origin] >= 2

func attack(origin: int, target: int, dice_count: int = 3, defense_count: int = 3) -> Dictionary:
	if not can_attack(origin, target) or dice_count < 1 or defense_count < 1:
		return {}
	var defending: int = owner[target]
	var result := Dice.roll(mini(dice_count, mini(3, armies[origin] - 1)),
		mini(defense_count, mini(3, armies[target])), random)
	var losses: Vector2i = result.losses
	armies[origin] -= losses.x
	armies[target] -= losses.y
	players[active].stats.attacks += 1
	players[active].stats.successful += int(losses.y > losses.x)
	players[active].stats.kills += losses.y
	players[active].stats.lost += losses.x
	players[defending].stats.kills += losses.x
	players[defending].stats.lost += losses.y
	result["captured"] = armies[target] == 0
	if result.captured:
		capture(origin, target, defending, result.attack.size())
	return result

func capture(origin: int, target: int, defending: int, dice_rolled: int) -> void:
	owner[target] = active
	var mandatory := mini(dice_rolled, armies[origin] - 1)
	armies[origin] -= mandatory
	armies[target] = mandatory
	pending = {"origin": origin, "target": target, "min": mandatory, "max": mandatory + armies[origin] - 1}
	captured = true
	players[active].stats.conquered += 1
	log_event("%s conquistou %s." % [players[active].name, atlas.territories[target].name], active)
	if territory_count(defending) == 0:
		players[defending].eliminated_by = active
		players[active].hand.append_array(players[defending].hand)
		players[defending].hand.clear()
		log_event("%s eliminou %s." % [players[active].name, players[defending].name], active)

func occupy(total: int) -> bool:
	if pending.is_empty() or total < pending.min or total > pending.max:
		return false
	var extra: int = total - pending.min
	armies[pending.origin] -= extra
	armies[pending.target] += extra
	pending = {}
	return true

func can_move(origin: int, target: int) -> bool:
	return phase == Phase.MANEUVER and not moved and atlas.adjacent(origin, target) \
		and owner[origin] == active and owner[target] == active and armies[origin] > 1

func maneuver(origin: int, target: int, amount: int) -> bool:
	if not can_move(origin, target) or amount < 1 or amount >= armies[origin]:
		return false
	armies[origin] -= amount
	armies[target] += amount
	moved = true
	log_event("%s transferiu %d exércitos para %s." % [players[active].name, amount, atlas.territories[target].name], active)
	return true

func advance() -> bool:
	match phase:
		Phase.REINFORCE:
			if reserve != 0 or must_trade():
				return false
			phase = Phase.ATTACK
		Phase.ATTACK:
			if not pending.is_empty():
				return false
			phase = Phase.MANEUVER
		Phase.MANEUVER:
			end_turn()
		_:
			return false
	return true

func end_turn() -> void:
	if captured:
		if draw_pile.is_empty():
			draw_pile = Deck.shuffled(discarded, random)
			discarded.clear()
		if not draw_pile.is_empty():
			players[active].hand.append(draw_pile.pop_back())
			log_event("%s recebeu uma carta por conquistar território." % players[active].name, active)
	if territory_count(active) == owner.size() or Objectives.met(players[active].mission, active, self):
		winner = active
		finished = int(Time.get_unix_time_from_system())
		phase = Phase.FINISHED
		log_event("%s venceu a partida." % players[active].name, active)
		record_round()
		return
	while true:
		turn = (turn + 1) % order.size()
		if turn == 0:
			round_number += 1
			record_round()
		if players[active].eliminated_by < 0:
			break
	begin_turn()

func record_round() -> void:
	var snapshot := {"round": round_number, "counts": []}
	for i in players.size():
		snapshot.counts.append(territory_count(i))
	evolution.append(snapshot)

func log_event(message: String, player: int) -> void:
	events.append({"round": round_number, "player": player, "text": message})
