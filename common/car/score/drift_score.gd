class_name DriftScore
extends Node
## Points a car earns by drifting. It only listens to the car, so any car can
## have one, with or without a HUD.
##
## Points at risk grow during a drift. Letting go multiplies them and adds them
## to the total, where they are safe. A crash loses the ones still at risk.

const KMH_TO_MPS := 1.0 / 3.6

## Emitted every physics frame. [param at_risk] is still without multiplying.
signal score_updated(at_risk: float, multiplier: int, total: int)

## Emitted when a drift ends and its points become safe.
## [param earned] already includes the multiplier.
signal points_banked(at_risk: float, multiplier: int, earned: int)

## Emitted when a crash takes the points at risk.
signal points_lost(at_risk: float)

@export var car: PlayerCarController

@export var points_per_second: float = 200.0 ## Earned while drifting at reference_speed.
@export var reference_speed: float = 200.0   ## In km/h. Twice as fast earns twice as much.
## One for each drift level, starting with level 0.
@export var level_multipliers: Array[int] = [1, 2, 3, 9, 20]

var _at_risk: float = 0.0
var _multiplier: int = 1
var _total: int = 0
var _was_drifting: bool = false


func _ready() -> void:
	if car == null:
		return
	car.drift_updated.connect(_on_drift_updated)
	car.crashed.connect(_on_car_crashed)
	car.teleported.connect(reset)


func reset() -> void:
	_at_risk = 0.0
	_multiplier = 1
	_total = 0
	_was_drifting = false


func get_points_at_risk() -> float:
	return _at_risk


func get_multiplier() -> int:
	return _multiplier


func get_total() -> int:
	return _total


func _on_drift_updated(is_drifting: bool, _slip_angle: float, _duration: float) -> void:
	# Before reading the level: some drifts end the chain too, and still earned theirs.
	if _was_drifting and not is_drifting:
		_bank()
	_was_drifting = is_drifting
	_multiplier = level_multipliers[mini(car.get_drift_level(), level_multipliers.size() - 1)]
	if is_drifting:
		var speed_ratio := absf(car.get_speed()) / (reference_speed * KMH_TO_MPS)
		_at_risk += points_per_second * speed_ratio * get_physics_process_delta_time()
	score_updated.emit(_at_risk, _multiplier, _total)


func _bank() -> void:
	var earned := roundi(_at_risk * _multiplier)
	_total += earned
	if earned > 0: # A head-on crash ends the drift with nothing left to add.
		points_banked.emit(_at_risk, _multiplier, earned)
	_at_risk = 0.0


func _on_car_crashed() -> void:
	if _at_risk > 0.0:
		points_lost.emit(_at_risk)
	_at_risk = 0.0
