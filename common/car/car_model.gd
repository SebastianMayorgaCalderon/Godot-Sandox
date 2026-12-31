class_name CarModel
extends Node3D
## How the car looks. The body leans, dips and settles on its suspension while
## the wheels stay on the ground. It never changes how the car drives.
##
## To use another model, keep [code]%Body[/code] and the two front wheels.

@export var car: PlayerCarController

@export_group("Suspension")
## Degrees the body leans for every m/s2 it is pushed.
@export var roll_per_push: float = 0.16     ## To the outside of a curve.
@export var pitch_per_push: float = 0.14    ## Nose up when accelerating, down when braking.
@export var max_lean: float = 7.0           ## In degrees.
@export var stiffness: float = 130.0        ## Higher = the body reacts faster.
@export var damping: float = 9.0            ## Lower = it keeps rocking for longer.
@export var boost_squat: float = 50.0       ## How hard a boost throws the nose up, in degrees per second.

@export_group("Front wheels")
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var max_wheel_angle: float = deg_to_rad(35.0)
@export var wheel_response: float = 12.0    ## Higher = the wheels turn faster.

var _lean: Vector2 = Vector2.ZERO           ## X = pitch, Y = roll, in degrees.
var _lean_velocity: Vector2 = Vector2.ZERO
var _last_velocity: Vector3 = Vector3.ZERO
var _steer: float = 0.0

@onready var _body: Node3D = %Body
@onready var _front_wheels: Array[Node3D] = [%FrontLeftWheel, %FrontRightWheel]


func _ready() -> void:
	if car == null:
		set_physics_process(false)
		return
	car.commands_applied.connect(func(commands: CarCommands) -> void: _steer = commands.steer)
	car.boost_released.connect(func(_level: int, _speed: float) -> void: _lean_velocity.x += boost_squat)
	car.teleported.connect(_settle)


# Runs after the car's own _physics_process, because parents go first.
func _physics_process(delta: float) -> void:
	_lean_body(delta)
	_turn_front_wheels(delta)


## The body is a weight on springs: it goes past its place and swings back.
func _lean_body(delta: float) -> void:
	var push := car.global_basis.inverse() * (car.velocity - _last_velocity) / delta
	_last_velocity = car.velocity

	var target := Vector2(-push.z * pitch_per_push, push.x * roll_per_push).limit_length(max_lean)
	_lean_velocity += ((target - _lean) * stiffness - _lean_velocity * damping) * delta
	_lean += _lean_velocity * delta
	_body.rotation_degrees = Vector3(_lean.x, 0.0, _lean.y)


## While sliding, the front wheels point where the car travels, like a driver
## countersteering.
func _turn_front_wheels(delta: float) -> void:
	var angle := _steer * max_wheel_angle
	if car.is_drifting() and not car.is_spinning():
		angle = -car.get_slip_angle()
	angle = clampf(angle, -max_wheel_angle, max_wheel_angle)
	for wheel in _front_wheels:
		wheel.rotation.y = lerpf(wheel.rotation.y, angle, 1.0 - exp(-wheel_response * delta))


func _settle() -> void:
	_lean = Vector2.ZERO
	_lean_velocity = Vector2.ZERO
	_last_velocity = Vector3.ZERO
