extends RefCounted

var territories: Array = []
var regions: Array = []
var routes: Array = []
var bounds: Vector2

func _init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://board/atlas.json"))
	bounds = point(data.size)
	territories = data.territories
	regions = data.regions
	routes = data.routes
	for territory in territories:
		territory.id = int(territory.id)
		territory.region = int(territory.region)
		territory.center = point(territory.center)
		territory.polygon = shape(territory.polygon)
		territory.adjacent = territory.adjacent.map(func(id): return int(id))
	for region in regions:
		region.mark = point(region.mark)
		region.coast = shape(region.coast)
		region.color = Color(region.color)
		region.bonus = int(region.bonus)
	for route in routes:
		route[0] = int(route[0])
		route[1] = int(route[1])

func adjacent(origin: int, destination: int) -> bool:
	return valid(origin) and destination in territories[origin].adjacent

func valid(id: int) -> bool:
	return id >= 0 and id < territories.size()

static func point(coordinates: Array) -> Vector2:
	return Vector2(coordinates[0], coordinates[1])

static func shape(points: Array) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	for coordinates in points:
		polygon.append(point(coordinates))
	return polygon
