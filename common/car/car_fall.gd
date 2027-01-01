class_name CarFall
extends RigidBody3D
## Moves the car while it falls. On the road the car drives with arcade rules,
## but once its weight goes past an edge, this body takes over with real physics:
## it tips over from the angle it left the road and tumbles down.
##
## The engine is in front, so the car tips sooner nose first, and the nose ends up
## pointing down.

const RAY_ABOVE := 0.5            ## Meters over the car's base where the ray for the ground starts.
const MIN_TIME := 0.1             ## Seconds before it can land, so it doesn't flicker on the edge.

@export var car: PlayerCarController
@export var front_weight: float = 0.9    ## Meters from the middle of the car to its center of mass.
## How strongly the heavy nose drops in the air, in rad/s per second. 0 = it only tips at the edge.
@export var nose_pull: float = 3.0
## How fast it starts to tip, in rad/s, towards the side that goes over first.
@export var edge_tip: float = 1.2
@export var ground_reach: float = 1.2    ## Ground further below than this, in meters, doesn't hold the car.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var max_landing_tilt: float = deg_to_rad(30.0)
@export var give_up_time: float = 4.0    ## Seconds. After this the car is lost, wherever it is.

var _is_active: bool = false
var _time: float = 0.0


func _ready() -> void:
	top_level = true # The car follows this body, not the other way around.
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.4, -front_weight)
	gravity_scale = 0.0 # The car has its own gravity.
	add_collision_exception_with(car)
	stop()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not _is_active:
		return
	state.linear_velocity += Vector3.DOWN * car.gravity * state.step
	var nose := -state.transform.basis.z
	state.angular_velocity += nose.cross(Vector3.DOWN) * nose_pull * state.step


func start(from: Transform3D, moving: Vector3, turning: Vector3) -> void:
	_is_active = true
	_time = 0.0
	global_transform = from
	collision_mask = car.collision_mask
	freeze = false
	linear_velocity = moving
	var outwards := (moving * Vector3(1.0, 0.0, 1.0)).normalized()
	angular_velocity = turning + Vector3.UP.cross(outwards) * edge_tip


func stop() -> void:
	_is_active = false
	freeze = true
	collision_mask = 0


## Call it every physics frame while falling.
func advance(delta: float) -> void:
	_time += delta


func is_active() -> bool:
	return _is_active


## It has been falling or lying somewhere for too long to go on.
func is_lost() -> bool:
	return _is_active and _time > give_up_time


## On its wheels over the road, like after barely clipping an edge.
func has_landed() -> bool:
	return _time > MIN_TIME and global_basis.y.angle_to(Vector3.UP) < max_landing_tilt \
			and is_held_by_ground(global_transform)


## True while there is ground under the center of mass.
func is_held_by_ground(place: Transform3D) -> bool:
	var weight := place * Vector3(0.0, 0.0, -front_weight)
	var ray := PhysicsRayQueryParameters3D.create(
			weight + Vector3.UP * RAY_ABOVE, weight + Vector3.DOWN * ground_reach, car.collision_mask, [car.get_rid(), get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
