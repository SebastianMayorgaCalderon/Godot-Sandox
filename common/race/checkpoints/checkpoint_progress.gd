class_name CheckpointProgress
extends Node
## Which checkpoint a car has to cross next. They only count in order, and going
## back over one that was already crossed does nothing.
##
## It compares meters travelled instead of using a sensor, because a fast car can
## jump over a sensor between two frames.

## Emitted when the right checkpoint is crossed. [param index] starts at 0.
signal checkpoint_crossed(index: int)

## [param index] is -1 when there are none left, on tracks that aren't a circuit.
signal next_changed(index: int)

## More meters than this in one frame is a shortcut or a jump, not driving.
const LONGEST_STEP := 20.0

@export var progress: TrackProgress

## Meters from the start, in order. The track sets it.
var distances: Array[float] = []:
	set(value):
		distances = value
		_restart()

var _next: int = -1
var _last_travelled: float = 0.0
var _last_crossed_at: float = 0.0  ## In meters travelled. The next one must be further.


func _ready() -> void:
	progress.restarted.connect(_restart)
	progress.progress_updated.connect(_on_progress_updated)


func get_next() -> int:
	return _next


func _restart() -> void:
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
	_last_crossed_at = passed_at
	var crossed := _next
	_set_next(_get_after(crossed))
	checkpoint_crossed.emit(crossed)


func _get_after(index: int) -> int:
	if index + 1 < distances.size():
		return index + 1
	return 0 if progress.is_circuit() else -1


func _set_next(index: int) -> void:
	_next = index
	next_changed.emit(index)
