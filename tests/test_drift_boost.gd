extends "res://tests/car_test.gd"
## Automatic checks for drift levels and the boost. Run from the project folder with:
##   godot --headless --fixed-fps 60 --path . -s tests/test_drift_boost.gd

const LEFT := 1.0
const RIGHT := -1.0
const KMH := 3.6

var _released: Array[int] = []
var _lost: Array[int] = []


func _run_tests() -> void:
	_car.boost_released.connect(func(level: int, _added: float) -> void: _released.append(level))
	_car.boost_lost.connect(func(level: int) -> void: _lost.append(level))
	await _test_every_level()
	await _test_boost_waits_then_pushes()
	await _test_extra_speed_lasts()
	await _test_boost_from_a_slower_speed()
	await _test_quick_side_switch_keeps_boost()
	await _test_full_turn_keeps_boost()
	await _test_half_turn_loses_boost()
	await _test_braking_and_reset_lose_boost()
	await _measure_boosted_zigzag()


func _test_every_level() -> void:
	var cases := [[0.9, 0, 144.0], [1.1, 1, 154.0], [2.4, 1, 154.0], [2.6, 2, 164.0],
			[4.9, 2, 164.0], [5.1, 3, 179.0], [7.9, 3, 179.0], [8.1, 4, 194.0], [12.0, 4, 194.0]]
	for case: Array in cases:
		await _drift_for(case[0])
		_check("%.1f s is level %d" % [case[0], case[1]], _car.get_drift_level() == case[1], _car.get_drift_level())
		_let_go()
		await _ticks(90)
		_check("%.1f s ends at %d km/h" % [case[0], case[2]], absf(_speed * KMH - case[2]) < 0.1, _speed * KMH)
		_check("%.1f s gives one boost or none" % case[0], _released == ([] if case[1] == 0 else [case[1]]) and _lost.is_empty(), _released)
		_check("%.1f s goes back to level 0" % case[0], _car.get_drift_level() == 0)


func _test_boost_waits_then_pushes() -> void:
	await _drift_for(2.6)
	_let_go()
	var waiting := await _seconds_until(func() -> bool: return _speed > 40.01)
	_check("the boost waits about 0.3 s", absf(waiting - 0.3) < 0.06, waiting)
	var pushing := await _seconds_until(func() -> bool: return _speed * KMH > 163.9)
	_check("then arrives in about 0.5 s", absf(pushing - 0.5) < 0.05, pushing)


func _test_extra_speed_lasts() -> void:
	await _drift_for(2.6)
	_let_go()
	await _ticks(600)
	_check("throttle keeps the extra speed", absf(_speed * KMH - 164.0) < 0.1, _speed * KMH)
	_driver.commands.brake = 1.0
	_driver.commands.throttle = 0.0
	await _ticks(30)
	_driver.commands.brake = 0.0
	_driver.commands.throttle = 1.0
	await _ticks(180)
	_check("after braking it tops out at 144 again", absf(_speed * KMH - 144.0) < 0.1, _speed * KMH)


func _test_boost_from_a_slower_speed() -> void:
	await _restart()
	_released.clear()
	_driver.commands.throttle = 1.0
	await _seconds_until(func() -> bool: return _speed >= 20.0)
	_driver.commands.throttle = 0.0
	_driver.commands.handbrake = true
	_driver.commands.steer = LEFT
	await _ticks(70)
	_let_go()
	_driver.commands.throttle = 0.0
	await _seconds_until(func() -> bool: return not _released.is_empty())
	var before := _speed
	await _ticks(30)
	# Coasting takes 5 m/s every second.
	_check("adds 10 km/h at any speed", absf((_speed - before + 2.5) * KMH - 10.0) < 0.7, (_speed - before + 2.5) * KMH)


func _test_quick_side_switch_keeps_boost() -> void:
	await _drift_for(1.1)
	_let_go()
	await _ticks(6)
	_pull(RIGHT)
	await _ticks(2)
	_check("switching sides gives the boost right away", _released == [1], _released)
	_check("and the new drift starts from 0", _car.get_drift_level() == 0 and _car.is_drifting())
	await _ticks(40)
	_check("the boost arrives during the new drift", absf(_speed * KMH - 154.0) < 0.1, _speed * KMH)


func _test_full_turn_keeps_boost() -> void:
	await _drift_for(2.4)
	await _spin(45)
	_check("a full turn doesn't raise or lose the level", _lost.is_empty() and _released in [[], [1]], [_released, _lost])
	await _ticks(40)
	_check("a full turn gives its boost once", _released == [1], _released)
	_check("a full turn ends at 154 km/h", absf(_speed * KMH - 154.0) < 0.1, _speed * KMH)

	await _drift_for(2.4)
	await _spin(45, true)
	_check("no boost before landing", _released.is_empty(), _released)


func _test_half_turn_loses_boost() -> void:
	await _drift_for(2.6)
	await _spin(5)
	await _ticks(5)
	_check("half a turn loses the boost", _released.is_empty() and _lost == [2], [_released, _lost])
	_check("half a turn adds no speed", absf(_speed) <= 40.01, _speed)


func _test_braking_and_reset_lose_boost() -> void:
	await _drift_for(1.1)
	_let_go()
	await _ticks(5)
	_driver.commands.throttle = 0.0
	_driver.commands.brake = 1.0
	await _ticks(30)
	_check("braking before it arrives loses it", _released.is_empty() and _lost == [1], [_released, _lost])

	await _drift_for(1.1)
	_let_go()
	await _ticks(5)
	await _restart()
	await _ticks(60)
	_check("reset cancels it", is_zero_approx(_speed) and _car.get_drift_level() == 0, _speed)


## Not a pass or fail: shows how far a player can chain on a straight 60 m lane.
func _measure_boosted_zigzag() -> void:
	await _reach_top_speed()
	var side := LEFT
	var seconds := 0.5
	for i in 12:
		_pull(side)
		for tick in roundi(seconds * 60.0) + 2:
			await _ticks(1)
			_driver.commands.steer = -side
			if absf(_car.position.x) > 30.0:
				print("info  zigzag of 1 s drifts leaves the lane on drift %d at %d km/h" % [i + 1, _speed * KMH])
				return
		_let_go()
		await _ticks(6)
		side = -side
		seconds = 1.0
	print("info  12 drifts of 1 s fit in the lane, ending at %d km/h" % (_speed * KMH))


func _drift_for(seconds: float) -> void:
	await _reach_top_speed()
	_released.clear()
	_lost.clear()
	_pull(LEFT)
	await _ticks(roundi(seconds * 60.0))


## Lets go for 0.1 s and pulls again. [param stop_midair] returns while spinning.
func _spin(held: int, stop_midair := false) -> void:
	_let_go()
	await _ticks(6)
	_driver.commands.handbrake = true
	await _ticks(held)
	_driver.commands.handbrake = false
	if not stop_midair:
		await _seconds_until(func() -> bool: return not _car.is_spinning())


func _reach_top_speed() -> void:
	await _restart()
	_driver.commands.throttle = 1.0
	await _seconds_until(func() -> bool: return _speed >= _car.max_speed)


func _pull(side: float) -> void:
	_driver.commands.handbrake = true
	_driver.commands.steer = side


func _let_go() -> void:
	_driver.commands.handbrake = false
	_driver.commands.steer = 0.0
