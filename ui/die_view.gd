extends Control

var value := 1
var tint := Color("#f1d8ac")
var rolling := false
var awaiting := true
var ticks := 0.0

const PIPS := {
	1:[4], 2:[0,8], 3:[0,4,8], 4:[0,2,6,8], 5:[0,2,4,6,8], 6:[0,2,3,5,6,8]
}
# Cada face define sua normal e os eixos locais horizontal e vertical.
const FACES := [
	[Vector3.BACK, Vector3.RIGHT, Vector3.DOWN],
	[Vector3.FORWARD, Vector3.LEFT, Vector3.DOWN],
	[Vector3.RIGHT, Vector3.FORWARD, Vector3.DOWN],
	[Vector3.LEFT, Vector3.BACK, Vector3.DOWN],
	[Vector3.UP, Vector3.RIGHT, Vector3.BACK],
	[Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD],
]
const DEFAULT_ROTATION := Vector3(-0.39, 0.49, -0.12)

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	if rolling:
		ticks += delta
		queue_redraw()

func project(point: Vector3) -> Vector2:
	return size * 0.5 + Vector2(point.x, point.y) * 18.9

func _draw() -> void:
	var spin := DEFAULT_ROTATION
	if rolling:
		spin += Vector3(9.6, 13.4, 5.9) * (ticks + get_index() * 0.05)
	var rotation := Basis.from_euler(spin)
	draw_ellipse_shadow()
	var visible_faces := []
	for i in FACES.size():
		var normal: Vector3 = rotation * FACES[i][0]
		if normal.z > 0.055:
			visible_faces.append([normal.z, i])
	visible_faces.sort_custom(func(a, b): return a[0] < b[0])
	var numbers := [value, 7-value]
	for n in [1, 2, 3]:
		if n not in numbers:
			numbers.append_array([n, 7-n])
	for entry in visible_faces:
		draw_face(rotation, entry[1], numbers[entry[1]])

func draw_ellipse_shadow() -> void:
	draw_set_transform(size * 0.5 + Vector2(2, 23), 0.0, Vector2(1.0, 0.37))
	draw_circle(Vector2.ZERO, 24.0, Color("#0610199c"), true, -1, true)
	draw_set_transform(Vector2.ZERO)

func draw_face(rotation: Basis, index: int, number: int) -> void:
	var normal: Vector3 = FACES[index][0]
	var right: Vector3 = FACES[index][1]
	var down: Vector3 = FACES[index][2]
	var light := (rotation * normal).dot(Vector3(-0.40, -0.65, 0.75).normalized())
	var surface := tint.darkened(clampf(0.48 - light * 0.40, 0.0, 0.78))
	if awaiting:
		surface = Color(surface.darkened(0.56), 0.70)
	var corners := PackedVector2Array()
	for corner in [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]:
		corners.append(project(rotation * (normal + right * corner.x + down * corner.y)))
	draw_colored_polygon(corners, surface)
	corners.append(corners[0])
	draw_polyline(corners, surface.lightened(0.34), 0.9, true)
	if awaiting:
		return
	for i in PIPS[number]:
		var local: Vector3 = normal + right * (-0.58 + (i % 3) * 0.58) + down * (-0.58 + floori(i / 3.0) * 0.58)
		var circle := PackedVector2Array()
		for vertex in 16:
			var radians := TAU * vertex / 16.0
			circle.append(project(rotation * (local + 0.17 * (right * cos(radians) + down * sin(radians)))))
		draw_colored_polygon(circle, surface.darkened(0.72))
