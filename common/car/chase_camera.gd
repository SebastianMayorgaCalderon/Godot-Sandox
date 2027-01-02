class_name ChaseCamera
extends Camera3D
## Follows a car from behind, looking where it travels instead of where it
## faces. During a drift you see the car sideways and still see the road.
##
## Its position and tilt in the car scene are the ones it keeps from the car.

## The player started or stopped looking back.
signal looking_back_changed(is_looking_back: bool)

const SHAKE_FREQUENCY := 9.0
const SOLID_LAYERS := 1 | 2        ## Ground and scenery. The camera doesn't go through them when looking around.
const WALL_GAP := 0.5              ## Meters it stays away from them.

@export var car: PlayerCarController
@export var turn_response: float = 6.0       ## Higher = follows direction changes faster.
@export var slope_response: float = 4.0      ## Higher = tilts faster with the road.

@export_group("Looking around")
## How far the right stick moves the camera around the car. It always comes back by itself.
@export_range(0.0, 80.0, 1.0, "radians_as_degrees") var look_side_angle: float = deg_to_rad(45.0)
## More than this and the camera would touch the ground.
@export_range(0.0, 15.0, 1.0, "radians_as_degrees") var look_up_angle: float = deg_to_rad(10.0)
@export_range(0.0, 40.0, 1.0, "radians_as_degrees") var look_down_angle: float = deg_to_rad(20.0)
@export var look_response: float = 7.0       ## Higher = follows the stick faster.

@export_group("Looking back")
@export var mirror_offset: Vector3 = Vector3(0.0, 1.5, 2.6) ## Where the mirror sees from. Behind the car, so it doesn't see itself.

@export_group("Falling")
## How fast it goes down after a falling car. Lower = it stays above, looking down at it.
@export var fall_response: float = 7.0

@export_group("Sense of speed")
## The view opens as the car goes faster, from the first angle to the last one.
@export_range(30.0, 130.0, 1.0, "suffix:°") var still_fov: float = 65.0
@export_range(30.0, 130.0, 1.0, "suffix:°") var fastest_fov: float = 110.0
@export var fastest_speed: float = 140.0     ## Speed with the widest view. 140 m/s = 504 km/h
@export var fov_response: float = 3.0        ## Higher = opens and closes faster.

@export_group("Shake")
## 0 turns it off. It makes some people dizzy, so V turns it off while playing too.
@export_range(0.0, 2.0, 0.1) var shake_strength: float = 1.0
@export var shake_min_speed: float = 61.1    ## Slower than this there is no shake. 61.1 m/s = 220 km/h
@export var shake_distance: float = 0.05     ## Meters it moves at the fastest speed.
## Meters it moves after hitting a wall: a scrape, a hard hit and a head-on.
@export var hit_distances: Array[float] = [0.12, 0.5, 1.2]
@export var hit_time: float = 0.45           ## Seconds the shake of a hit lasts.

## Only while R3 is held.
var is_looking_back: bool = false:
	set(value):
		if value == is_looking_back:
			return
		is_looking_back = value
		looking_back_changed.emit(value)

var _look: Vector2                 ## Angles added by the right stick. + = left and up.
var _offset: Vector3
var _tilt: float = 0.0
var _yaw: float = 0.0
var _slope: float = 0.0
var _height_above: float = 0.0  ## Extra meters over its place, left behind by a falling car.
var _last_car_height: float = 0.0
var _shake_time: float = 0.0
var _hit_shake: float = 0.0        ## Meters, when the last hit happened.
var _hit_time_left: float = 0.0
## V turns off what makes some people dizzy: the shake, and the blur of [SpeedScreen].
## Stays off when going to another track.
static var _is_shake_on: bool = true
var _shake_noise := FastNoiseLite.new()


func _ready() -> void:
	_offset = position
	_tilt = rotation.x
	top_level = true # Stop inheriting the car's rotation.
	_shake_noise.frequency = 1.0
	car.teleported.connect(_snap_behind_car)
	car.wall_hit_judged.connect(_on_wall_hit_judged)
	_snap_behind_car()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_shake"):
		_is_shake_on = not _is_shake_on


# Runs after the car's own _physics_process, because parents go first.
func _physics_process(delta: float) -> void:
	is_looking_back = Input.is_action_pressed("look_back")
	_look = _look.lerp(_get_target_look(), 1.0 - exp(-look_response * delta))
	_yaw = lerp_angle(_yaw, _get_target_yaw(), 1.0 - exp(-turn_response * delta))
	_slope = lerpf(_slope, car.get_slope(), 1.0 - exp(-slope_response * delta))
	fov = lerpf(fov, _get_target_fov(), 1.0 - exp(-fov_response * delta))
	_shake_time += delta * SHAKE_FREQUENCY * (1.0 + 2.0 * _get_hit_part())
	_hit_time_left = maxf(_hit_time_left - delta, 0.0)
	_stay_above_fall(delta)
	_place()


static func is_shake_on() -> bool:
	return _is_shake_on


## What the rear-view mirror sees from.
func get_mirror_place() -> Transform3D:
	return Transform3D(_get_facing(true), car.global_position + _get_facing(false) * mirror_offset)


func _get_target_look() -> Vector2:
	var stick := Input.get_vector("look_left", "look_right", "look_down", "look_up")
	return Vector2(-stick.x * look_side_angle, stick.y * (look_up_angle if stick.y > 0.0 else look_down_angle))


func _get_facing(back: bool) -> Basis:
	if back:
		return Basis(Vector3.UP, _yaw + PI) * Basis(Vector3.RIGHT, -_slope)
	return Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _slope)


func _snap_behind_car() -> void:
	_yaw = _get_target_yaw()
	_slope = car.get_slope()
	_height_above = 0.0
	_hit_time_left = 0.0
	_last_car_height = car.global_position.y
	fov = _get_target_fov()
	_place()


## Normal reverse keeps the camera behind the car. After half a spin it keeps
## looking down the road, and turns around once the car has slowed down.
func _get_target_yaw() -> float:
	return car.get_travel_yaw() + (PI if car.is_sliding_backwards() else 0.0)


func _get_target_fov() -> float:
	var amount := clampf(absf(car.get_speed()) / fastest_speed, 0.0, 1.0)
	return lerpf(still_fov, fastest_fov, amount)


func _stay_above_fall(delta: float) -> void:
	var height := car.global_position.y
	if car.is_falling():
		_height_above += maxf(_last_car_height - height, 0.0)
	_height_above *= exp(-fall_response * delta)
	_last_car_height = height


func _place() -> void:
	var facing := _get_facing(is_looking_back)
	facing = Basis(Vector3.UP, _look.x) * facing * Basis(Vector3.RIGHT, _look.y)
	var place := car.global_position + facing * (_offset + _get_shake())
	var look_down := atan2(_height_above, _offset.z)
	global_transform = Transform3D(
			facing * Basis(Vector3.RIGHT, _tilt - look_down), _avoid_walls(place) + Vector3.UP * _height_above)


## Comes closer to the car if looking around would put it inside the mountain.
func _avoid_walls(place: Vector3) -> Vector3:
	if _look.length() < 0.01:
		return place
	var from := car.global_position + Vector3.UP * 1.5
	var away := from.direction_to(place)
	var query := PhysicsRayQueryParameters3D.create(from, place + away * WALL_GAP, SOLID_LAYERS, [car.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position - away * WALL_GAP if hit else place


## Moves the camera a little up, down and sideways, but never turns it.
func _get_shake() -> Vector3:
	if not _is_shake_on:
		return Vector3.ZERO
	var speed := absf(car.get_speed())
	var amount := clampf(inverse_lerp(shake_min_speed, fastest_speed, speed), 0.0, 1.0)
	var push := Vector3(_shake_noise.get_noise_2d(_shake_time, 0.0), _shake_noise.get_noise_2d(_shake_time, 100.0), 0.0)
	var hit_part := _get_hit_part()
	return push * (amount * shake_distance + _hit_shake * hit_part * hit_part) * shake_strength


## From 1, when it has just hit a wall, to 0.
func _get_hit_part() -> float:
	return _hit_time_left / hit_time


func _on_wall_hit_judged(kind: WallHits.Kind) -> void:
	_hit_shake = hit_distances[kind - 1]
	_hit_time_left = hit_time
