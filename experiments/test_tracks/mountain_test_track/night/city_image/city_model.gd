@tool
extends Node3D
## Only used to take the picture of the city, see bake_city.gd. The game never loads it:
## hundreds of buildings are too much work for something so far away.
## City seen from far away: buildings with lit windows, and the lights of its streets.
## It is always the same one. Its front points to -Z.

const LIGHT_COLORS: Array[Color] = [Color(1.0, 0.72, 0.38), Color(1.0, 0.85, 0.6), Color(0.7, 0.85, 1.0)]
const NEON_COLORS: Array[Color] = [Color(1.0, 0.2, 0.55), Color(0.2, 0.9, 1.0), Color(0.6, 0.35, 1.0)]

@export var building_count: int = 750
@export var street_light_count: int = 2600
@export var city_size: Vector2 = Vector2(2600.0, 1500.0) ## Meters wide and deep.
@export var tallest: float = 380.0

@onready var _buildings: MultiMeshInstance3D = %Buildings
@onready var _street_lights: MultiMeshInstance3D = %StreetLights


func _ready() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 12
	_build_buildings(random)
	_build_street_lights(random)


## Taller towards the center, like a real one.
func _build_buildings(random: RandomNumberGenerator) -> void:
	var buildings := _buildings.multimesh
	buildings.instance_count = building_count
	for i in building_count:
		var place := _pick_place(random)
		var to_center := 1.0 - clampf((place / (city_size * 0.5)).length(), 0.0, 1.0)
		var height := lerpf(18.0, tallest, pow(to_center, 1.8) * random.randf_range(0.25, 1.0)) * random.randf_range(0.7, 1.0)
		var size := Vector3(random.randf_range(22.0, 48.0), height, random.randf_range(22.0, 48.0))
		buildings.set_instance_transform(i, Transform3D(Basis.from_scale(size), Vector3(place.x, height * 0.5, place.y)))
		var colors := NEON_COLORS if random.randf() < 0.12 else LIGHT_COLORS
		buildings.set_instance_color(i, colors[random.randi() % colors.size()])


## In rows, so the streets can be seen.
func _build_street_lights(random: RandomNumberGenerator) -> void:
	var lights := _street_lights.multimesh
	lights.instance_count = street_light_count
	for i in street_light_count:
		var place := _pick_place(random) * 1.25
		if random.randf() < 0.5:
			place.x = snappedf(place.x, 90.0)
		else:
			place.y = snappedf(place.y, 90.0)
		lights.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(place.x, 9.0, place.y)))
		lights.set_instance_color(i, LIGHT_COLORS[0] if random.randf() < 0.8 else LIGHT_COLORS[2])


## X is across the city, and Y is how deep.
func _pick_place(random: RandomNumberGenerator) -> Vector2:
	var angle := random.randf() * TAU
	return Vector2(cos(angle), sin(angle)) * sqrt(random.randf()) * city_size * 0.5
