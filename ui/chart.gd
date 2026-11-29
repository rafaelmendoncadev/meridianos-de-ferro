extends Control

const P := preload("res://ui/palette.gd")
var game
var accessible := false

func _draw() -> void:
	if not game:
		return
	var start := Vector2(28, 14)
	var measure := size - Vector2(45, 40)
	for tick in [0, 14, 28, 42]:
		var y: float = start.y + measure.y * (1.0 - tick / 42.0)
		draw_line(Vector2(start.x, y), Vector2(start.x + measure.x, y), P.EDGE, 1.0)
		draw_string(P.MONO, Vector2(4, y + 4), str(tick), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, P.MUTED)
	var rows: Array = game.evolution
	var gap := measure.x / maxi(1, rows.size() - 1)
	for index in game.players.size():
		var color := P.faction(game.players[index].color, accessible).lightened(0.12)
		var points := PackedVector2Array()
		for i in rows.size():
			var y: float = measure.y * (1.0 - rows[i].counts[index] / 42.0)
			points.append(start + Vector2(i * gap, y))
		if points.size() > 1:
			draw_polyline(points, color, 2.4, true)
		if not points.is_empty():
			draw_circle(points[-1], 3.8, color, true, -1, true)
	draw_string(P.MONO, Vector2(start.x, size.y - 5), "RODADA 1", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, P.MUTED)
	draw_string(P.MONO, Vector2(size.x - 82, size.y - 5), "RODADA %d" % game.round_number, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, P.MUTED)
