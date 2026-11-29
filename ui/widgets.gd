extends RefCounted

const P := preload("res://ui/palette.gd")
var text_scale := 1.0

func place(parent: Control, node: Control, bounds: Rect2) -> Control:
	parent.add_child(node)
	node.position = bounds.position
	node.size = bounds.size
	return node

func label(parent: Control, bounds: Rect2, value: String, points: int = 16,
		color: Color = P.TEXT, face: Font = P.MAIN, alignment: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var result := Label.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.clip_text = true
	result.text = value
	result.horizontal_alignment = alignment
	result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	result.add_theme_font_override("font", face)
	result.add_theme_font_size_override("font_size", roundi(points * text_scale))
	result.add_theme_color_override("font_color", color)
	place(parent, result, bounds)
	return result

func paragraph(parent: Control, bounds: Rect2, value: String, points: int = 16, color: Color = P.MUTED) -> Label:
	var result := label(parent, bounds, value, points, color)
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return result

func button(parent: Control, bounds: Rect2, value: String, action: Callable, style: String = "", points: int = 16) -> Button:
	var result := Button.new()
	result.text = value
	result.clip_text = true
	result.focus_mode = Control.FOCUS_ALL
	result.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var bright := style == "primary"
	var background := Color("#dbac7b") if bright else Color("#172c38")
	var boundary := Color("#eed2a7") if bright else Color("#3d5662")
	var ink := Color("#201b18") if bright else P.TEXT
	var normal := P.box(background, boundary)
	normal.border_width_bottom = 3
	normal.shadow_color = Color("#0000004a")
	normal.shadow_size = 3
	normal.shadow_offset = Vector2(0, 2)
	result.add_theme_stylebox_override("normal", normal)
	result.add_theme_stylebox_override("hover", P.box(background.lightened(0.17), P.GOLD))
	result.add_theme_stylebox_override("pressed", P.box(background.darkened(0.20), P.GOLD))
	result.add_theme_stylebox_override("disabled", P.box(Color("#15222c"), Color("#2c414c")))
	result.add_theme_stylebox_override("focus", P.box(Color.TRANSPARENT, P.TEAL, 4, 2))
	result.add_theme_font_override("font", P.MAIN)
	result.add_theme_font_size_override("font_size", roundi(points * text_scale))
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		result.add_theme_color_override(state, ink)
	result.add_theme_color_override("font_disabled_color", Color("#74868b"))
	if action.is_valid():
		result.pressed.connect(action)
	place(parent, result, bounds)
	return result

func panel(parent: Control, bounds: Rect2, fill: Color = P.PANEL, border: Color = P.EDGE) -> Panel:
	var result := Panel.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_stylebox_override("panel", P.box(fill, border))
	place(parent, result, bounds)
	return result

func line(parent: Control, pos: Vector2, width: float, color: Color = P.EDGE) -> void:
	panel(parent, Rect2(pos, Vector2(width, 1)), color, color)

func choice(parent: Control, bounds: Rect2, options: Array, selected: int = 0) -> OptionButton:
	var result := OptionButton.new()
	result.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	result.add_theme_font_override("font", P.MAIN)
	result.add_theme_font_size_override("font_size", roundi(15 * text_scale))
	for entry in options:
		result.add_item(str(entry))
	result.select(selected)
	for state in ["normal", "hover", "pressed", "disabled"]:
		result.add_theme_stylebox_override(state, P.box(Color("#192b37"), P.EDGE if state == "normal" else P.GOLD))
	result.get_popup().add_theme_stylebox_override("panel", P.box(P.PANEL, P.EDGE))
	place(parent, result, bounds)
	return result

func input(parent: Control, bounds: Rect2, value: String) -> LineEdit:
	var result := LineEdit.new()
	result.text = value
	result.max_length = 25
	result.add_theme_font_override("font", P.MAIN)
	result.add_theme_font_size_override("font_size", roundi(15 * text_scale))
	result.add_theme_stylebox_override("normal", P.box(Color("#112531"), P.EDGE))
	result.add_theme_stylebox_override("focus", P.box(Color("#182f3c"), P.GOLD))
	place(parent, result, bounds)
	return result

func slider(parent: Control, bounds: Rect2, low: float, high: float, initial: float, step: float = 1) -> HSlider:
	var result := HSlider.new()
	result.min_value = low
	result.max_value = high
	result.step = step
	result.value = initial
	result.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	result.add_theme_stylebox_override("slider", P.box(Color("#263d48"), P.EDGE, 2))
	result.add_theme_stylebox_override("grabber_area", P.box(Color("#9e7955"), Color("#c09568"), 2))
	place(parent, result, bounds)
	return result

func icon(parent: Control, bounds: Rect2) -> void:
	var mark := TextureRect.new()
	mark.texture = preload("res://assets/compass.svg")
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(parent, mark, bounds)
