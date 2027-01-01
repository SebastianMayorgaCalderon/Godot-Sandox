@tool
class_name RoadLights
extends Node3D
## What makes a road visible at night: lamps on one side, and reflectors on the posts,
## on the lines and on the rock.

const LAMP_HEIGHT := 9.0
const LAMP_ARM := 4.5                     ## Meters from the rock to the lamp.
const RED := Color(1.0, 0.12, 0.08)
const WHITE := Color(1.0, 0.97, 0.9)
const ORANGE := Color(1.0, 0.4, 0.08)
const YELLOW := Color(1.0, 0.7, 0.1)

@export var lamp_spacing: int = 12        ## Road sections between two lamps.
@export var lamp_color: Color = Color(0.78, 0.95, 0.88)
@export var lamp_energy: float = 26.0
@export var lamp_range: float = 34.0
@export var lamp_visible_distance: float = 420.0 ## Further lamps only show their bulb.

@onready var _poles: MultiMeshInstance3D = %Poles
@onready var _bulbs: MultiMeshInstance3D = %Bulbs
@onready var _halos: MultiMeshInstance3D = %Halos
@onready var _reflectors: MultiMeshInstance3D = %Reflectors
@onready var _lamps: Node3D = %Lamps


## The track calls it. [param edge] is how far from the center the posts are.
func place(centers: PackedVector3Array, rights: PackedVector3Array, road_width: float, edge: float) -> void:
	_place_lamps(centers, rights, road_width * 0.5)
	_place_reflectors(centers, rights, road_width * 0.5, edge)


func _place_lamps(centers: PackedVector3Array, rights: PackedVector3Array, half_width: float) -> void:
	for lamp in _lamps.get_children():
		lamp.free()
	var sections := range(0, centers.size(), lamp_spacing)
	_poles.multimesh.instance_count = sections.size() * 2
	_bulbs.multimesh.instance_count = sections.size()
	_halos.multimesh.instance_count = sections.size() * 2
	for i in sections.size():
		var right := rights[sections[i]]
		var base := centers[sections[i]] - right * (half_width + 0.3)
		var facing := Basis(right, Vector3.UP, right.cross(Vector3.UP))
		var bulb := base + right * LAMP_ARM + Vector3.UP * (LAMP_HEIGHT - 0.25)
		_poles.multimesh.set_instance_transform(i * 2, Transform3D(
				facing * Basis.from_scale(Vector3(0.25, LAMP_HEIGHT, 0.25)), base + Vector3.UP * LAMP_HEIGHT * 0.5))
		_poles.multimesh.set_instance_transform(i * 2 + 1, Transform3D(
				facing * Basis.from_scale(Vector3(LAMP_ARM, 0.18, 0.2)), base + right * LAMP_ARM * 0.5 + Vector3.UP * LAMP_HEIGHT))
		_bulbs.multimesh.set_instance_transform(i, Transform3D(facing, bulb))
		_halos.multimesh.set_instance_transform(i * 2, Transform3D(Basis.from_scale(Vector3.ONE * 4.5), bulb + Vector3.DOWN * 0.2))
		_halos.multimesh.set_instance_color(i * 2, lamp_color)
		# A small warning light on the wall, halfway to the next lamp.
		var between := mini(sections[i] + lamp_spacing / 2, centers.size() - 1)
		_halos.multimesh.set_instance_transform(i * 2 + 1, Transform3D(Basis.from_scale(Vector3.ONE * 1.5), centers[between] - rights[between] * half_width + Vector3.UP * 1.35))
		_halos.multimesh.set_instance_color(i * 2 + 1, ORANGE)
		_lamps.add_child(_make_lamp(bulb))


func _make_lamp(place: Vector3) -> SpotLight3D:
	var lamp := SpotLight3D.new()
	lamp.position = place
	lamp.rotation.x = -PI * 0.5
	lamp.light_color = lamp_color
	lamp.light_energy = lamp_energy
	lamp.spot_range = lamp_range
	lamp.spot_angle = 68.0
	lamp.spot_attenuation = 0.8
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = lamp_visible_distance * 0.8
	lamp.distance_fade_length = lamp_visible_distance * 0.2
	return lamp


## Red on the side of the drop, white on the side of the rock, and yellow between lanes.
func _place_reflectors(centers: PackedVector3Array, rights: PackedVector3Array, half_width: float, edge: float) -> void:
	var places: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i in centers.size():
		var facing := Basis(rights[i], Vector3.UP, rights[i].cross(Vector3.UP))
		if i % 3 == 0:
			places.append(Transform3D(facing * Basis.from_scale(Vector3(0.34, 0.4, 0.3)), centers[i] + rights[i] * edge + Vector3.UP * 0.85))
			colors.append(RED)
			places.append(Transform3D(facing * Basis.from_scale(Vector3(0.12, 0.35, 0.2)), centers[i] - rights[i] * (half_width - 0.14) + Vector3.UP * 0.8))
			colors.append(WHITE)
		if i % 2 == 0:
			places.append(Transform3D(facing * Basis.from_scale(Vector3(0.22, 0.05, 0.14)), centers[i] + Vector3.UP * 0.03))
			colors.append(YELLOW)
			for side: float in [-1.0, 1.0]:
				places.append(Transform3D(facing * Basis.from_scale(Vector3(0.2, 0.05, 0.14)),
						centers[i] + rights[i] * side * (half_width - 0.55) + Vector3.UP * 0.03))
				colors.append(WHITE if side < 0.0 else RED)
	_reflectors.multimesh.instance_count = places.size()
	for i in places.size():
		_reflectors.multimesh.set_instance_transform(i, places[i])
		_reflectors.multimesh.set_instance_color(i, colors[i])
