class_name TireSmoke
extends Node3D
## Smoke from the rear wheels while the car slides. It trails behind the car at
## any speed: left on the road, a fast camera would pass it before it is seen.
## It fades close to the camera, so it never covers the view.
##
## Every [GPUParticles3D] child is one wheel.

@export var car: PlayerCarController
@export_range(0.0, 45.0, 1.0, "radians_as_degrees") var min_slip_angle: float = deg_to_rad(8.0)
@export var min_speed: float = 5.0           ## In m/s. Slower than this there is no smoke.

var _wheels: Array[GPUParticles3D] = []


func _ready() -> void:
	for child in get_children():
		_wheels.append(child as GPUParticles3D)
	car.teleported.connect(_clear)


# Runs after the car's own _physics_process, because parents go first.
func _physics_process(_delta: float) -> void:
	var is_sliding := absf(car.get_slip_angle()) >= min_slip_angle and absf(car.get_speed()) >= min_speed
	var travelling := Basis(Vector3.UP, car.get_travel_yaw())
	for wheel in _wheels:
		wheel.emitting = is_sliding and car.is_touching_ground()
		wheel.global_basis = travelling


func _clear() -> void:
	for wheel in _wheels:
		wheel.restart()
		wheel.emitting = false
