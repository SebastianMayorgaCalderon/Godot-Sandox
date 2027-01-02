class_name CarModel
extends Node3D
## How the car looks. The body leans, dips and settles on its suspension while
## the wheels stay on the ground. It never changes how the car drives.
##
## [member vehicle] is any model with its wheels as separate meshes. The names
## tell what they are: "wheel" and "front" steer, "wheel" only rolls, and the
## rest is the body. See the README in the vehicles folder.

## The model was swapped, or shown for the first time.
signal vehicle_shown

const REAR_LIGHTS := "rear light"            ## Part of the name of their material in the pack of vehicles.

@export var car: PlayerCarController

@export_group("Vehicle")
@export var vehicle: PackedScene
@export var vehicle_scale: float = 0.85
## Degrees to turn the model so it faces forward (-Z). The pack faces backwards.
@export var vehicle_turn: float = 180.0

@export_group("Suspension")
## Degrees the body leans for every m/s2 it is pushed.
@export var roll_per_push: float = 0.16     ## To the outside of a curve.
@export var pitch_per_push: float = 0.14    ## Nose up when accelerating, down when braking.
@export var max_lean: float = 7.0           ## In degrees.
@export var stiffness: float = 130.0        ## Higher = the body reacts faster.
@export var damping: float = 9.0            ## Lower = it keeps rocking for longer.

@export_group("Edge")
@export var hanging_lean: float = 9.0       ## Degrees the car leans when one side hangs over an edge.
@export var hanging_response: float = 9.0   ## Higher = it leans faster.

@export_group("Wheels")
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var max_wheel_angle: float = deg_to_rad(35.0)
@export var wheel_response: float = 12.0    ## Higher = the wheels turn faster.

var _lean: Vector2 = Vector2.ZERO           ## X = pitch, Y = roll, in degrees.
var _lean_velocity: Vector2 = Vector2.ZERO
var _hanging: Vector2 = Vector2.ZERO
var _last_velocity: Vector3 = Vector3.ZERO
var _steer: float = 0.0
var _front_wheels: Array[Node3D] = []
var _rear_wheels: Array[Node3D] = []
var _wheel_radius: Dictionary[Node3D, float] = {}

@onready var _body: Node3D = %Body
@onready var _wheels: Node3D = %Wheels


func _ready() -> void:
	show_vehicle(vehicle)
	if car == null:
		set_physics_process(false)
		return
	car.commands_applied.connect(func(commands: CarCommands) -> void: _steer = commands.steer)
	car.teleported.connect(_settle)


# Runs after the car's own _physics_process, because parents go first.
func _physics_process(delta: float) -> void:
	_lean_body(delta)
	_lean_over_edge(delta)
	_turn_front_wheels(delta)
	_roll_wheels(delta)


## Swaps the model. It can be called while driving.
func show_vehicle(new_vehicle: PackedScene) -> void:
	vehicle = new_vehicle
	for part in _body.get_children() + _wheels.get_children():
		part.free()
	_front_wheels.clear()
	_rear_wheels.clear()
	_wheel_radius.clear()
	_settle()
	if vehicle == null:
		return

	var model: Node3D = vehicle.instantiate()
	add_child(model)
	model.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(vehicle_turn)) * vehicle_scale, Vector3.ZERO)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.owner = null
		if mesh.name.containsn("wheel"):
			_add_wheel(mesh)
		else:
			mesh.reparent(_body)
	model.free()
	vehicle_shown.emit()


## The middle of the left and right rear lights, from the car. Models that don't
## name them get two usual places.
func get_rear_lights() -> Array[Vector3]:
	var places: Array[Vector3] = [Vector3(-0.7, 0.85, 2.3), Vector3(0.7, 0.85, 2.3)]
	var boxes: Array[AABB] = []
	boxes.resize(2)
	var has_side: Array[bool] = [false, false]
	for mesh: MeshInstance3D in _body.find_children("*", "MeshInstance3D", true, false):
		var to_body := _body.global_transform.affine_inverse() * mesh.global_transform
		for i in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(i)
			if material == null or not material.resource_name.containsn(REAR_LIGHTS):
				continue
			for vertex: Vector3 in mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				var place := to_body * vertex
				var side := 0 if place.x < 0.0 else 1
				boxes[side] = boxes[side].expand(place) if has_side[side] else AABB(place, Vector3.ZERO)
				has_side[side] = true
	for side in 2:
		if has_side[side]:
			places[side] = boxes[side].get_center()
	return places


## Each wheel hangs from a pivot in its center, so it can steer and roll.
func _add_wheel(mesh: MeshInstance3D) -> void:
	var bounds := global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
	var pivot := Node3D.new()
	_wheels.add_child(pivot)
	pivot.position = bounds.get_center()
	_wheel_radius[pivot] = bounds.size.y / 2.0
	if mesh.name.containsn("front"):
		_front_wheels.append(pivot)
	else:
		_rear_wheels.append(pivot)
	mesh.reparent(pivot)


## The body is a weight on springs: it goes past its place and swings back.
func _lean_body(delta: float) -> void:
	var push := car.global_basis.inverse() * (car.velocity - _last_velocity) / delta
	_last_velocity = car.velocity

	var target := Vector2(-push.z * pitch_per_push, push.x * roll_per_push).limit_length(max_lean)
	_lean_velocity += ((target - _lean) * stiffness - _lean_velocity * damping) * delta
	_lean += _lean_velocity * delta
	_body.rotation_degrees = Vector3(_lean.x, 0.0, _lean.y)


## The whole car leans, wheels included, as a warning that it is about to go over.
func _lean_over_edge(delta: float) -> void:
	_hanging = _hanging.lerp(car.get_hanging_side(), 1.0 - exp(-hanging_response * delta))
	rotation_degrees = Vector3(_hanging.y, 0.0, -_hanging.x) * hanging_lean


## While sliding, the front wheels point where the car travels, like a driver
## countersteering.
func _turn_front_wheels(delta: float) -> void:
	var angle := _steer * max_wheel_angle
	if car.is_drifting() and not car.is_spinning():
		angle = -car.get_slip_angle()
	angle = clampf(angle, -max_wheel_angle, max_wheel_angle)
	for wheel in _front_wheels:
		wheel.rotation.y = lerpf(wheel.rotation.y, angle, 1.0 - exp(-wheel_response * delta))


## The handbrake locks the rear wheels, so they only roll when gripping.
func _roll_wheels(delta: float) -> void:
	var distance := -car.velocity.dot(car.global_basis.z) * delta
	for wheel: Node3D in _wheel_radius:
		if car.is_drifting() and wheel in _rear_wheels:
			continue
		wheel.rotation.x = wrapf(wheel.rotation.x - distance / _wheel_radius[wheel], -PI, PI)


func _settle() -> void:
	_lean = Vector2.ZERO
	_lean_velocity = Vector2.ZERO
	_hanging = Vector2.ZERO
	rotation = Vector3.ZERO
	_last_velocity = Vector3.ZERO
	_body.rotation = Vector3.ZERO
