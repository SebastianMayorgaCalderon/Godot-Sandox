class_name RaceStats
extends Node
## What the player did in the race, for the result. It only counts from the start to
## the finish, and begins again when the race starts over.

@export var car: PlayerCarController
@export var race: RaceRun
@export var checkpoints: CheckpointProgress

var top_speed: float = 0.0             ## In m/s.
var longest_chain: int = 0             ## Most drifts in one combo.
var best_multiplier: int = 1
var spins: int = 0
var spin_half_turns: int = 0           ## Adding up every spin.
## Shortest time between two checkpoints, in seconds. Negative until there are two.
var best_split: float = -1.0

var _last_crossed_at: float = -1.0
var _last_half_turns: int = 0


func _ready() -> void:
	car.started_over.connect(_reset)
	car.drift_chain_updated.connect(_on_drift_chain_updated)
	car.drift_level_changed.connect(_on_drift_level_changed)
	car.spin_updated.connect(_on_spin_updated)
	car.speed_changed.connect(_on_speed_changed)
	checkpoints.checkpoint_crossed.connect(_on_checkpoint_crossed)


func _reset() -> void:
	top_speed = 0.0
	longest_chain = 0
	best_multiplier = 1
	spins = 0
	spin_half_turns = 0
	best_split = -1.0
	_last_crossed_at = -1.0
	_last_half_turns = 0


func _is_counting() -> bool:
	return race.get_state() == RaceRun.State.RUNNING


func _on_speed_changed(speed: float) -> void:
	if _is_counting():
		top_speed = maxf(top_speed, absf(speed))


func _on_drift_chain_updated(drifts: int, _level_progress: float, _redrift_left: float) -> void:
	if _is_counting():
		longest_chain = maxi(longest_chain, drifts)


func _on_drift_level_changed(level: int) -> void:
	if _is_counting():
		best_multiplier = maxi(best_multiplier, car.settings.level_multipliers[level])


## The car counts the half turns of one spin, from 0 again on the next one.
func _on_spin_updated(_is_spinning: bool, half_turns: int) -> void:
	if half_turns < _last_half_turns:
		_last_half_turns = 0
	if _is_counting() and half_turns > _last_half_turns:
		spins += 1 if _last_half_turns == 0 else 0
		spin_half_turns += half_turns - _last_half_turns
	_last_half_turns = half_turns


func _on_checkpoint_crossed(_index: int) -> void:
	if not _is_counting():
		return
	var now := race.get_time()
	if _last_crossed_at >= 0.0 and (best_split < 0.0 or now - _last_crossed_at < best_split):
		best_split = now - _last_crossed_at
	_last_crossed_at = now
