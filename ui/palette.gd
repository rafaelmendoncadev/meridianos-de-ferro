extends RefCounted

const BG := Color("#09141f")
const PANEL := Color("#101f2b")
const EDGE := Color("#36505d")
const TEXT := Color("#f1e5d1")
const MUTED := Color("#adbdc0")
const GOLD := Color("#e9bd89")
const TEAL := Color("#84d6cb")
const MAIN := preload("res://assets/fonts/Interface.ttf")
const MONO := preload("res://assets/fonts/GridMono.ttf")
const SERIF := preload("res://assets/fonts/AtlasSerif.ttf")
const COLORS := [Color("#d77868"), Color("#edba67"), Color("#7eb89b"), Color("#56b9c6"), Color("#ac91d4"), Color("#535863")]
const SAFE := [Color("#e88346"), Color("#f0d35a"), Color("#52af92"), Color("#6dccf1"), Color("#d895ca"), Color("#535863")]
const COLOR_NAMES := ["Vermelho", "Amarelo", "Verde", "Azul-ciano", "Roxo", "Preto"]
const FACTIONS := ["Frota Carmesim", "Casa Dourada", "Ordem Verde", "Liga Ciano", "Vanguarda Violeta", "Guarda Obsidiana"]
const AVATARS := ["✦", "◆", "▲", "✚", "☰", "◎"]

static func faction(index: int, accessible: bool = false) -> Color:
	return SAFE[index] if accessible else COLORS[index]

static func box(fill: Color, border: Color, radius: int = 4, line: int = 1) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = fill
	result.border_color = border
	result.set_border_width_all(line)
	result.set_corner_radius_all(radius)
	result.set_content_margin_all(8.0)
	return result
