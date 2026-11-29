extends RefCounted

const Rules := preload("res://core/match.gd")
const DIRECTORY := "user://partidas"
const FORMAT := 2
const STATE := ["players", "owner", "armies", "mode", "order", "turn", "round_number", "phase",
	"reserve", "pending", "captured", "moved", "exchanges", "draw_pile", "discarded",
	"events", "evolution", "winner", "started", "finished", "elapsed", "slot", "initial", "ai_siege", "ai_attacks", "animation_speed"]

static func save(game) -> Error:
	var directory := ProjectSettings.globalize_path(DIRECTORY)
	var status := DirAccess.make_dir_recursive_absolute(directory)
	if status != OK:
		return status
	var path := "%s/%s.mdf" % [DIRECTORY, game.slot]
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	var content := {"version": FORMAT, "random": game.random.state, "decision_rng": game.decision_rng.state}
	for key in STATE:
		content[key] = game.get(key)
	file.store_var(content)
	file.flush()
	status = file.get_error()
	file.close()
	if status != OK:
		return status
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path))

static func restore(path: String):
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > 32_000_000:
		return null
	var data: Variant = file.get_var(false)
	if not data is Dictionary or data.get("version") != FORMAT:
		return null
	var game := Rules.new()
	for key in STATE:
		if not data.has(key) or typeof(game.get(key)) != typeof(data[key]):
			return null
	if not validate(data):
		return null
	for key in STATE:
		game.set(key, data[key])
	game.random.state = data.random
	game.decision_rng.state = data.decision_rng
	return game

static func validate(data: Dictionary) -> bool:
	if data.players.size() < 3 or data.players.size() > 6 or data.order.size() != data.players.size() \
		or data.owner.size() != 42 or data.armies.size() != 42 or not data.get("random") is int \
		or not data.get("decision_rng") is int or data.animation_speed < 0.5 or data.animation_speed > 2.0 \
		or data.turn < 0 or data.turn >= data.order.size() or data.phase < 0 or data.phase > 3 \
		or data.reserve < 0 or data.round_number < 1 or not data.slot.replace("-", "").is_valid_int():
		return false
	for i in data.players.size():
		var player: Variant = data.players[i]
		if data.order.count(i) != 1 or not player is Dictionary:
			return false
		if not player.get("name") is String or not player.get("color") is int or not player.get("avatar") is int \
			or not player.get("hand") is Array or not player.get("mission") is Dictionary \
			or not player.get("stats") is Dictionary or not player.get("eliminated_by") is int \
			or not player.get("difficulty") is int or not player.get("ai") is bool:
			return false
		if player.color not in range(6) or player.avatar not in range(6) or player.difficulty not in range(3):
			return false
		if not player.mission.get("kind") is String or not player.mission.get("target") is int:
			return false
		for key in ["attacks", "successful", "lost", "kills", "conquered", "trades"]:
			if not player.stats.get(key) is int:
				return false
		for card in player.hand:
			if not card is int or card not in range(44):
				return false
	for i in 42:
		if not data.owner[i] is int or data.owner[i] < 0 or data.owner[i] >= data.players.size() \
			or not data.armies[i] is int or data.armies[i] < 1:
			return false
	if not data.pending.is_empty():
		for key in ["origin", "target", "min", "max"]:
			if not data.pending.get(key) is int:
				return false
		if data.pending.origin not in range(42) or data.pending.target not in range(42) \
			or data.pending.min < 1 or data.pending.max < data.pending.min:
			return false
	return true

static func list_games(resumable_only: bool = false) -> Array:
	var result := []
	var directory := DirAccess.open(DIRECTORY)
	if not directory:
		return result
	for file in directory.get_files():
		if not file.ends_with(".mdf"):
			continue
		var path := "%s/%s" % [DIRECTORY, file]
		var game = restore(path)
		if game and (not resumable_only or (game.phase != Rules.Phase.FINISHED and game.is_single_player())):
			result.append({"game": game, "modified": FileAccess.get_modified_time(path)})
	result.sort_custom(func(a, b): return a.modified > b.modified or (a.modified == b.modified and a.game.started > b.game.started))
	return result
