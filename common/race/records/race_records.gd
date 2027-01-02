class_name RaceRecords
extends Node
## Compares the race of the player with their best one: the gap at each checkpoint,
## and the new records at the finish. Rivals don't need it.

## At each checkpoint, only when there is a best time. Negative = ahead of it.
signal gap_updated(gap: float)

@export var car: PlayerCarController
@export var race: RaceRun

## Name of the track in the file. The track sets it. Empty = nothing is saved.
var track_id: String = ""

## About the last finished race, for its result.
var had_record: bool = false
var is_new_time: bool = false
var is_new_score: bool = false
var final_gap: float = 0.0             ## Against the record from before the race.
## The settings changed to another version during the race, so it belongs to none.
var is_mixed: bool = false

var _best := RaceRecord.new()
var _splits := PackedFloat64Array()
var _key: String = ""
var _version: String = ""


func _ready() -> void:
	car.started_over.connect(_start)
	race.checkpoint_timed.connect(_on_checkpoint_timed)
	race.finished.connect(_on_finished)


func get_best() -> RaceRecord:
	return _best


func _start() -> void:
	_splits.clear()
	_best = RaceRecord.new()
	_key = ""
	_version = car.settings.version_name
	if track_id.is_empty() or race.progress.line == null:
		return
	var laps := race.laps if race.progress.is_circuit() else 1
	_key = RecordBook.get_key(track_id, laps, race.progress.get_length(), _version)
	_best = RecordBook.read(_key)


func _on_checkpoint_timed(index: int, time: float) -> void:
	_splits.append(time)
	if index < _best.splits.size():
		gap_updated.emit(time - _best.splits[index])


func _on_finished(time: float, score: int) -> void:
	is_mixed = car.settings.version_name != _version
	had_record = _best.exists()
	final_gap = time - _best.time if had_record else 0.0
	is_new_time = not is_mixed and (not had_record or time < _best.time)
	is_new_score = not is_mixed and score > maxi(_best.score, 0)
	if _key.is_empty() or not (is_new_time or is_new_score):
		return
	if is_new_time:
		_best.time = time
		_best.splits = _splits.duplicate()
	_best.score = maxi(_best.score, score)
	RecordBook.write(_key, _best)
