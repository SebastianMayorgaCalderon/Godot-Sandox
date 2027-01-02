extends "res://tests/car_test.gd"
## A whole race: countdown, laps, finish, result and starting over. Run from the project folder with:
##   godot --headless --fixed-fps 60 --path . -s tests/test_race_run.gd

const STEP := 0.5 ## Seconds of each number.

var _race: RaceRun
var _curve: Curve3D
var _length := 0.0
var _numbers: Array[int] = []
var _results: Array = []
var _missed := 0


func _get_track_path() -> String:
	return TestTrack.TRACKS[&"test_track_2"]


func _run_tests() -> void:
	_race = _car.race
	_curve = _car.progress.line.curve
	_length = _curve.get_baked_length()
	_car.settings.countdown_step = STEP
	_race.countdown_changed.connect(func(number: int) -> void: _numbers.append(number))
	_race.finished.connect(func(time: float, score: int) -> void: _results.append([time, score]))
	_race.checkpoint_missed.connect(func() -> void: _missed += 1)
	await _test_countdown()
	await _test_whole_race()
	await _test_stats()
	await _test_finish_drifting()
	await _test_after_finish()
	await _test_missed_checkpoint()
	await _test_starting_over_anytime()
	await _test_plane()


func _test_countdown() -> void:
	print("\nCountdown")
	_start_over()
	_driver.commands.throttle = 1.0
	_driver.commands.steer = 1.0
	_driver.commands.handbrake = true
	var place := _car.global_position
	await _ticks(60)
	_check("the engine revs", _car.get_revs() > 0.8 and (_find("RevGauge") as RevGauge).revs > 0.8, _car.get_revs())
	_check("but the car doesn't move", _speed == 0.0 and _car.global_position.distance_to(place) < 0.06, _car.global_position.distance_to(place))
	_check("the number is on the screen", (_find("StartLabel") as Label).visible and (_find("StartLabel") as Label).text == str(_numbers.back()), _numbers)
	_check("and the time waits", _race.get_time() == 0.0)
	_driver.commands.steer = 0.0
	_driver.commands.handbrake = false
	var seconds := 1.0 + await _seconds_until(func() -> bool: return _speed > 0.0)
	_check("3, 2, 1, GO!", _numbers == [3, 2, 1, 0], _numbers)
	_check("it starts on time", absf(seconds - STEP * 3.0) < 0.05, seconds)


func _test_whole_race() -> void:
	print("\nThree laps")
	_start_over()
	_results.clear()
	await _seconds_until(func() -> bool: return _race.get_state() == RaceRun.State.RUNNING)
	var shown: Array[String] = []
	var ticks := 0
	while _results.is_empty() and ticks < 9000:
		_drive()
		await _ticks(1)
		ticks += 1
		var lap := (_find("ProgressLabel") as Label).text
		if lap not in shown:
			shown.append(lap)
	_check("the HUD counts them", shown == ["Lap 1/3", "Lap 2/3", "Lap 3/3"], shown)
	_check("it ends after the third one", _results.size() == 1 and absf(_car.progress.get_travelled() - _length * 3.0) < 10.0, _car.progress.get_travelled())
	_check("the time is the real one", absf(_race.get_time() - ticks * TICK) < 0.05, [_race.get_time(), ticks * TICK])
	_check("the finish is seen before the result", not (_find("Panel") as Control).visible)
	await _ticks(60)
	_check("the result is on the screen", (_find("Panel") as Control).visible and (_find("ResultTimeLabel") as Label).text == RaceTime.format(_race.get_time()), (_find("ResultTimeLabel") as Label).text)
	var record := RecordBook.read(_race.records._key)
	_check("the first one is a record", record.time == _race.get_time() and record.score == _car.score.get_total() and (_find("TimeRecordLabel") as Label).text == "TIME RECORD!", [record.time, (_find("TimeRecordLabel") as Label).text])
	var is_in_order := true
	for i in range(1, record.splits.size()):
		is_in_order = is_in_order and record.splits[i] > record.splits[i - 1]
	_check("with the time at every checkpoint of every lap", record.splits.size() == _car.checkpoints.distances.size() * 3 and is_in_order and record.splits[-1] < record.time, record.splits.size())
	_check("with the score", (_find("ResultScoreLabel") as Label).text == ScoreDisplay.format_points(_car.score.get_total()) and _results[0][1] == _car.score.get_total(), _results)


func _test_stats() -> void:
	print("\nWhat the player did")
	var stats := _race.stats
	_check("it has a best split", stats.best_split > 3.0 and stats.best_split < 20.0 and (_find("SplitLabel") as Label).text == RaceTime.format(stats.best_split), stats.best_split)
	_check("and the top speed", absf(stats.top_speed * 3.6 - 220.0) < 1.0 and (_find("TopSpeedLabel") as Label).text == "220 km/h", stats.top_speed * 3.6)
	_check("without drifts there is no combo", stats.longest_chain == 0 and stats.best_multiplier == 1)
	_check("the camera shows the car", root.get_camera_3d() is ResultsCamera and root.get_camera_3d().global_position.distance_to(_car.global_position) < 6.0, root.get_camera_3d())
	var hud := root.get_camera_3d().get_parent().find_children("*", "CarHud", true, false)[0]
	var shown := hud.get_children().filter(func(layer: HudLayer) -> bool: return layer.visible).map(func(layer: Node) -> String: return layer.name)
	_check("without the rest of the HUD", shown == ["ResultsLayer", "SettingsWarning"], shown)

	var camera: ResultsCamera = root.get_camera_3d()
	var places: Array[Vector3] = []
	for shot in camera.shots:
		await _ticks(roundi(camera.shot_time * 60.0))
		var place := _car.global_transform.affine_inverse() * camera.global_position
		_check("another angle, above the ground and seeing the car", places.all(func(other: Vector3) -> bool: return other.distance_to(place) > 1.0) \
				and place.y > 0.2 and place.length() > 2.0 and not camera.is_position_behind(_car.global_position), place)
		places.append(place)

	_start_over()
	_check("starting over brings the HUD and the camera back", root.get_camera_3d() is ChaseCamera and (_find("CarLayer") as Control).visible)
	_check("and counts from 0", stats.best_split < 0.0 and stats.top_speed == 0.0)
	await _seconds_until(func() -> bool: return _race.get_state() == RaceRun.State.RUNNING)
	for turn: Array in [[false, 1], [true, 1], [true, 2], [true, 3], [false, 3], [false, 0], [true, 1], [false, 1]]:
		_car.spin_updated.emit(turn[0], turn[1])
	_check("two spins: 540 and 180 degrees", stats.spins == 2 and stats.spin_half_turns == 4, [stats.spins, stats.spin_half_turns])
	_car.drift_level_changed.emit(3)
	_car.drift_chain_updated.emit(5, 0.0, 0.0)
	_car.drift_chain_updated.emit(1, 0.0, 0.0)
	_check("and the best combo", stats.best_multiplier == 9 and stats.longest_chain == 5, [stats.best_multiplier, stats.longest_chain])


func _test_finish_drifting() -> void:
	print("\nCrossing the finish in a drift")
	await _go_near_the_finish()
	_car._speed = 60.0
	_driver.commands.throttle = 1.0
	_driver.commands.steer = 1.0
	_driver.commands.handbrake = true
	await _seconds_until(_car.is_drifting)
	_car._chain_duration = _car.settings.drift_level_times[1] + 0.1
	_car.score._at_risk = 1000.0
	_car.score._total = 500
	var crashes := [0]
	_car.crashed.connect(func() -> void: crashes[0] += 1)
	await _seconds_until(func() -> bool: return not _results.is_empty())
	_check("it arrives drifting, without a crash", _car.is_drifting() and crashes[0] == 0, crashes)
	_check("the points at risk count, multiplied", _results.size() == 1 and _results[0][1] >= 500 + 3000, _results)
	_check("and nothing is left at risk", _car.score.get_points_at_risk() == 0.0)


func _test_after_finish() -> void:
	print("\nAfter the finish")
	var total := _car.score.get_total()
	_driver.commands.throttle = 1.0
	var seconds := await _seconds_until(func() -> bool: return absf(_speed) < 1.0)
	_check("the car stops, even accelerating", seconds < 6.0, seconds)
	await _ticks(60)
	_check("and stays there", absf(_speed) < 1.0, _speed)
	_car.respawn_at(_car.global_transform)
	await _ticks(5)
	_check("the score doesn't change anymore", _car.score.get_total() == total, [total, _car.score.get_total()])
	_start_over()
	await _ticks(2)
	_check("starting over gives the car back to the player", _car.input_source == _driver)
	_check("hides the result", not (_find("Panel") as Control).visible)
	_check("and everything is 0", _car.score.get_total() == 0 and _race.get_time() == 0.0 and _race.get_state() == RaceRun.State.COUNTDOWN)


func _test_missed_checkpoint() -> void:
	print("\nWithout a checkpoint")
	await _go_near_the_finish()
	_race._crossed -= 1
	_missed = 0
	_car._speed = 50.0
	_driver.commands.throttle = 1.0
	await _seconds_until(func() -> bool: return _car.progress.get_travelled() > _length * 3.0 + 1.0)
	_check("the race goes on", _results.is_empty() and _race.get_state() == RaceRun.State.RUNNING)
	_check("and the screen says why, once", _missed == 1 and (_find("MissedLabel") as Label).visible, _missed)


func _test_starting_over_anytime() -> void:
	print("\nStarting over")
	for stage: String in ["in the countdown", "in the race", "after a fall"]:
		_start_over()
		await _ticks(40)
		if stage != "in the countdown":
			await _seconds_until(func() -> bool: return _race.get_state() == RaceRun.State.RUNNING)
			_driver.commands.throttle = 1.0
			await _ticks(90)
		if stage == "after a fall":
			_car.respawn_at(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, -20.0)))
			await _ticks(5)
			_check("a fall doesn't bring the countdown back", _race.get_state() == RaceRun.State.RUNNING and not _car.is_held)
		_start_over()
		await _ticks(2)
		_check("%s: back to 3, standing still" % stage, _numbers == [3] and _speed == 0.0 and _race.get_time() == 0.0, [_numbers, _speed])


func _test_plane() -> void:
	print("\nThe plane")
	_track.free()
	_track = load(TestTrack.TRACKS[&"test_track_1"]).instantiate()
	_car = _track.get_node("%PlayerCar")
	_car.settings = load("res://game_settings.tres").duplicate()
	root.add_child(_track)
	await _ticks(5)
	_check("has no race and no countdown", _car.race.get_state() == RaceRun.State.FREE and not _car.is_held)
	_check("and nothing on the screen", not (_find("StartLabel") as Label).visible and not (_find("Panel") as Control).visible)


func _start_over() -> void:
	_numbers.clear()
	_driver.commands = CarCommands.new()
	_car.reset_to((_track.get_node("%Start") as Marker3D).global_transform)


## In the last lap, with every checkpoint crossed.
func _go_near_the_finish() -> void:
	_start_over()
	await _seconds_until(func() -> bool: return _race.get_state() == RaceRun.State.RUNNING)
	var center := _curve.sample_baked(_length - 35.0)
	_car._appear_at(Transform3D(Basis.looking_at(_curve.sample_baked(_length - 34.0) - center), center + Vector3.UP * 0.05), 0.0)
	await _ticks(2)
	_car.progress._travelled += _length * 3.0 if _car.progress.get_travelled() < 0.0 else _length * 2.0
	_race._crossed = _car.checkpoints.distances.size() * 3
	_results.clear()
	await _ticks(1)


## Aims at a point ahead on the centerline.
func _drive() -> void:
	var target := _car.progress.get_point_ahead(maxf(_speed * 0.6, 12.0)) - _car.global_position
	_driver.commands.throttle = 1.0
	_driver.commands.steer = clampf(angle_difference(_car.get_travel_yaw(), atan2(-target.x, -target.z)) * 4.0, -1.0, 1.0)


func _find(node: String) -> Node:
	return _car.find_child(node, true, false)
