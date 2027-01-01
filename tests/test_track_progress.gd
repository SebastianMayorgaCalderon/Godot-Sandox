extends "res://tests/car_test.gd"
## The game knows the lap, the place on the track and the wrong way. Run from the project folder with:
##   godot --headless --fixed-fps 60 --path . -s tests/test_track_progress.gd

var _progress: TrackProgress
var _curve: Curve3D
var _length := 0.0


func _get_track_path() -> String:
	return TestTrack.TRACKS[&"test_track_2"]


func _run_tests() -> void:
	_progress = _car.progress
	_curve = _progress.line.curve
	_length = _curve.get_baked_length()
	await _test_start()
	await _test_real_driving()
	await _test_backing_off_a_wall()
	await _test_wrong_way()
	await _test_laps()
	await _test_start_line_gives_nothing()
	await _test_open_track()
	await _test_plane()


func _test_start() -> void:
	print("\nStart")
	await _restart()
	_check("starts at 0 m of lap 1", _progress.get_lap() == 1 and absf(_progress.get_lap_distance()) < 0.5, _progress.get_lap_distance())
	_check("the whole lap is left", absf(_progress.get_remaining() - _length) < 1.0, _progress.get_remaining())
	_check("the time has just begun", _progress.get_time() < 1.0 and _get_label("TimeLabel").text.begins_with("00'00\""), _get_label("TimeLabel").text)
	_check("the HUD shows it", _get_label("ProgressLabel").visible and "Lap 1" in _get_label("ProgressLabel").text, _get_label("ProgressLabel").text)


## Drifts to both sides and a full turn never look like the wrong way.
func _test_real_driving() -> void:
	print("\nDrifting and spinning down the first straight")
	await _restart()
	_car._speed = 40.0
	_driver.commands.throttle = 1.0
	var warned := [false]
	var on_wrong_way := func(is_wrong_way: bool) -> void: warned[0] = warned[0] or is_wrong_way
	_progress.wrong_way_changed.connect(on_wrong_way)
	_pull(1.0)
	await _ticks(25)
	_let_go()
	await _ticks(6)
	_driver.commands.handbrake = true
	await _ticks(45)
	_let_go()
	await _seconds_until(func() -> bool: return not _car.is_spinning())
	_check("it did spin", _car.get_spin_half_turns() >= 2, _car.get_spin_half_turns())

	await _restart()
	_car._speed = 40.0
	_driver.commands.throttle = 1.0
	_pull(1.0)
	await _ticks(25)
	_let_go()
	await _ticks(6)
	_driver.commands.handbrake = true
	await _ticks(5)
	_let_go()
	await _seconds_until(func() -> bool: return not _car.is_spinning())
	_driver.commands.throttle = 0.0
	await _ticks(90)
	_check("rolling backwards the right way after half a turn", _car.get_speed() < -10.0 and _progress.get_lap_distance() > 30.0, _progress.get_lap_distance())
	_check("never warns", not warned[0])
	_progress.wrong_way_changed.disconnect(on_wrong_way)


func _test_backing_off_a_wall() -> void:
	print("\nBacking off a wall")
	await _restart()
	_driver.commands.brake = 1.0
	await _ticks(50)
	_driver.commands.brake = 0.0
	_check("a short reverse doesn't warn", _car.get_speed() < 0.0 and not _progress.is_wrong_way(), _car.get_speed())
	_check("and the distance goes down", _progress.get_lap_distance() < -0.5 and _progress.get_lap() == 1, _progress.get_lap_distance())


func _test_wrong_way() -> void:
	print("\nWrong way")
	await _restart()
	_place(100.0)
	_car.reset_to(Transform3D(Basis(Vector3.UP, PI), _car.global_position))
	var before := _progress.get_lap_distance()
	_driver.commands.throttle = 1.0
	var seconds := await _seconds_until(_progress.is_wrong_way)
	_check("warns after a moment", seconds > 1.0 and seconds < 2.0, seconds)
	_check("on screen", _get_label("WrongWayLabel").visible)
	_check("the distance goes down", _progress.get_lap_distance() < before - 5.0, [before, _progress.get_lap_distance()])
	await _restart()
	_check("going back to the start clears it", not _progress.is_wrong_way() and not _get_label("WrongWayLabel").visible)


func _test_laps() -> void:
	print("\nWhole laps")
	_car.set_physics_process(false)
	for kmh: float in [220.0, 600.0]:
		for side: float in [0.0, -15.0, 15.0]:
			var result := await _follow_line(0.0, _length * 2.0 + 50.0, kmh, side)
			var label := "%.0f km/h, %+.0f m from the center:" % [kmh, side]
			_check(label + " two laps end on lap 3", _progress.get_lap() == 3 and absf(_progress.get_lap_distance() - 50.0) < 10.0, [_progress.get_lap(), _progress.get_lap_distance()])
			_check(label + " always forward, without jumps", result.lowest_step >= -0.01 and result.highest_step < 30.0, result)
			_check(label + " never the wrong way", not result.warned)
		var back := await _follow_line(_length * 0.5, -_length * 0.7, kmh, 0.0)
		_check("%.0f km/h backwards: warns and stays on lap 1" % kmh, back.warned and _progress.get_lap() == 1, _progress.get_lap_distance())
	_car.set_physics_process(true)


func _test_start_line_gives_nothing() -> void:
	print("\nCrossing the start again and again")
	_car.set_physics_process(false)
	await _follow_line(20.0, -20.0, 200.0, 0.0)
	var highest := 0
	for i in 5:
		await _move_along(-20.0, 20.0, 200.0, 0.0)
		highest = maxi(highest, _progress.get_lap())
		await _move_along(20.0, -20.0, 200.0, 0.0)
	_check("is still lap 1", highest == 1, highest)
	_car.set_physics_process(true)


func _test_open_track() -> void:
	print("\nA track from one point to another")
	var road := Path3D.new()
	road.curve = Curve3D.new()
	road.curve.add_point(Vector3.ZERO)
	road.curve.add_point(Vector3(0.0, 0.0, -500.0))
	_track.add_child(road)
	_progress.line = road
	_car.set_physics_process(false)
	_car.global_position = Vector3(3.0, 0.0, -499.0)
	await _ticks(2)
	_check("the end is not another lap", _progress.get_lap() == 1 and absf(_progress.get_lap_distance() - 499.0) < 1.0, _progress.get_lap_distance())
	_car.set_physics_process(true)
	road.free()


func _test_plane() -> void:
	print("\nThe plane, without a line")
	_track.free()
	_track = load(TestTrack.TRACKS[&"test_track_1"]).instantiate()
	root.add_child(_track)
	_car = _track.get_node("%PlayerCar")
	await _ticks(30)
	_check("shows nothing", _car.progress.line == null and not _get_label("TimeLabel").is_visible_in_tree())


## Starts over at [param from] and follows the line up to [param to], in meters.
func _follow_line(from: float, to: float, kmh: float, side: float) -> Dictionary:
	_place(from, side)
	_car.started_over.emit()
	return await _move_along(from, to, kmh, side)


func _move_along(from: float, to: float, kmh: float, side: float) -> Dictionary:
	var result := {lowest_step = INF, highest_step = -INF, warned = false}
	var step := kmh / 3.6 * TICK * signf(to - from)
	var offset := from
	while (to - offset) * step > 0.0:
		var before := _progress.get_travelled()
		offset += step
		_place(offset, side, signf(step))
		_car._speed = kmh / 3.6
		await _ticks(1)
		var moved := _progress.get_travelled() - before
		result.lowest_step = minf(result.lowest_step, moved)
		result.highest_step = maxf(result.highest_step, moved)
		result.warned = result.warned or _progress.is_wrong_way()
	return result


## [param side] is meters to the right of the line.
func _place(offset: float, side: float = 0.0, heading: float = 1.0) -> void:
	var here := _curve.sample_baked(fposmod(offset, _length))
	var forward := (_curve.sample_baked(fposmod(offset + 1.0, _length)) - here).normalized()
	_car.global_position = here + forward.cross(Vector3.UP) * side + Vector3.UP * 0.05
	_car._travel_yaw = atan2(-forward.x * heading, -forward.z * heading)


func _pull(side: float) -> void:
	_driver.commands.handbrake = true
	_driver.commands.steer = side


func _let_go() -> void:
	_driver.commands.handbrake = false
	_driver.commands.steer = 0.0


func _get_label(label: String) -> Label:
	return _car.find_child(label, true, false)
