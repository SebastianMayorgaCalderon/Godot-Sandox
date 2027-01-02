extends "res://tests/car_test.gd"
## Mountain track: it can be driven to the end, the rock is solid, the edge lets
## cars fall, and a fall brings the car back to the last checkpoint.
##   godot --headless --fixed-fps 60 --path . -s tests/test_mountain_track.gd

const KMH := 3.6
const LOOK_AHEAD := 0.6  ## Seconds the scripted driver looks ahead.

var _curve: Curve3D
var _half_road := 0.0
var _score: DriftScore
var _crossed: Array[int] = []
var _respawns := 0
var _restarts := 0


func _get_track_path() -> String:
	return TestTrack.TRACKS[&"test_track_3"]


func _run_tests() -> void:
	_prepare()
	await _test_descents()
	await _test_rock_is_solid()
	await _test_gallery()
	await _test_race_data()
	await _test_falls()
	await _test_fall_before_any_checkpoint()
	await _test_fall_while_drifting()
	await _test_finish()
	await _test_keys()


func _prepare() -> void:
	_curve = (_track.get_node("%Centerline") as Path3D).curve
	_half_road = (_track as RoadTrack).road_width * 0.5
	_score = _car.find_children("*", "DriftScore", true, false)[0]
	_car.checkpoints.checkpoint_crossed.connect(func(index: int) -> void: _crossed.append(index))
	_car.teleported.connect(func() -> void: _respawns += 1)
	_car.started_over.connect(func() -> void: _restarts += 1)


func _test_descents() -> void:
	print("\nDescents from a standstill")
	var finish := (_track.get_node("%FinishArch") as TrackArch).distance
	for drifts: bool in [false, true]:
		await _go_to_start()
		_crossed.clear()
		_respawns = 0
		var ticks := 0
		var in_air := 0
		var top := 0.0
		var farthest := 0.0
		var drift_ticks := 0
		while _get_offset() < finish and ticks < 7200:
			_drive(drifts)
			await physics_frame
			ticks += 1
			in_air += int(not _car.is_touching_ground())
			drift_ticks += int(_car.is_drifting())
			top = maxf(top, _speed)
			farthest = maxf(farthest, absf(_get_side()))
		var name := "drifting" if drifts else "gripping"
		_check("%s reaches the finish" % name, ticks < 7200,
				"%.1f s, top %.0f km/h, %.1f m from the center, %.1f s drifting" % [ticks * TICK, top * KMH, farthest, drift_ticks * TICK])
		_check("without falling", _respawns == 0, _respawns)
		_check("the car stays on the road, without jumping", in_air == 0, in_air)
		_check("every checkpoint counts once, in order", _crossed == range(14), _crossed)
		await _ticks(2)
		var time := _car.race.get_time()
		_check("the race is over, with its time", _car.race.get_state() == RaceRun.State.FINISHED and absf(time - ticks * TICK) < 0.3, [time, ticks * TICK])
		await _seconds_until(func() -> bool: return absf(_speed) < 1.0)
		_check("the car stops by itself on the road", _respawns == 0 and absf(_speed) < 1.0 and _get_offset() < 3200.0, [_get_offset(), _get_side()])
		_check("the time stays", _car.race.get_time() == time)


func _test_rock_is_solid() -> void:
	print("\nRock")
	var escaped := 0
	for kmh: float in [144.0, 300.0, 600.0]:
		for angle: float in [5.0, 20.0, 45.0, 90.0]:
			for place in 12:
				await _throw(150.0 + place * 240.0, angle, kmh)
				for i in 40:
					await physics_frame
					if _get_side() < -_half_road:
						escaped += 1
						break
	_check("no car gets through", escaped == 0, escaped)


func _test_gallery() -> void:
	print("\nThe steel gallery has walls on both sides")
	for degrees: float in [-40.0, 40.0]:
		for kmh: float in [150.0, 350.0]:
			await _go_to_start()
			_place(2745.0, 0.0, degrees, kmh)
			var fell := false
			var widest := 0.0
			for i in 60:
				await physics_frame
				fell = fell or _car.is_falling()
				if _get_offset() < 2830.0:
					widest = maxf(widest, absf(_get_side()))
			_check("%+.0f degrees at %.0f km/h: stays on the road" % [degrees, kmh], not fell and widest < 15.0, widest)


func _test_race_data() -> void:
	print("\nTime and meters left")
	await _go_to_start()
	_check("the finish is 2976 m away", absf(_car.progress.get_remaining() - 2976.0) < 3.0, _car.progress.get_remaining())
	_place(2960.0, 0.0, 0.0, 200.0)
	await _seconds_until(func() -> bool: return _car.progress.get_remaining() <= 0.0)
	await _ticks(2)
	_check("crossing it without the checkpoints doesn't count", _car.race.get_state() == RaceRun.State.RUNNING)
	_check("and the screen says why", (_car.find_child("MissedLabel", true, false) as Label).visible)
	await _go_to_start()
	_check("the time starts again with the race", _car.race.get_time() < 1.0, _car.race.get_time())


func _test_falls() -> void:
	print("\nFalls after a checkpoint")
	var distances := _car.checkpoints.distances
	for index: int in [0, 5, 11]:
		for side: float in [-9.0, 6.0, 14.5]:
			await _go_to_start()
			_car.checkpoints._set_next(index)
			_place(distances[index] - 20.0, side, 0.0, 150.0)
			await _seconds_until(func() -> bool: return _car.checkpoints.get_next() != index)
			_place(_get_offset() + 15.0, 10.0, -90.0, 150.0)
			_score._total = 1234
			_respawns = 0
			_restarts = 0
			_crossed.clear()
			var seconds := await _seconds_until(func() -> bool: return _respawns > 0)
			_driver.commands = CarCommands.new()
			_check("checkpoint %d, %+.0f m: comes back soon" % [index + 1, side], seconds < 4.0, seconds)
			_check("where it was crossed", absf(_get_offset() - distances[index]) < 6.0
					and absf(_get_side() - clampf(side, -11.0, 11.0)) < 1.0, [_get_offset(), _get_side()])
			_check("the score is lost", is_zero_approx(_score.get_total()), _score.get_total())
			_check("the race goes on", _restarts == 0 and _crossed.is_empty(), [_restarts, _crossed])
			await _ticks(5)
			_check("rolling down the road", _car.is_touching_ground() and _speed * KMH > 50.0 and absf(_get_angle_to_road()) < 0.15,
					[_speed * KMH, _get_angle_to_road()])
			if index < 13:
				_crossed.clear()
				var ticks := 0
				while _crossed.is_empty() and ticks < 1200:
					_drive(false)
					await physics_frame
					ticks += 1
				_check("the next checkpoint counts", _crossed == [index + 1], _crossed)


func _test_fall_before_any_checkpoint() -> void:
	print("\nFall before the first checkpoint")
	await _go_to_start()
	await _throw(100.0, -90.0, 150.0)
	_restarts = 0
	await _seconds_until(func() -> bool: return _restarts > 0)
	await _ticks(3)
	_check("back to the start", _get_offset() < 3.0 and absf(_speed) < 1.0, [_get_offset(), _speed])


func _test_fall_while_drifting() -> void:
	print("\nFall in the middle of a drift")
	await _go_to_start()
	_place(310.0, 0.0, 0.0, 200.0)
	await _ticks(40)
	_driver.commands.throttle = 1.0
	_driver.commands.steer = -1.0
	_driver.commands.handbrake = true
	_respawns = 0
	await _seconds_until(func() -> bool: return _respawns > 0)
	_check("nothing of the drift is left", not _car.is_drifting() and is_zero_approx(_car.get_slip_angle())
			and is_zero_approx(_score.get_total()), [_car.get_slip_angle(), _score.get_total()])


## Only the road leads to the finish: falling past it doesn't count.
func _test_finish() -> void:
	print("\nFalling beside the finish")
	var race := _car.race
	var finishes: Array[float] = []
	race.finished.connect(func(time: float, _total: int) -> void: finishes.append(time))
	var finish := _car.progress.finish_distance
	for case: Array in [[40.0, -25.0, 200.0], [25.0, -45.0, 150.0], [15.0, -60.0, 250.0], [60.0, -20.0, 300.0]]:
		await _go_to_start()
		_place(finish - 100.0, 0.0, 0.0, 100.0)
		await _ticks(2)
		race._crossed = _car.checkpoints.distances.size()
		_car.checkpoints._remember_place()
		_place(finish - case[0], _half_road - 1.0, case[1], case[2])
		_respawns = 0
		finishes.clear()
		var farthest := 0.0
		while _respawns == 0 and race._time < 20.0 and finishes.is_empty():
			await _ticks(1)
			farthest = maxf(farthest, _car.progress.get_travelled())
		_check("%.0f m before it at %.0f km/h: not finished" % [case[0], case[2]], finishes.is_empty() and _respawns == 1 and race.get_state() == RaceRun.State.RUNNING, [finishes, farthest - finish])
		while finishes.is_empty() and race._time < 40.0:
			_drive(false)
			await _ticks(1)
		_check("coming back and crossing it does", finishes.size() == 1, finishes)

	print("\nCrossing the finish on the road")
	for side: float in [-_half_road + 2.0, 0.0, _half_road + 1.0]:
		for jump: float in [0.0, 4.0]:
			await _go_to_start()
			_place(finish - 30.0, side, 0.0, 200.0)
			_car.global_position.y += jump
			race._crossed = _car.checkpoints.distances.size()
			finishes.clear()
			await _ticks(60)
			_check("%+.0f m from the center, %.0f m high: finished" % [side, jump], finishes.size() == 1, finishes)


func _test_keys() -> void:
	print("\nKeys")
	await _press(&"reset_to_start")
	_check("R goes back to the start", _get_offset() < 3.0, _get_offset())
	_check("and forgets the checkpoint", not _car.checkpoints.can_respawn())
	root.remove_child(_track)
	_track.queue_free()
	change_scene_to_file(TestTrack.TRACKS[&"test_track_1"])
	await _ticks(3)
	await _press(&"test_track_3")
	_check("3 opens the mountain", current_scene is MountainTestTrack, current_scene)
	_check("at night, with the headlights on", current_scene.get_node("%PlayerCar").lights.is_on)
	await _press(&"test_track_2")
	_check("and off by day", not current_scene.get_node("%PlayerCar").lights.is_on)


func _press(action: StringName) -> void:
	Input.action_press(action)
	await _ticks(2)
	Input.action_release(action)
	await _ticks(4)


func _go_to_start() -> void:
	_driver.commands = CarCommands.new()
	_car.reset_to((_track.get_node("%Start") as Marker3D).global_transform)
	await _ticks(10)


## Starts over at that place, going towards a side. + = the rock, on the left.
func _throw(offset: float, degrees: float, kmh: float) -> void:
	await _go_to_start()
	_place(offset, 0.0, degrees, kmh)


## Moves the car without starting the race over. [param side] is + to the right.
func _place(offset: float, side: float, degrees: float, kmh: float) -> void:
	var center := _curve.sample_baked(offset)
	var direction := _curve.sample_baked(offset + 1.0) - center
	var right := direction.cross(Vector3.UP).normalized()
	_car._appear_at(Transform3D(
			Basis(Vector3.UP, atan2(-direction.x, -direction.z) + deg_to_rad(degrees)), center + right * side + Vector3.UP * 0.05), kmh / KMH)


## Aims at a point ahead on the centerline. Pulls the handbrake in curves if [param drifts].
func _drive(drifts: bool) -> void:
	var ahead := maxf(_speed * LOOK_AHEAD, 12.0)
	var commands := _driver.commands
	commands.throttle = 1.0
	commands.steer = clampf(_get_error(ahead) * 4.0, -1.0, 1.0)
	var curve_ahead := absf(_get_error(ahead * 1.5))
	# Without drifting, tight curves need the brake.
	var is_too_fast := curve_ahead > 0.45 and _speed > 36.0 and not drifts
	commands.throttle = 0.0 if is_too_fast else 1.0
	commands.brake = 1.0 if is_too_fast else 0.0
	var needs_other_side := _car.is_drifting() and commands.steer * _car.get_slip_angle() < 0.0 and absf(commands.steer) > 0.6
	commands.handbrake = drifts and _speed > 15.0 and not needs_other_side \
			and (curve_ahead > 0.2 or (_car.is_drifting() and curve_ahead > 0.08))


## Angle from the path of the car to a point of the centerline. + = left.
func _get_error(ahead: float) -> float:
	var to_target := _curve.sample_baked(_get_offset() + ahead) - _car.global_position
	return angle_difference(_car.get_travel_yaw(), atan2(-to_target.x, -to_target.z))


func _get_angle_to_road() -> float:
	var direction := _car.progress.get_track_direction()
	return angle_difference(_car.get_travel_yaw(), atan2(-direction.x, -direction.z))


func _get_offset() -> float:
	return _curve.get_closest_offset(_car.global_position)


## Meters from the center line. + = towards the edge, on the right.
func _get_side() -> float:
	var offset := _get_offset()
	var direction := _curve.sample_baked(offset + 1.0) - _curve.sample_baked(offset - 1.0)
	return (_car.global_position - _curve.sample_baked(offset)).dot(direction.cross(Vector3.UP).normalized())
