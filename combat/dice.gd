extends RefCounted

# Distribuição exata das baixas para cada combinação de dados.
const OUTCOMES := {
	Vector2i(1, 1): [15, 21],
	Vector2i(1, 2): [55, 161],
	Vector2i(1, 3): [225, 1071],
	Vector2i(2, 1): [125, 91],
	Vector2i(2, 2): [295, 420, 581],
	Vector2i(2, 3): [979, 1981, 4816],
	Vector2i(3, 1): [855, 441],
	Vector2i(3, 2): [2890, 2611, 2275],
	Vector2i(3, 3): [6420, 10017, 12348, 17871],
}

var cache := {}

static func compare(attacker: Array, defender: Array) -> Dictionary:
	var attack := attacker.duplicate()
	var defense := defender.duplicate()
	attack.sort()
	attack.reverse()
	defense.sort()
	defense.reverse()
	var losses := Vector2i.ZERO
	for i in mini(attack.size(), defense.size()):
		if attack[i] > defense[i]:
			losses.y += 1
		else:
			losses.x += 1
	return {"attack": attack, "defense": defense, "losses": losses}

static func roll(attack: int, defense: int, rng: RandomNumberGenerator) -> Dictionary:
	var sides := [[], []]
	for side in 2:
		for die in [attack, defense][side]:
			sides[side].append(rng.randi_range(1, 6))
	return compare(sides[0], sides[1])

func conquest_probability(attackers: int, defenders: int) -> float:
	if defenders <= 0:
		return 1.0
	if attackers <= 0:
		return 0.0
	var key := Vector2i(attackers, defenders)
	if not cache.has(key):
		var dice := Vector2i(mini(3, attackers), mini(3, defenders))
		var weights: Array = OUTCOMES[dice]
		var total := pow(6, dice.x + dice.y)
		var probability := 0.0
		for losses in weights.size():
			probability += weights[losses] / total * conquest_probability(attackers - losses,
				defenders - (weights.size() - 1 - losses))
		cache[key] = probability
	return cache[key]
