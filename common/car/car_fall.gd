class_name CarFall
extends RigidBody3D
## Decides when the car goes over an edge, and moves it while it falls.
##
## With some wheels hanging it can still be driven. Its weight decides: once the
## center of mass is past the edge it falls, but a player who pulls back towards
## the road gets a little more reach to save it.
##
## Then this body takes over with real physics. Slow cars tip over the edge, and
## fast ones fly off in an arc. The engine is in front, so the nose leads the way
## down, like the tip of a dart. Its mass is the one of a muscle car.

const RAY_ABOVE := 0.5            ## Meters over the car's base where the ray for the ground starts.
const WHEELS: Array[Vector3] = [
	Vector3(-0.8, 0.0, -1.5), Vector3(0.8, 0.0, -1.5), Vector3(-0.8, 0.0, 1.5), Vector3(0.8, 0.0, 1.5),
]
const PULL_NEEDED := 0.3          ## Of 1. How much of what the player does has to go towards the road.
const AIR := 0.6                  ## Half the density of the air, in kg/m3.
## Drag area of each side of a car, in m2: the sides, the roof and floor, and the nose and tail.
const DRAG_AREAS := Vector3(5.0, 9.0, 0.8)
const MIN_TIME := 0.1             ## Seconds before it can land, so it doesn't flicker on the edge.

@export var car: PlayerCarController
@export var front_weight: float = 0.3    ## Meters from the middle of the car to its center of mass. 0.3 = 60% in front.
## Meters past the edge where pulling back towards the road still saves the car.
@export var save_reach: float = 0.7
## How strongly the nose turns to where the car flies, in rad/s per second, at [member nose_pull_speed].
@export var nose_pull: float = 3.0
@export var nose_drop: float = 18.0       ## Higher = the nose points further below where the car flies.
@export var nose_pull_speed: float = 30.0 ## m/s. Slower than this it pulls less.
## How fast it starts to tip, in rad/s, towards the side that goes over first.
@export var edge_tip: float = 0.8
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
	var flying := state.linear_velocity
	# The air slows down the sides with more area the most, and light cars more than heavy ones.
	var facing := state.transform.basis
	var through_air := facing.inverse() * flying
	var drag := facing * (through_air * through_air.abs() * DRAG_AREAS) * AIR / mass
	state.linear_velocity += (Vector3.DOWN * car.gravity - drag) * state.step

	var pull := nose_pull * clampf(flying.length() / nose_pull_speed, 0.0, 1.0)
	var nose_target := (flying + Vector3.DOWN * nose_drop).normalized()
	state.angular_velocity += (-facing.z).cross(nose_target) * pull * state.step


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


## Which side of the car hangs in the air, from -1 to 1. X = right, Y = back. Zero on the road.
func get_hanging_side(place: Transform3D) -> Vector2:
	var side := Vector2.ZERO
	for wheel in WHEELS:
		if not _has_ground_below(place * wheel):
			side += Vector2(signf(wheel.x), signf(wheel.z)) * 0.5
	return side


## False when the car goes over. [param pull] is where the player tries to take it, up to 1 long.
func can_stay(place: Transform3D, pull: Vector3) -> bool:
	if is_held_by_ground(place):
		return true
	var side := get_hanging_side(place)
	var to_road := -(place.basis * Vector3(side.x, 0.0, side.y)).normalized()
	return pull.dot(to_road) > PULL_NEEDED and _has_ground_below(_get_weight_place(place) + to_road * save_reach)


## True while there is ground under the center of mass.
func is_held_by_ground(place: Transform3D) -> bool:
	return _has_ground_below(_get_weight_place(place))


func _get_weight_place(place: Transform3D) -> Vector3:
	return place * Vector3(0.0, 0.0, -front_weight)


func _has_ground_below(point: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(
			point + Vector3.UP * RAY_ABOVE, point + Vector3.DOWN * ground_reach, car.collision_mask, [car.get_rid(), get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
