class_name ChaseCamera
extends Camera3D
## Follows a car from behind, looking where it travels instead of where it
## faces. During a drift you see the car sideways and still see the road.
##
## Its position and tilt in the car scene are the ones it keeps from the car.

## The player started or stopped looking back.
signal looking_back_changed(is_looking_back: bool)

const SHAKE_FREQUENCY := 9.0

@export var car: PlayerCarController
@export var turn_response: float = 6.0       ## Higher = follows direction changes faster.
@export var slope_response: float = 4.0      ## Higher = tilts faster with the road.

@export_group("Looking back")
@export_range(0.1, 2.0, 0.05, "suffix:s") var look_back_hold_time: float = 0.5 ## R3 must be held this long, so steering by mistake doesn't do it.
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

## Hold R3 to look back, and hold it again to look ahead.
var is_looking_back: bool = false:
	set(value):
		if value == is_looking_back:
			return
		is_looking_back = value
		looking_back_changed.emit(value)

var _look_back_held: float = 0.0   ## Seconds R3 has been held.
var _offset: Vector3
var _tilt: float = 0.0
var _yaw: float = 0.0
var _slope: float = 0.0
var _height_above: float = 0.0  ## Extra meters over its place, left behind by a falling car.
var _last_car_height: float = 0.0
var _shake_time: float = 0.0
## Stays off when going to another track.
static var _is_shake_on: bool = true
var _shake_noise := FastNoiseLite.new()


func _ready() -> void:
	_offset = position
	_tilt = rotation.x
	top_level = true # Stop inheriting the car's rotation.
	_shake_noise.frequency = 1.0
	car.teleported.connect(_snap_behind_car)
	car.started_over.connect(set.bind("is_looking_back", false))
	_snap_behind_car()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_shake"):
		_is_shake_on = not _is_shake_on


# Runs after the car's own _physics_process, because parents go first.
func _physics_process(delta: float) -> void:
	_read_look_back(delta)
	_yaw = lerp_angle(_yaw, _get_target_yaw(), 1.0 - exp(-turn_response * delta))
	_slope = lerpf(_slope, car.get_slope(), 1.0 - exp(-slope_response * delta))
	fov = lerpf(fov, _get_target_fov(), 1.0 - exp(-fov_response * delta))
	_shake_time += delta * SHAKE_FREQUENCY
	_stay_above_fall(delta)
	_place()


## What the rear-view mirror sees from.
func get_mirror_place() -> Transform3D:
	return Transform3D(_get_facing(true), car.global_position + _get_facing(false) * mirror_offset)


## Each long press changes it once, no matter how long it lasts.
func _read_look_back(delta: float) -> void:
	if not Input.is_action_pressed("look_back"):
		_look_back_held = 0.0
		return
	var last_held := _look_back_held
	_look_back_held += delta
	if last_held < look_back_hold_time and _look_back_held >= look_back_hold_time:
		is_looking_back = not is_looking_back


func _get_facing(back: bool) -> Basis:
	if back:
		return Basis(Vector3.UP, _yaw + PI) * Basis(Vector3.RIGHT, -_slope)
	return Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _slope)


func _snap_behind_car() -> void:
	_yaw = _get_target_yaw()
	_slope = car.get_slope()
	_height_above = 0.0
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
	var place := car.global_position + facing * (_offset + _get_shake())
	var look_down := atan2(_height_above, _offset.z)
	global_transform = Transform3D(
			facing * Basis(Vector3.RIGHT, _tilt - look_down), place + Vector3.UP * _height_above)


## Moves the camera a little up, down and sideways, but never turns it.
func _get_shake() -> Vector3:
	if not _is_shake_on:
		return Vector3.ZERO
	var speed := absf(car.get_speed())
	var amount := clampf(inverse_lerp(shake_min_speed, fastest_speed, speed), 0.0, 1.0)
	var push := Vector3(_shake_noise.get_noise_2d(_shake_time, 0.0), _shake_noise.get_noise_2d(_shake_time, 100.0), 0.0)
	return push * amount * shake_distance * shake_strength
