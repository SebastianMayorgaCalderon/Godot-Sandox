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

## Emitted for every half turn completed in a spin. [param points] is what the
## whole spin has earned, still without multiplying.
signal spin_points_earned(points: float)

@export var car: PlayerCarController

@export var points_per_second: float = 200.0 ## Earned while drifting at reference_speed.
@export var reference_speed: float = 200.0   ## In km/h. Twice as fast earns twice as much.
## Extra for each half turn of a spin at reference_speed. Faster earns more.
@export var points_per_half_turn: float = 100.0
## One for each drift level, starting with level 0.
@export var level_multipliers: Array[int] = [1, 2, 3, 9, 20]

var _at_risk: float = 0.0
var _multiplier: int = 1
var _total: int = 0
var _was_drifting: bool = false
var _paid_half_turns: int = 0      ## Of the current spin.
var _spin_points: float = 0.0      ## Earned by the current spin.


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
	_paid_half_turns = 0
	_spin_points = 0.0


func get_points_at_risk() -> float:
	return _at_risk


func get_multiplier() -> int:
	return _multiplier


func get_total() -> int:
	return _total


func _on_drift_updated(is_drifting: bool, _slip_angle: float, _duration: float) -> void:
	# A spin lands and ends its drift at the same time, so its last half turn goes first.
	_pay_half_turns()
	# Before reading the level: some drifts end the chain too, and still earned theirs.
	if _was_drifting and not is_drifting:
		_bank()
	_was_drifting = is_drifting
	_multiplier = level_multipliers[mini(car.get_drift_level(), level_multipliers.size() - 1)]
	if is_drifting:
		_at_risk += points_per_second * _get_speed_ratio() * get_physics_process_delta_time()
	score_updated.emit(_at_risk, _multiplier, _total)


func _get_speed_ratio() -> float:
	return absf(car.get_speed()) / (reference_speed * KMH_TO_MPS)


func _pay_half_turns() -> void:
	var half_turns := car.get_spin_half_turns()
	if half_turns < _paid_half_turns: # The car counts from 0 on every spin.
		_paid_half_turns = 0
		_spin_points = 0.0
	if half_turns == _paid_half_turns:
		return
	var earned := (half_turns - _paid_half_turns) * points_per_half_turn * _get_speed_ratio()
	_paid_half_turns = half_turns
	_spin_points += earned
	_at_risk += earned
	spin_points_earned.emit(_spin_points)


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
