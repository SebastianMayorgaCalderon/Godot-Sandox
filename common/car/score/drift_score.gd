class_name DriftScore
extends Node
## Points a car earns by drifting, crossing checkpoints and landing jumps. It only listens to the car, so any car can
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

## Emitted when crossing a checkpoint. With [param is_at_risk] they joined the
## drift and will be multiplied. If not, they are already in the total.
signal checkpoint_points_earned(points: float, is_at_risk: bool)

## The same, for landing a jump.
signal jump_points_earned(points: float, is_at_risk: bool)

@export var car: PlayerCarController ## Its settings say how much everything is worth.

var _at_risk: float = 0.0
var _multiplier: int = 1
var _total: int = 0
var _was_drifting: bool = false
var _is_closed: bool = false       ## After the finish nothing changes the score.
var _paid_half_turns: int = 0      ## Of the current spin.
var _spin_points: float = 0.0      ## Earned by the current spin.
var _paid_ramps: Array[JumpRamp] = [] ## Each one pays once, until the score starts over.


func _ready() -> void:
	if car == null:
		return
	car.drift_updated.connect(_on_drift_updated)
	car.crashed.connect(_on_car_crashed)
	car.teleported.connect(reset)
	car.started_over.connect(_open)
	car.jump_landed.connect(_on_jump_landed)
	if car.checkpoints:
		car.checkpoints.checkpoint_crossed.connect(_on_checkpoint_crossed)


## The race is over: what is at risk becomes safe, and nothing else counts until
## the race starts over.
func close() -> void:
	_bank()
	_is_closed = true


## Falling after the finish doesn't take the score away.
func reset() -> void:
	if _is_closed:
		return
	_at_risk = 0.0
	_multiplier = 1
	_total = 0
	_was_drifting = false
	_paid_half_turns = 0
	_spin_points = 0.0
	_paid_ramps.clear()


func _open() -> void:
	_is_closed = false
	reset()


func get_points_at_risk() -> float:
	return _at_risk


func get_multiplier() -> int:
	return _multiplier


func get_total() -> int:
	return _total


func _on_drift_updated(is_drifting: bool, _slip_angle: float, _duration: float) -> void:
	if _is_closed:
		score_updated.emit(0.0, 1, _total)
		return
	# A spin lands and ends its drift at the same time, so its last half turn goes first.
	_pay_half_turns()
	# Before reading the level: some drifts end the chain too, and still earned theirs.
	if _was_drifting and not is_drifting:
		_bank()
	_was_drifting = is_drifting
	_multiplier = car.settings.level_multipliers[car.get_drift_level()]
	if is_drifting:
		_at_risk += car.settings.points_per_second * _get_speed_ratio() * get_physics_process_delta_time()
	score_updated.emit(_at_risk, _multiplier, _total)


func _get_speed_ratio() -> float:
	return absf(car.get_speed()) / (car.settings.points_reference_speed * KMH_TO_MPS)


func _pay_half_turns() -> void:
	var half_turns := car.get_spin_half_turns()
	if half_turns < _paid_half_turns: # The car counts from 0 on every spin.
		_paid_half_turns = 0
		_spin_points = 0.0
	if half_turns == _paid_half_turns:
		return
	var earned := (half_turns - _paid_half_turns) * car.settings.points_per_half_turn * _get_speed_ratio()
	_paid_half_turns = half_turns
	_spin_points += earned
	_at_risk += earned
	spin_points_earned.emit(_spin_points)


## The faster the car goes, the more it earns.
func _on_checkpoint_crossed(_index: int) -> void:
	if _is_closed:
		return
	checkpoint_points_earned.emit(_earn(car.settings.points_per_checkpoint), _was_drifting)


func _on_jump_landed(ramp: JumpRamp) -> void:
	if _is_closed or ramp in _paid_ramps:
		return
	_paid_ramps.append(ramp)
	jump_points_earned.emit(_earn(car.settings.points_per_jump), _was_drifting)


## Straight to the total, unless there is a drift to multiply it.
func _earn(points: float) -> float:
	var earned := points * _get_speed_ratio()
	if _was_drifting:
		_at_risk += earned
	else:
		_total += roundi(earned)
	return earned


func _bank() -> void:
	var earned := roundi(_at_risk * _multiplier)
	_total += earned
	if earned > 0: # A head-on crash ends the drift with nothing left to add.
		points_banked.emit(_at_risk, _multiplier, earned)
	_at_risk = 0.0


func _on_car_crashed() -> void:
	if roundi(_at_risk) > 0: # Pushing against the wall would lose 0 points again and again.
		points_lost.emit(_at_risk)
	_at_risk = 0.0
