class_name TrackProgress
extends Node
## Where a car is on the track: its lap, how far into it, and if it is going the
## wrong way. It only listens to the car, so rivals can have one too.
##
## It follows the center line of the track. Without one, like on the flat plane,
## it does nothing.

## Emitted every physics frame on a track with a line. [param lap] starts at 1.
## [param lap_distance] is in meters and is negative before crossing the start
## for the first time. [param side_distance] is how far the car is from the line.
signal progress_updated(lap: int, lap_distance: float, side_distance: float)

signal wrong_way_changed(is_wrong_way: bool)

## The race started over, and with it the lap and the distance.
signal restarted

## A car this far under the road is already falling.
const FALLING_DEPTH := 1.5
const DIRECTION_STEP := 1.0 ## Meters between the points that tell where the track goes.

@export var car: PlayerCarController
@export var wrong_way_min_speed: float = 5.0 ## m/s. Backing off a wall slowly is not going the wrong way.
@export var wrong_way_delay: float = 1.0     ## Seconds going the wrong way before saying it.

## Points in the direction of the race. The track sets it.
var line: Path3D:
	set(value):
		line = value
		_restart()

## Meters from the start where the race ends. The track sets it. Negative = at the end of the line.
var finish_distance: float = -1.0

## Meters from the center line to where a car can still drive. The track sets it.
var half_width: float = INF

var _offset: float = 0.0           ## Closest point of the line, in meters from its first point.
var _travelled: float = 0.0        ## Like the offset, but keeps counting after a lap and goes down in reverse.
var _side_distance: float = 0.0
var _wrong_way_time: float = 0.0
var _is_wrong_way: bool = false


func _ready() -> void:
	car.started_over.connect(_restart)


func _physics_process(delta: float) -> void:
	if line == null:
		return
	var last_offset := _offset
	_find_place()
	_travelled += _get_step(last_offset, _offset)
	_update_wrong_way(delta)
	progress_updated.emit(get_lap(), get_lap_distance(), _side_distance)


## Meters to the finish, or to the end of the lap on a circuit.
func get_remaining() -> float:
	var end := finish_distance if finish_distance >= 0.0 and not is_circuit() else get_length()
	return clampf(end - get_lap_distance(), 0.0, end)


## Meters from the start, adding up every lap. The car with more is ahead.
func get_travelled() -> float:
	return _travelled


## Going back over the start takes the lap away, so crossing it twice doesn't give one for free.
func get_lap() -> int:
	return maxi(floori(_travelled / get_length()) + 1, 1) if is_circuit() else 1


func get_lap_distance() -> float:
	return _travelled - (get_lap() - 1) * get_length() if is_circuit() else _travelled


## Meters travelled when the car last had this distance of the track behind it.
## On a circuit there is one on every lap.
func get_last_pass(distance: float) -> float:
	if not is_circuit():
		return distance if distance <= _travelled else -INF
	return distance + floorf((_travelled - distance) / get_length()) * get_length()


func get_length() -> float:
	return line.curve.get_baked_length()


func is_circuit() -> bool:
	return line.curve.closed


func is_wrong_way() -> bool:
	return _is_wrong_way


## The point of the center line closest to the car.
func get_closest_point() -> Vector3:
	return line.to_global(line.curve.sample_baked(_offset))


## False for a car that went over the edge. Jumping over the road is fine.
func is_over_road() -> bool:
	return is_above_ground() and absf(get_side()) <= half_width


## False when it is already under the road.
func is_above_ground() -> bool:
	return car.global_position.y >= get_closest_point().y - FALLING_DEPTH


## Meters from the center line without counting the height. + = right.
func get_side() -> float:
	return (car.global_position - get_closest_point()).dot(get_track_direction().cross(Vector3.UP).normalized())


## A point of the center line further down the track, in meters from the car.
func get_point_ahead(meters: float) -> Vector3:
	var offset := _offset + meters
	offset = fposmod(offset, get_length()) if is_circuit() else minf(offset, get_length())
	return line.to_global(line.curve.sample_baked(offset))


## Where the track goes at the closest point to the car.
func get_track_direction() -> Vector3:
	var from := _offset - DIRECTION_STEP
	var to := _offset + DIRECTION_STEP
	if is_circuit():
		from = fposmod(from, get_length())
		to = fposmod(to, get_length())
	var step := line.curve.sample_baked(to) - line.curve.sample_baked(from)
	return (line.global_basis * step).normalized()


## The car is at the start again, on its first lap.
func _restart() -> void:
	_wrong_way_time = 0.0
	_set_wrong_way(false)
	if line == null:
		return
	_find_place()
	# On a circuit, right behind the start is a little less than 0, not a whole lap.
	_travelled = _get_step(0.0, _offset)
	restarted.emit()


func _find_place() -> void:
	var place := line.to_local(car.global_position)
	_offset = line.curve.get_closest_offset(place)
	_side_distance = place.distance_to(line.curve.sample_baked(_offset))


## Measured by where the car travels, not where it faces, so drifts and spins are fine.
func _update_wrong_way(delta: float) -> void:
	if car.is_falling():
		_wrong_way_time = 0.0
		_set_wrong_way(false)
		return
	var travel := Vector3.FORWARD.rotated(Vector3.UP, car.get_travel_yaw()) * car.get_speed()
	var is_going_back := travel.dot(get_track_direction()) < 0.0 and absf(car.get_speed()) > wrong_way_min_speed
	_wrong_way_time = _wrong_way_time + delta if is_going_back else 0.0
	_set_wrong_way(_wrong_way_time >= wrong_way_delay)


func _set_wrong_way(value: bool) -> void:
	if value != _is_wrong_way:
		_is_wrong_way = value
		wrong_way_changed.emit(value)


## Meters from one offset to another. On a circuit, the end is next to the start.
func _get_step(from: float, to: float) -> float:
	if not is_circuit():
		return to - from
	var half := get_length() * 0.5
	return wrapf(to - from, -half, half)
