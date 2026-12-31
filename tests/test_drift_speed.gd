extends "res://tests/car_test.gd"
## Automatic checks for drift levels, the speed they give and chains. Run from the project folder with:
##   godot --headless --fixed-fps 60 --path . -s tests/test_drift_speed.gd

const LEFT := 1.0
const RIGHT := -1.0
const KMH := 3.6

var _gained := 0.0
var _chain := {drifts = 0, progress = 0.0, redrift_left = 0.0}


func _run_tests() -> void:
	_car.drift_speed_updated.connect(func(gained: float) -> void: _gained = gained)
	_car.drift_chain_updated.connect(func(drifts: int, progress: float, redrift_left: float) -> void:
		_chain = {drifts = drifts, progress = progress, redrift_left = redrift_left})
	_car.max_speed = RULES_TOP_SPEED
	await _test_real_level_times()
	_car.drift_level_times = RULES_LEVEL_TIMES.duplicate()
	await _test_every_level()
	# The same gain on every level, so the rest is easy to measure.
	_car.drift_level_gains = [10.0, 10.0, 10.0, 10.0, 10.0]
	await _test_release_is_smooth()
	await _test_needs_throttle()
	await _test_chain_window()
	await _test_chain_continues()
	await _test_level_progress()
	await _test_full_turn_keeps_chain()
	await _test_half_turn_ends_chain()
	await _test_reset()
	await _test_hud()
	await _test_keeps_speed()
	_car.keep_extra_speed = false
	await _test_extra_speed_fades()
	await _test_drift_stops_the_fade()


func _test_real_level_times() -> void:
	for case: Array in [[1.1, 0], [1.3, 1], [2.3, 1], [2.5, 2], [4.3, 2], [4.5, 3], [6.7, 3], [6.9, 4]]:
		await _drift_for(case[0])
		_check("in the game, %.1f s is level %d" % case, _car.get_drift_level() == case[1], _car.get_drift_level())


func _test_every_level() -> void:
	# Seconds, level, and km/h gained: 10, 12, 14, 16 and 18 every second.
	var cases := [[0.9, 0, 9.0], [1.1, 1, 11.2], [2.4, 1, 26.8], [2.6, 2, 29.4],
			[4.9, 2, 61.6], [5.1, 3, 64.6], [7.9, 3, 109.4], [8.1, 4, 112.8], [12.0, 4, 183.0]]
	for case: Array in cases:
		await _drift_for(case[0])
		_check("%.1f s is level %d" % [case[0], case[1]], _car.get_drift_level() == case[1], _car.get_drift_level())
		_check("%.1f s gains %.0f km/h" % [case[0], case[2]], absf(_speed * KMH - 144.0 - case[2]) < 1.0, _speed * KMH - 144.0)
		_check("and reports it", absf(_gained - _speed + _car.max_speed) < 0.01, _gained * KMH)


## Nothing jumps from one frame to the next: speed, path or rotation.
func _test_release_is_smooth() -> void:
	for steer: float in [0.0, LEFT, RIGHT]:
		await _drift_for(2.0)
		var last_speed := _speed
		var last_path := _car.get_travel_yaw()
		var last_facing := _car.global_rotation.y
		var speed_jump := 0.0
		var path_jump := 0.0
		var facing_jump := 0.0
		_let_go()
		_driver.commands.steer = steer
		for i in 60:
			await _ticks(1)
			speed_jump = maxf(speed_jump, absf(_speed - last_speed) * KMH)
			path_jump = maxf(path_jump, absf(rad_to_deg(angle_difference(last_path, _car.get_travel_yaw()))))
			facing_jump = maxf(facing_jump, absf(rad_to_deg(angle_difference(last_facing, _car.global_rotation.y))))
			last_speed = _speed
			last_path = _car.get_travel_yaw()
			last_facing = _car.global_rotation.y
		_check("letting go with stick %+d: speed doesn't jump" % steer, speed_jump < 0.5, speed_jump)
		_check("the path doesn't jump", path_jump < 2.0, path_jump)
		_check("the car doesn't jump", facing_jump < 4.0, facing_jump)


func _test_needs_throttle() -> void:
	await _drift_for(0.5)
	_driver.commands.throttle = 0.0
	var before := _speed
	await _ticks(60)
	_check("without throttle a drift gains nothing", _speed < before - 4.0, _speed - before)


func _test_keeps_speed() -> void:
	await _drift_for(2.0)
	_let_go()
	await _ticks(600)
	_check("accelerating keeps the speed gained", absf(_speed * KMH - 164.0) < 0.5, _speed * KMH)
	_driver.commands.throttle = 0.0
	await _seconds_until(func() -> bool: return is_zero_approx(_speed))
	_check("without throttle it coasts to a stop", is_zero_approx(_speed), _speed)

	await _reach_top_speed()
	await _ticks(600)
	_check("driving straight never passes 144 km/h", _speed * KMH < 144.01, _speed * KMH)


func _test_extra_speed_fades() -> void:
	await _drift_for(3.0)
	_let_go()
	await _ticks(20)
	_check("the speed holds during the re-drift timer", absf(_speed * KMH - 174.0) < 0.5, _speed * KMH)
	await _ticks(4 + 60)
	_check("then fades 15 km/h every second", absf(_speed * KMH - 159.0) < 0.7, _speed * KMH)
	await _ticks(120)
	_check("down to 144", absf(_speed * KMH - 144.0) < 0.1, _speed * KMH)


func _test_drift_stops_the_fade() -> void:
	await _drift_for(5.1)
	_let_go()
	await _ticks(60)
	_pull(RIGHT)
	await _keep_drifting(0.05)
	var before := _speed
	await _ticks(50)
	_check("drifting stops the fade", _speed > before, _speed * KMH)
	_check("but the chain started again", _car.get_drift_level() == 0 and _chain.drifts == 1, _chain)


func _test_chain_window() -> void:
	for case: Array in [[0.3, true], [0.5, false]]:
		await _drift_for(2.6)
		_let_go()
		await _ticks(roundi(case[0] * 60.0))
		_pull(RIGHT)
		await _keep_drifting(0.05)
		var continues: bool = _car.get_drift_level() == 2 and _chain.drifts == 2
		_check("%.1f s later the chain %s" % [case[0], "continues" if case[1] else "starts again"], continues == case[1], [_car.get_drift_level(), _chain.drifts])


func _test_chain_continues() -> void:
	# 1.5 s + 1.5 s = 3 s, so the second drift reaches level 2.
	await _drift_for(1.5)
	_let_go()
	await _ticks(12)
	_check("the level waits between drifts", _car.get_drift_level() == 1)
	_check("the re-drift timer goes down", absf(_chain.redrift_left - 0.5) < 0.03, _chain.redrift_left)
	_pull(RIGHT)
	await _keep_drifting(1.5)
	_check("the second drift reaches level 2", _car.get_drift_level() == 2 and _car.get_slip_angle() < 0.0)
	_check("the speed gained adds up: 3 s x 10", absf(_gained * KMH - 30.0) < 0.5, _gained * KMH)


func _test_level_progress() -> void:
	for case: Array in [[0.5, 0.5], [1.75, 0.5], [3.75, 0.5], [6.5, 0.5], [9.0, 1.0]]:
		await _drift_for(case[0])
		_check("%.2f s fills %d%% of the bar" % [case[0], case[1] * 100.0], absf(_chain.progress - case[1]) < 0.04, _chain.progress)


func _test_full_turn_keeps_chain() -> void:
	await _drift_for(2.4)
	var before := _gained
	await _spin(45)
	await _ticks(10)
	_check("spinning gains no speed", is_equal_approx(_gained, before), _gained - before)
	_check("a full turn keeps the level without raising it", _car.get_drift_level() == 1 and _chain.drifts == 1, _chain)
	_pull(RIGHT)
	await _keep_drifting(0.2)
	_check("and the chain can continue after it", _car.get_drift_level() == 2 and _chain.drifts == 2, _chain)


func _test_half_turn_ends_chain() -> void:
	await _drift_for(2.6)
	await _spin(5)
	await _ticks(2)
	_check("half a turn ends the chain", _car.get_drift_level() == 0 and _chain.drifts == 0 and _speed < 0.0, _chain)


func _test_reset() -> void:
	await _drift_for(1.1)
	_let_go()
	await _ticks(5)
	await _restart()
	_check("reset ends the chain", is_zero_approx(_speed) and _car.get_drift_level() == 0 and _chain.drifts == 0, _speed)


func _test_hud() -> void:
	var ring: DriftRing = _car.find_child("DriftRing", true, false)
	await _drift_for(1.75)
	_check("the ring shows the level and progress", ring.visible and ring.level == 1 and absf(ring.progress - 0.5) < 0.04, [ring.level, ring.progress])
	_check("with its percentage", (ring.get_node("%PercentLabel") as Label).text.to_int() in [48, 49, 50], (ring.get_node("%PercentLabel") as Label).text)
	var label: Label = _car.find_child("GainedSpeedLabel", true, false)
	_check("the HUD shows the speed gained", "+17" in label.text or "+18" in label.text, label.text)
	_let_go()
	await _ticks(120)
	_check("the ring hides when the chain ends", not ring.visible)


## Counts from the moment the car breaks loose.
func _drift_for(seconds: float, side: float = LEFT) -> void:
	await _reach_top_speed()
	_pull(side)
	await _keep_drifting(seconds)


func _keep_drifting(seconds: float) -> void:
	await _seconds_until(_car.is_drifting)
	await _ticks(roundi(seconds * 60.0) - 1)


## Lets go for 0.1 s and pulls again, until the spin ends.
func _spin(held: int) -> void:
	_let_go()
	await _ticks(6)
	_driver.commands.handbrake = true
	await _ticks(held)
	_driver.commands.handbrake = false
	await _seconds_until(func() -> bool: return not _car.is_spinning())


func _reach_top_speed() -> void:
	await _restart()
	_driver.commands.throttle = 1.0
	await _seconds_until(func() -> bool: return _speed >= _car.max_speed - 0.01)


func _pull(side: float) -> void:
	_driver.commands.handbrake = true
	_driver.commands.steer = side


func _let_go() -> void:
	_driver.commands.handbrake = false
	_driver.commands.steer = 0.0
