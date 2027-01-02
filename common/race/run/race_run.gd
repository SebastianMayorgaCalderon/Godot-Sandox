class_name RaceRun
extends Node
## The race of one car, from the countdown to the finish. Rivals can have their own:
## all of them start over together, so their countdowns end together.
##
## On tracks without a center line there is no race, and the car drives free.

## The number on screen: 3, 2, 1, and 0 when the race starts.
signal countdown_changed(number: int)

## [param index] counts the checkpoints of every lap, from 0. [param time] is in seconds.
signal checkpoint_timed(index: int, time: float)

## [param time] is in seconds. [param score] already includes the points that were at risk.
signal finished(time: float, score: int)

## A moment after the finish, when the car has been seen crossing it.
signal result_ready

## Crossed the finish line, but it doesn't count because a checkpoint is missing.
signal checkpoint_missed

enum State { FREE, COUNTDOWN, RUNNING, FINISHED }

const COUNTDOWN_FROM := 3
const RESULT_WAIT := 0.8           ## Seconds from the finish to its result.

@export var car: PlayerCarController
@export var progress: TrackProgress
@export var checkpoints: CheckpointProgress
## Optional.
@export var score: DriftScore
## Drives the car to a stop after the finish.
@export var finish_driver: CarInput
## What the player did, for the result.
@export var stats: RaceStats
## Compares it with the best race. Optional.
@export var records: RaceRecords

## Only on a circuit. The track sets it.
var laps: int = 1

var _state := State.FREE
var _countdown: float = 0.0        ## Seconds left.
var _number: int = 0
var _result_wait: float = 0.0      ## Seconds left to show the result.
var _time: float = 0.0
var _crossed: int = 0              ## Checkpoints, adding up every lap.
var _last_travelled: float = 0.0
var _driver: CarInput              ## Who drove before the finish.


func _ready() -> void:
	car.started_over.connect(_start)
	checkpoints.checkpoint_crossed.connect(_on_checkpoint_crossed)


# Runs after the car and its progress, which are before it in the tree.
func _physics_process(delta: float) -> void:
	match _state:
		State.COUNTDOWN when car.is_physics_processing(): # It waits while the settings have a mistake.
			_countdown -= delta
			_show_countdown()
		State.RUNNING:
			_time += delta
			_check_finish(delta)
		State.FINISHED when _result_wait > 0.0:
			_result_wait -= delta
			if _result_wait <= 0.0:
				result_ready.emit()


func get_state() -> State:
	return _state


## Seconds since the start. It stops at the finish.
func get_time() -> float:
	return _time


func _start() -> void:
	if _driver != null:
		car.input_source = _driver
		_driver = null
	_time = 0.0
	_crossed = 0
	car.is_held = false
	_state = State.FREE
	if progress.line == null:
		return
	_last_travelled = progress.get_travelled()
	if car.settings.countdown_step <= 0.0:
		_state = State.RUNNING
		return
	_state = State.COUNTDOWN
	car.is_held = true
	_number = COUNTDOWN_FROM + 1
	_countdown = COUNTDOWN_FROM * car.settings.countdown_step
	_show_countdown()


func _show_countdown() -> void:
	var number := ceili(_countdown / car.settings.countdown_step - 0.0001) # Without the rounding error of adding frames.
	if number >= _number:
		return
	_number = maxi(number, 0)
	if _number == 0:
		_state = State.RUNNING
		car.is_held = false
	countdown_changed.emit(_number)


## It happens before this node adds the time of the frame.
func _on_checkpoint_crossed(_index: int) -> void:
	_crossed += 1
	if _state == State.RUNNING:
		checkpoint_timed.emit(_crossed - 1, _time + get_physics_process_delta_time() * checkpoints.get_crossed_part())


func _check_finish(delta: float) -> void:
	var before := _last_travelled
	_last_travelled = progress.get_travelled()
	var line := _get_finish_line()
	if before >= line or _last_travelled < line:
		return
	# Falling beside the finish is not crossing it. The car comes back behind it.
	if not progress.is_over_road():
		return
	if _crossed < checkpoints.distances.size() * (laps if progress.is_circuit() else 1):
		checkpoint_missed.emit()
		return
	# The line was crossed between two frames.
	_time -= delta * (_last_travelled - line) / (_last_travelled - before)
	_state = State.FINISHED
	_result_wait = RESULT_WAIT
	if score:
		score.close()
	_driver = car.input_source
	car.input_source = finish_driver
	finished.emit(_time, score.get_total() if score else 0)


## In meters travelled. On a circuit, a car that missed a checkpoint can finish on a later lap.
func _get_finish_line() -> float:
	if not progress.is_circuit():
		return progress.get_length() if progress.finish_distance < 0.0 else progress.finish_distance
	return maxi(floori(progress.get_travelled() / progress.get_length()), laps) * progress.get_length()
