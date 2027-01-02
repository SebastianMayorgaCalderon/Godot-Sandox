class_name CheckpointProgress
extends Node
## Which checkpoint a car has to cross next. They only count in order, and going
## back over one that was already crossed does nothing.
##
## It compares meters travelled instead of using a sensor, because a fast car can
## jump over a sensor between two frames.
##
## It also remembers where each one was crossed, to bring the car back there.

## Emitted when the right checkpoint is crossed. [param index] starts at 0.
signal checkpoint_crossed(index: int)

## [param index] is -1 when there are none left, on tracks that aren't a circuit.
signal next_changed(index: int)

## More meters than this in one frame is a shortcut or a jump, not driving.
const LONGEST_STEP := 20.0
## A car this far under the road is already falling, and crosses nothing.
const FALLING_DEPTH := 1.5

@export var progress: TrackProgress

## Meters from the start, in order. The track sets it.
var distances: Array[float] = []:
	set(value):
		distances = value
		_restart()

## The car never comes back further than this from the center line. The track sets it.
var respawn_side_limit: float = INF

var _next: int = -1
var _last_travelled: float = 0.0
var _crossed_part: float = 1.0     ## See get_crossed_part().
var _last_crossed_at: float = 0.0  ## In meters travelled. The next one must be further.
var _respawn_place: Transform3D
var _can_respawn: bool = false


func _ready() -> void:
	progress.restarted.connect(_restart)
	progress.progress_updated.connect(_on_progress_updated)


func get_next() -> int:
	return _next


## When the last checkpoint was crossed inside its frame, from 0 to 1. Fast cars need it to
## have an exact time.
func get_crossed_part() -> float:
	return _crossed_part


## False until the first checkpoint is crossed.
func can_respawn() -> bool:
	return _can_respawn


## Where the car crossed the last checkpoint, facing down the road.
func get_respawn_place() -> Transform3D:
	return _respawn_place


func _restart() -> void:
	_can_respawn = false
	_last_travelled = progress.get_travelled()
	_last_crossed_at = 0.0
	_set_next(-1 if distances.is_empty() else 0)


func _on_progress_updated(_lap: int, _lap_distance: float, _side_distance: float) -> void:
	var before := _last_travelled
	_last_travelled = progress.get_travelled()
	if _next < 0 or _last_travelled - before > LONGEST_STEP:
		return
	var passed_at := progress.get_last_pass(distances[_next])
	if passed_at <= before or passed_at <= _last_crossed_at:
		return
	if progress.car.global_position.y < progress.get_closest_point().y - FALLING_DEPTH:
		return
	_last_crossed_at = passed_at
	_crossed_part = (passed_at - before) / (_last_travelled - before)
	_remember_place()
	var crossed := _next
	_set_next(_get_after(crossed))
	checkpoint_crossed.emit(crossed)


func _remember_place() -> void:
	var direction := progress.get_track_direction()
	var right := direction.cross(Vector3.UP).normalized()
	var center := progress.get_closest_point()
	var side := (progress.car.global_position - center).dot(right)
	center += right * clampf(side, -respawn_side_limit, respawn_side_limit) + Vector3.UP * 0.05
	_respawn_place = Transform3D(Basis.looking_at(direction), center)
	_can_respawn = true


func _get_after(index: int) -> int:
	if index + 1 < distances.size():
		return index + 1
	return 0 if progress.is_circuit() else -1


func _set_next(index: int) -> void:
	_next = index
	next_changed.emit(index)
