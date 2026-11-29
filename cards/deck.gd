extends RefCounted

const SYMBOLS := ["Âncora", "Farol", "Vela", "Curinga"]
const ICONS := ["⚓", "◆", "▲", "✦"]

static func shuffled(values: Array, rng: RandomNumberGenerator) -> Array:
	var result := values.duplicate()
	for i in range(result.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var item: Variant = result[i]
		result[i] = result[j]
		result[j] = item
	return result

static func symbol(id: int) -> int:
	return 3 if id >= 42 else id % 3

static func valid(ids: Array) -> bool:
	if ids.size() != 3 or ids[0] == ids[1] or ids[1] == ids[2] or ids[0] == ids[2]:
		return false
	var used := {}
	var regular := 0
	for id in ids:
		if not id is int or id < 0 or id >= 44:
			return false
		var kind := symbol(id)
		if kind != 3:
			used[kind] = true
			regular += 1
	return used.size() <= 1 or used.size() == regular

static func first_set(hand: Array) -> Array:
	for i in hand.size():
		for j in range(i + 1, hand.size()):
			for k in range(j + 1, hand.size()):
				var candidate := [hand[i], hand[j], hand[k]]
				if valid(candidate):
					return candidate
	return []

static func value(exchange_count: int) -> int:
	return [4, 6, 8, 10, 12, 15][exchange_count] if exchange_count < 6 else mini(30, 20 + (exchange_count - 6) * 5)
