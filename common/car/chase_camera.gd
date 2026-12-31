class_name ChaseCamera
extends Camera3D
## Follows a car from behind, looking where it travels instead of where it
## faces. During a drift you see the car sideways and still see the road.
##
## Its position in the car scene is the distance it keeps from the car.

@export var car: PlayerCarController
@export var turn_response: float = 6.0       ## Higher = follows direction changes faster.

var _offset: Vector3
var _yaw: float = 0.0


func _ready() -> void:
	_offset = position
	top_level = true # Stop inheriting the car's rotation.
	car.teleported.connect(_snap_behind_car)
	_snap_behind_car()


# Runs after the car's own _physics_process, because parents go first.
func _physics_process(delta: float) -> void:
	_yaw = lerp_angle(_yaw, _get_target_yaw(), 1.0 - exp(-turn_response * delta))
	_place()


func _snap_behind_car() -> void:
	_yaw = _get_target_yaw()
	_place()


## Normal reverse keeps the camera behind the car. After half a spin it keeps
## looking down the road, and turns around once the car has slowed down.
func _get_target_yaw() -> float:
	return car.get_travel_yaw() + (PI if car.is_sliding_backwards() else 0.0)


func _place() -> void:
	var facing := Basis(Vector3.UP, _yaw)
	global_transform = Transform3D(facing, car.global_position + facing * _offset)
