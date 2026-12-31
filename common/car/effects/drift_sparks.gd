class_name DriftSparks
extends Node3D
## Sparks from the rear wheels while the car slides. Their color is the drift
## level, and higher levels throw more of them.
##
## They travel with the car: left on the road, a fast car would only drop loose
## groups of them. Every [GPUParticles3D] child is one wheel. They share their materials.

@export var car: PlayerCarController
@export_range(0.0, 45.0, 1.0, "radians_as_degrees") var min_slip_angle: float = deg_to_rad(8.0)
## Share of the sparks used by each level, from 0 to 1. The first value is for level 0.
@export var level_amounts: Array[float] = [0.3, 0.45, 0.6, 0.8, 1.0]

var _wheels: Array[GPUParticles3D] = []


func _ready() -> void:
	for child in get_children():
		_wheels.append(child as GPUParticles3D)
	car.drift_level_changed.connect(_show_level)
	car.teleported.connect(_clear)
	_show_level(0)


# Runs after the car's own _physics_process, because parents go first.
func _physics_process(_delta: float) -> void:
	var is_sliding := car.is_drifting() and absf(car.get_slip_angle()) >= min_slip_angle
	var travelling := Basis(Vector3.UP, car.get_travel_yaw())
	for wheel in _wheels:
		wheel.emitting = is_sliding and car.is_on_floor()
		wheel.global_basis = travelling # Sparks fly back along the path, not behind the car.


func _show_level(level: int) -> void:
	for wheel in _wheels:
		wheel.amount_ratio = level_amounts[level]
		(wheel.process_material as ParticleProcessMaterial).color = DriftPalette.get_level_color(level)


## Sparks already in the air don't follow the car to its new place.
func _clear() -> void:
	for wheel in _wheels:
		wheel.restart()
		wheel.emitting = false
