class_name LightTrails
extends Node3D
## Sense of speed: drifting really fast, the tail lights leave red streaks behind
## and the air flies past the car.
##
## The streaks follow the real path of each light, so they curve with the drift.

@export var car: PlayerCarController
@export var model: CarModel

@export_group("When")
@export_range(0.0, 400.0, 5.0, "suffix:km/h") var min_speed: float = 130.0
@export_range(0.0, 600.0, 5.0, "suffix:km/h") var full_speed: float = 230.0 ## From here they are the longest.
@export var response: float = 7.0            ## Higher = they appear and go away faster.

@export_group("Streaks")
@export var color: Color = Color(1.0, 0.06, 0.04)
@export_range(1.0, 15.0, 0.5, "suffix:m") var length: float = 6.0 ## More would reach the camera.
@export var start_width: float = 0.34        ## Meters, at the light.
@export var end_width: float = 0.5
@export var end_drop: float = 0.35           ## Meters they come down at the end.

@export_group("Air")
## Share of the particles at the lowest speed, from 0 to 1.
@export_range(0.0, 1.0) var fewest_particles: float = 0.35

const MPS_TO_KMH := 3.6

var _strength: float = 0.0                   ## From 0, hidden, to 1.
var _lights: Array[Vector3] = []             ## Their places on the car.
var _paths: Array[PackedVector3Array] = []   ## Of each light, the newest point first.
var _mesh := ImmediateMesh.new()

@onready var _streaks: MeshInstance3D = %Streaks
@onready var _air: GPUParticles3D = %Air


func _ready() -> void:
	_streaks.top_level = true # The streaks stay where the car passed.
	_streaks.global_transform = Transform3D.IDENTITY
	_streaks.mesh = _mesh
	car.teleported.connect(_clear)
	model.vehicle_shown.connect(_find_lights)
	_find_lights()


# Runs after the car's own _physics_process, because parents go first.
func _physics_process(delta: float) -> void:
	_strength = lerpf(_strength, _get_target_strength(), 1.0 - exp(-response * delta))
	_air.emitting = _strength > 0.1
	_air.amount_ratio = lerpf(fewest_particles, 1.0, _strength)
	_air.global_basis = Basis(Vector3.UP, car.get_travel_yaw())
	for i in _lights.size():
		_paths[i].insert(0, car.global_transform * _lights[i])
		_shorten(i)


func _process(_delta: float) -> void:
	_mesh.clear_surfaces()
	var camera := get_viewport().get_camera_3d()
	if _strength < 0.02 or camera == null:
		return
	for path in _paths:
		_draw(path, camera.global_position)


func _get_target_strength() -> float:
	var kmh := absf(car.get_speed()) * MPS_TO_KMH
	if not car.is_drifting() or kmh < min_speed:
		return 0.0
	return lerpf(0.5, 1.0, clampf(inverse_lerp(min_speed, full_speed, kmh), 0.0, 1.0))


func _find_lights() -> void:
	_lights = model.get_rear_lights()
	_clear()


func _clear() -> void:
	_strength = 0.0
	_paths.clear()
	for light in _lights:
		_paths.append(PackedVector3Array())
	_mesh.clear_surfaces()
	_air.restart()
	_air.emitting = false


## Cuts the path exactly at its length, so the end doesn't tremble between frames.
func _shorten(index: int) -> void:
	var path := _paths[index]
	var left := length
	for i in range(1, path.size()):
		var step := path[i].distance_to(path[i - 1])
		if step >= left:
			path[i] = path[i - 1].lerp(path[i], left / step)
			path.resize(i + 1)
			break
		left -= step
	_paths[index] = path


func _draw(path: PackedVector3Array, eye: Vector3) -> void:
	if path.size() < 2:
		return
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i].distance_to(path[i - 1])
	if total < 0.5:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var shown := length * _strength
	var done := 0.0
	for i in path.size():
		if i > 0:
			done += path[i].distance_to(path[i - 1])
		var part := clampf(done / shown, 0.0, 1.0)
		var along := path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]
		var across := along.cross(eye - path[i]).normalized() * lerpf(start_width, end_width, part) * 0.5
		var place := path[i] + Vector3.DOWN * end_drop * part * part
		_mesh.surface_set_color(Color(color, pow(1.0 - part, 1.3) * _strength))
		_mesh.surface_set_uv(Vector2(0.0, part))
		_mesh.surface_add_vertex(place - across)
		_mesh.surface_set_color(Color(color, pow(1.0 - part, 1.3) * _strength))
		_mesh.surface_set_uv(Vector2(1.0, part))
		_mesh.surface_add_vertex(place + across)
	_mesh.surface_end()
