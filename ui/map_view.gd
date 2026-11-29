extends Control

signal territory_clicked(id: int, bulk: bool)
signal territory_hovered(id: int)
signal zoom_changed(percent: int)

const Palette := preload("res://ui/palette.gd")
const Rules := preload("res://core/match.gd")

var atlas
var game
var preview := false
var effects := true
var high_quality := true
var accessible := false
var text_scale := 1.0
var selected := -1
var hovered := -1
var targets: Array = []
var zoom := 1.0
var pan := Vector2.ZERO
var drag := false
var flashed := -1
var flash_time := 0.0
var flash_from := Color.WHITE
var motion_time := 0.0
var motion_duration := 1.0
var motion_path := Vector2i.ZERO
var motion_color := Color.WHITE
var ocean := ColorRect.new()

func _ready() -> void:
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	ocean.mouse_filter = MOUSE_FILTER_IGNORE
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://ui/ocean.gdshader")
	ocean.material = shader
	add_child(ocean)
	ocean.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ocean.show_behind_parent = true
	mouse_exited.connect(func():
		if not drag:
			set_hover(-1))
	resized.connect(queue_redraw)

func set_effects(enabled: bool, speed: float, quality: bool) -> void:
	effects = enabled
	high_quality = quality
	ocean.material.set_shader_parameter("high_quality", quality)
	ocean.material.set_shader_parameter("effects", enabled)
	ocean.material.set_shader_parameter("rate", speed)
	queue_redraw()

func map_transform() -> Transform2D:
	var fit: float = minf(size.x / atlas.bounds.x, size.y / atlas.bounds.y)
	var scale_factor := fit * zoom * (1.05 if preview else 1.0)
	var origin: Vector2 = (size - atlas.bounds * scale_factor) * 0.5 + pan
	return Transform2D(0.0, Vector2.ONE * scale_factor, 0.0, origin)

func set_zoom(next: float, center: Vector2 = Vector2.INF) -> void:
	if center == Vector2.INF:
		center = size * 0.5
	var original := map_transform().affine_inverse() * center
	zoom = clampf(next, 1.0, 2.6)
	pan += center - map_transform() * original
	clamp_pan()
	zoom_changed.emit(roundi(zoom * 100))
	queue_redraw()

func clamp_pan() -> void:
	var limit := (size * (zoom - 1.0) * 0.66).max(Vector2.ZERO)
	pan = pan.clamp(-limit, limit)

func reset_view() -> void:
	zoom = 1.0
	pan = Vector2.ZERO
	zoom_changed.emit(100)
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if not atlas or preview:
		return
	if event is InputEventMouseMotion:
		if drag:
			pan += event.relative
			clamp_pan()
			queue_redraw()
		else:
			set_hover(at_position(event.position))
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT:
				drag = event.pressed
				accept_event()
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					var factor := 1.13 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.13
					set_zoom(zoom * factor, event.position)
					accept_event()
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					territory_clicked.emit(at_position(event.position), event.shift_pressed)
					accept_event()

func at_position(position_on_control: Vector2) -> int:
	var point: Vector2 = map_transform().affine_inverse() * position_on_control
	for territory in atlas.territories:
		if Geometry2D.is_point_in_polygon(point, territory.polygon):
			return territory.id
	return -1

func set_hover(id: int) -> void:
	if hovered != id:
		hovered = id
		territory_hovered.emit(id)
		queue_redraw()

func animate(id: int, before: Color, speed: float) -> void:
	if effects:
		flashed = id
		flash_from = before
		flash_time = 0.8 / speed
		set_process(true)

func animate_movement(origin: int, target: int, color: Color, speed: float) -> void:
	if effects:
		motion_path = Vector2i(origin, target)
		motion_color = color.lightened(0.36)
		motion_duration = 0.56 / speed
		motion_time = motion_duration
		set_process(true)

func _process(delta: float) -> void:
	if flash_time > 0 or motion_time > 0:
		flash_time = maxf(0.0, flash_time - delta)
		motion_time = maxf(0.0, motion_time - delta)
		queue_redraw()
	else:
		set_process(false)

func draw_movement() -> void:
	if motion_time <= 0:
		return
	var start: Vector2 = atlas.territories[motion_path.x].center + Vector2(0, 5)
	var end: Vector2 = atlas.territories[motion_path.y].center + Vector2(0, 5)
	var progress := smoothstep(0.0, 1.0, 1.0 - motion_time / motion_duration)
	var token := start.lerp(end, progress)
	var alpha := clampf(motion_time / motion_duration * 4.0, 0.0, 1.0)
	draw_line(start.lerp(end, maxf(0.0, progress - 0.23)), token, Color(motion_color, alpha * 0.72), 2.4, true)
	draw_circle(token, 5.0, Color(motion_color, alpha), true, -1.0, true)
	draw_arc(token, 8.4, 0, TAU, 20, Color(motion_color, alpha * 0.48), 1.0, true)

func _draw() -> void:
	if not atlas:
		return
	draw_grid()
	draw_set_transform_matrix(map_transform())
	draw_routes()
	draw_shores()
	for territory in atlas.territories:
		draw_territory(territory)
	if not preview:
		draw_targets()
		for territory in atlas.territories:
			draw_marker(territory)
		for region in atlas.regions:
			draw_region_mark(region)
		draw_movement()
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_compass(Vector2(size.x - 52, size.y - 62), 24.0)
	draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), Color("#47606d"), false, 1.0)

func draw_grid() -> void:
	var grid := Color("#7ab0c431")
	for i in range(1, 12):
		var x := i * size.x / 12.0
		draw_line(Vector2(x, 0), Vector2(x, size.y), grid, 0.8)
		draw_string(Palette.MONO, Vector2(x + 4, 18), "%03d°" % (i * 30), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#9cb2b878"))
	for i in range(1, 7):
		var y := i * size.y / 7.0
		draw_line(Vector2(0, y), Vector2(size.x, y), grid, 0.8)
		draw_string(Palette.MONO, Vector2(7, y - 5), "%02d°" % (90 - i * 15), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#9cb2b878"))

func draw_routes() -> void:
	for route in atlas.routes:
		var a: Vector2 = atlas.territories[route[0]].center
		var b: Vector2 = atlas.territories[route[1]].center
		var control: Vector2 = (a + b) / 2.0 + (b - a).orthogonal().normalized() * minf(36, a.distance_to(b) * 0.19)
		var steps := maxi(8, int(a.distance_to(b) / 6.0))
		for i in range(0, steps, 2):
			var from := a.bezier_interpolate(control, control, b, float(i) / steps)
			var to := a.bezier_interpolate(control, control, b, float(i + 1) / steps)
			draw_line(from, to, Color("#b2cfccad"), 1.15, true)

func draw_shores() -> void:
	for region in atlas.regions:
		var coast: PackedVector2Array = region.coast
		draw_colored_polygon(shifted(coast, Vector2(2, 7)), Color("#08111c"))
		outline(shifted(coast, Vector2(1, 6)), region.color.darkened(0.45), 2.0)
		outline(coast, region.color.lightened(0.16), 3.6)

func draw_territory(territory: Dictionary) -> void:
	var id: int = territory.id
	var region: Dictionary = atlas.regions[territory.region]
	var color := Palette.faction(game.players[game.owner[id]].color, accessible) if game else Color(region.color)
	var marked := id == selected or id == hovered or id in targets
	var fill := color.darkened(0.31 if not preview else 0.54)
	if marked:
		fill = fill.lightened(0.17)
	if flash_time > 0.0 and flashed == id:
		fill = fill.lerp(flash_from, clampf(flash_time, 0.0, 1.0))
	draw_colored_polygon(territory.polygon, fill)
	if high_quality:
		var tint := Color(color.lightened(0.20), 0.22)
		for i in territory.polygon.size():
			var a: Vector2 = territory.polygon[i]
			var b: Vector2 = territory.polygon[(i + 1) % territory.polygon.size()]
			if a.distance_to(b) > 2.0 and a.y + b.y < territory.center.y * 2.0:
				draw_line(a.lerp(territory.center, 0.07), b.lerp(territory.center, 0.07), tint, 1.45, true)
	outline(territory.polygon, Color("#0d1b28"), 2.6)
	outline(territory.polygon, Color(color.lightened(0.5), 0.68), 0.95)

func draw_marker(territory: Dictionary) -> void:
	var id: int = territory.id
	var point: Vector2 = territory.center + Vector2(0, 6)
	var font_size := roundi(11.0 * text_scale)
	var tag: String = territory.name.to_upper()
	var width := Palette.MONO.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var text_origin := point + Vector2(-width / 2, -15)
	draw_string_outline(Palette.MONO, text_origin, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color("#101e28"))
	draw_string(Palette.MONO, text_origin, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#fbf1df"))
	if not game:
		return
	var color := Palette.faction(game.players[game.owner[id]].color, accessible)
	draw_circle(point + Vector2(0, 2), 11.7, Color("#030a1088"), true, -1, true)
	draw_circle(point, 11.6, Color("#0a1722"), true, -1, true)
	draw_arc(point, 11.4, 0, TAU, 28, color.lightened(0.36), 1.2, true)
	var count: String = str(game.armies[id])
	var font := roundi(12 * text_scale) if count.length() <= 2 else roundi(9 * text_scale)
	var text_width := Palette.MONO.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, font).x
	draw_string(Palette.MONO, point + Vector2(-text_width / 2, 4), count, HORIZONTAL_ALIGNMENT_LEFT, -1, font, Palette.TEXT)
	if accessible:
		draw_string(Palette.MAIN, point + Vector2(14, 4), str(game.owner[id] + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Palette.TEXT)

func draw_targets() -> void:
	for id in targets:
		outline(atlas.territories[id].polygon, Color("#ffe3a9"), 2.3)
		var start: Vector2 = atlas.territories[selected].center
		var end: Vector2 = atlas.territories[id].center
		var axis := (end - start).normalized()
		var tip := start.lerp(end, 0.68)
		draw_line(start + axis * 15, tip, Color("#ffe3a9bb"), 2.0, true)
		draw_colored_polygon(PackedVector2Array([tip, tip - axis.rotated(0.5) * 10, tip - axis.rotated(-0.5) * 10]), Palette.GOLD)
	if hovered >= 0:
		outline(atlas.territories[hovered].polygon, Color("#e9f5f0"), 1.8)
	if selected >= 0:
		outline(atlas.territories[selected].polygon, Color("#fbefe0"), 3.2)
		if effects:
			outline(atlas.territories[selected].polygon, Color("#fff2d555"), 6.0)

func draw_region_mark(region: Dictionary) -> void:
	var point: Vector2 = region.mark
	var title: String = region.name.to_upper()
	var width := Palette.MONO.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_rounded_tag(point, width + 39, region.color)
	draw_string(Palette.MONO, point + Vector2(9, 3), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Palette.TEXT)
	draw_string(Palette.MONO, point + Vector2(width + 17, 3), "+%d" % region.bonus, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, region.color)

func draw_rounded_tag(point: Vector2, width: float, color: Color) -> void:
	draw_rect(Rect2(point - Vector2(0, 12), Vector2(width, 21)), Color("#0b1a26"))
	draw_rect(Rect2(point - Vector2(0, 12), Vector2(width, 21)), Color(color, 0.55), false, 1.0)

func draw_compass(point: Vector2, radius: float) -> void:
	var color := Color("#c5af8e9c")
	draw_arc(point, radius, 0, TAU, 56, color, 0.8, true)
	draw_arc(point, radius * 0.72, 0, TAU, 40, Color(color, 0.24), 0.8, true)
	for i in 8:
		var direction := Vector2.UP.rotated(i * TAU / 8.0)
		var offset := radius * (0.91 if i % 2 == 0 else 0.66)
		draw_line(point + direction * offset, point + direction * radius * 1.13, color, 1.0, true)
	draw_colored_polygon(PackedVector2Array([point + Vector2(0,-16), point + Vector2(4,0), point + Vector2(0,16), point + Vector2(-4,0)]), color)
	draw_string(Palette.MONO, point + Vector2(-3, -31), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, color)

func outline(polygon: PackedVector2Array, color: Color, weight: float) -> void:
	var edge := polygon.duplicate()
	edge.append(edge[0])
	draw_polyline(edge, color, weight, true)

func shifted(polygon: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in polygon:
		result.append(point + offset)
	return result
