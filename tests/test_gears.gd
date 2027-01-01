extends "res://tests/car_test.gd"
## The automatic gears go up at the top of each one and down when slowing. Run from the project folder with:
##   godot --headless --fixed-fps 60 --path . -s tests/test_gears.gd

var _changes: Array[Vector2i] = [] ## X = the gear before, Y = the new one.


func _run_tests() -> void:
	_car.gear_changed.connect(func(gear: int, last_gear: int) -> void: _changes.append(Vector2i(last_gear, gear)))
	await _test_going_up()
	await _test_slowing_down()
	await _test_steady_speed()
	await _test_sixth_gear()
	await _test_reverse()
	await _test_appearing()
	_test_wrong_settings()


func _test_going_up() -> void:
	print("\nGoing up")
	await _start(0.0)
	_check("starts in first", _car.get_gear() == 1 and _get_shown_gear() == "1", _get_shown_gear())
	_driver.commands.throttle = 1.0
	var drops := 0
	var highest := 0.0
	var biggest_fall := 0.0
	var is_falling := false
	var most_lost := 0.0
	while _speed < _car.get_max_speed() - 0.01:
		var revs := _car.get_revs()
		var speed := _speed
		var gear := _car.get_gear()
		await _ticks(1)
		most_lost = maxf(most_lost, speed - _speed)
		if _car.get_gear() > gear:
			highest = revs
			is_falling = true
		biggest_fall = maxf(biggest_fall, revs - _car.get_revs())
		if is_falling and not _car.is_shifting():
			drops += 1 if _car.get_revs() < highest - 0.15 else 0
			is_falling = false
	_check("one by one until the fifth", _changes == [Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 4), Vector2i(4, 5)], _changes)
	_check("the revs drop on each change", drops == 4, drops)
	_check("little by little", biggest_fall > 0.0 and biggest_fall < 0.06, biggest_fall)
	_check("no speed is lost changing", most_lost < 0.001, most_lost)
	_check("the HUD shows it", _get_shown_gear() == "5", _get_shown_gear())
	await _ticks(120)
	_check("the engine alone never gets to the sixth", _car.get_gear() == 5 and _changes.size() == 4, _car.get_gear())

	await _start(44.0 / 3.6)
	_driver.commands.throttle = 1.0
	await _ticks(1)
	var before := await _measure_push(4) # Just before the change, at the top of the first gear.
	_check("still in first", _car.get_gear() == 1 and before > 0.0, before)
	await _seconds_until(func() -> bool: return _car.get_gear() == 2)
	await _ticks(roundi(_car.settings.shift_time * 60.0) + 2)
	var after := await _measure_push(4)
	_check("the new gear pushes harder", after > before * 1.2, [before, after])


func _test_slowing_down() -> void:
	print("\nSlowing down")
	for pedal: String in ["brake", "nothing"]:
		await _start(215.0 / 3.6)
		_check("already in fifth", _car.get_gear() == 5, _car.get_gear())
		_driver.commands.brake = 1.0 if pedal == "brake" else 0.0
		await _seconds_until(func() -> bool: return _speed < 2.0)
		_check("with %s: one by one until the first" % pedal, _changes == [Vector2i(5, 4), Vector2i(4, 3), Vector2i(3, 2), Vector2i(2, 1)], _changes)


func _test_steady_speed() -> void:
	print("\nAround the speed of a change")
	await _start(120.0 / 3.6)
	for i in 300:
		_driver.commands.throttle = 1.0 if _speed < 123.0 / 3.6 else 0.0
		await _ticks(1)
	_check("doesn't go up and down all the time", _changes.size() <= 1, _changes)


func _test_sixth_gear() -> void:
	print("\nSixth gear")
	await _start(205.0 / 3.6)
	_driver.commands.throttle = 1.0
	_driver.commands.steer = 1.0
	_driver.commands.handbrake = true
	await _seconds_until(_car.is_drifting)
	var slowest_gain := INF
	while _car.get_gear() < 6 and _car.is_drifting():
		await _ticks(1)
	for i in 20:
		var speed := _speed
		await _ticks(1)
		slowest_gain = minf(slowest_gain, _speed - speed)
	_check("a drift gets there", _car.get_gear() == 6, [_car.get_gear(), _speed * 3.6])
	_check("and the change doesn't stop it", slowest_gain > 0.0 and _car.is_drifting(), slowest_gain)
	await _start(600.0 / 3.6)
	var fast := _car.get_revs()
	_check("at 600 km/h the needle is still inside", fast > 0.9 and fast <= 1.0, fast)


func _test_reverse() -> void:
	print("\nBackwards")
	await _start(0.0)
	_driver.commands.brake = 1.0
	await _ticks(60)
	_check("shows R", _get_shown_gear() == "R" and _changes.is_empty(), _get_shown_gear())
	_driver.commands.brake = 0.0
	_driver.commands.throttle = 1.0
	await _ticks(60)
	_check("and goes back to first", _get_shown_gear() == "1", _get_shown_gear())


func _test_appearing() -> void:
	print("\nAfter a fall")
	_car.respawn_at(Transform3D.IDENTITY)
	_changes.clear()
	await _ticks(2)
	_check("it has the right gear from the start", _car.get_gear() == 2 and _changes.is_empty(), [_car.get_gear(), _changes])
	_car.reset_to(Transform3D.IDENTITY)
	_check("and first after starting over", _car.get_gear() == 1)


func _test_wrong_settings() -> void:
	print("\nWrong settings")
	var settings: GameSettings = _car.settings.duplicate()
	_check("the real ones are right", settings.get_problems().is_empty(), settings.get_problems())
	for wrong: Array in [[], [50.0, 40.0], [0.0, 40.0]]:
		settings.gear_top_speeds.assign(wrong)
		_check("%s is explained" % [wrong], "gear_top_speeds" in "".join(settings.get_problems()))


func _start(speed: float) -> void:
	await _restart()
	_car._speed = speed
	_car._gearbox.reset(speed)
	_changes.clear()
	await _ticks(1) # The speed is reported on the next frame.


func _measure_push(ticks: int) -> float:
	var before := _speed
	await _ticks(ticks)
	return _speed - before


func _get_shown_gear() -> String:
	return (_car.find_child("GearLabel", true, false) as Label).text
