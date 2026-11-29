extends RefCounted

const P := preload("res://ui/palette.gd")
var app
var seat_count := 3
var local := false
var mode := 0
var distribution := 0
var speed := 1
var seats: Array = []

func open(is_local: bool) -> void:
	local = is_local
	seat_count = 3 if local else 4
	mode = 0
	distribution = 0
	speed = 1
	seats.clear()
	for i in 6:
		seats.append({"name": P.FACTIONS[i], "ai": i >= (3 if local else 1), "color": i, "avatar": i, "difficulty": 1})
	draw()

func draw() -> void:
	var w = app.widgets
	var r: Callable = app.rect
	var sheet: Control = app.modal("Preparar campanha", Vector2(920, 641))
	w.label(sheet, r.call(24, 83, 872, 30), "Personalize a mesa e escolha como vencer a campanha.", 16, P.MUTED)
	var fields := [
		["Participantes", ["3 facções", "4 facções", "5 facções", "6 facções"], seat_count - 3],
		["Condição de vitória", ["Objetivos secretos", "Conquista mundial"], mode],
		["Distribuição inicial", ["Dispersa", "Por regiões"], distribution],
		["Animações", ["0,75×", "1×", "1,5×", "2×"], speed],
	]
	for i in fields.size():
		var x := 24 + i * 221
		w.label(sheet, r.call(x, 126, 200, 26), fields[i][0], 14, P.GOLD)
		var option: OptionButton = w.choice(sheet, r.call(x, 157, 210, 37), fields[i][1], fields[i][2])
		option.item_selected.connect(func(index): change_option(i, index))
	w.line(sheet, Vector2(24, 216), 872)
	var headers := [["NOME", 34], ["CONTROLE", 287], ["COR", 442], ["AVATAR", 589], ["NÍVEL DA IA", 718]]
	for header in headers:
		w.label(sheet, r.call(header[1], 225, 143, 24), header[0], 11, P.MUTED, P.MONO)
	for i in seat_count:
		var y := 253 + i * 46
		var seat: Dictionary = seats[i]
		var name_field: LineEdit = w.input(sheet, r.call(24, y, 249, 37), seat.name)
		name_field.text_changed.connect(func(value): seat.name = value)
		var controller: OptionButton = w.choice(sheet, r.call(283, y, 147, 37), ["Humano", "IA"], int(seat.ai))
		controller.item_selected.connect(func(index):
			seat.ai = index == 1
			draw())
		var color: OptionButton = w.choice(sheet, r.call(440, y, 139, 37), P.COLOR_NAMES, seat.color)
		color.item_selected.connect(func(index): seat.color = index)
		var avatar: OptionButton = w.choice(sheet, r.call(589, y, 112, 37), ["Estrela", "Losango", "Vela", "Cruz", "Faixas", "Alvo"], seat.avatar)
		avatar.item_selected.connect(func(index): seat.avatar = index)
		var difficulty: OptionButton = w.choice(sheet, r.call(711, y, 184, 37), ["Fácil", "Normal", "Difícil"], seat.difficulty)
		difficulty.disabled = not seat.ai
		difficulty.item_selected.connect(func(index): seat.difficulty = index)
	w.line(sheet, Vector2(24, 536), 872)
	var error: Label = w.label(sheet, r.call(24, 548, 590, 64), "", 15, Color("#f3ab92"))
	w.button(sheet, r.call(649, 552, 245, 58), "Iniciar campanha", func():
		var participants: Array = seats.slice(0, seat_count).duplicate(true)
		var humans: int = participants.filter(func(seat): return not seat.ai).size()
		var colors := {}
		for seat in participants:
			seat.name = seat.name.strip_edges()
			if seat.name.is_empty():
				error.text = "Preencha o nome de todos os participantes."
				return
			colors[seat.color] = true
		if colors.size() != seat_count:
			error.text = "Escolha uma cor diferente para cada participante."
		elif humans < (2 if local else 1):
			error.text = "Escolha pelo menos %d participante(s) humano(s)." % (2 if local else 1)
		else:
			app.settings.speed = [0.75, 1.0, 1.5, 2.0][speed]
			app.start_game(participants, ["missions", "world"][mode], ["dispersa", "regional"][distribution]), "primary", 18)


func change_option(field: int, index: int) -> void:
	match field:
		0:
			seat_count = index + 3
			draw()
		1:
			mode = index
		2:
			distribution = index
		3:
			speed = index
