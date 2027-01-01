extends "res://tests/car_test.gd"
## Checkpoints pay by speed, in order and once per lap. Run from the project folder with:
##   godot --headless --fixed-fps 60 --path . -s tests/test_checkpoints.gd

var _progress: TrackProgress
var _checkpoints: CheckpointProgress
var _route: CheckpointRoute
var _distances: Array[float]
var _length := 0.0
var _crossed: Array[int] = []
var _earned: Array = [] ## [points, is_at_risk]


func _get_track_path() -> String:
	return TestTrack.TRACKS[&"test_track_2"]


func _run_tests() -> void:
	_progress = _car.progress
	_checkpoints = _car.checkpoints
	_route = _track.get_node("%Checkpoints")
	_distances = _route.get_distances()
	_length = _progress.line.curve.get_baked_length()
	_checkpoints.checkpoint_crossed.connect(func(index: int) -> void: _crossed.append(index))
	_car.score.checkpoint_points_earned.connect(func(points: float, is_at_risk: bool) -> void: _earned.append([points, is_at_risk]))
	await _test_arches()
	await _test_real_driving()
	await _test_real_drift()
	_car.set_physics_process(false)
	await _test_speed()
	await _test_drifting()
	await _test_whole_laps()
	await _test_going_back()
	await _test_skipping()
	await _test_restart()
	await _test_open_track()
	_car.set_physics_process(true)
	await _test_plane()


func _test_arches() -> void:
	print("\nArches")
	await _restart()
	var arches := _route.get_checkpoints()
	_check("there are several, in order", arches.size() >= 4 and _distances[0] > 0.0 and _distances.back() < _length, _distances)
	for i in arches.size():
		var place := _progress.line.curve.sample_baked(_distances[i])
		_check("%d stands on the road" % (i + 1), arches[i].global_position.distance_to(place) < 0.1 and arches[i].text == str(i + 1))
	_check("only the first one is lit", _get_lit() == [0], _get_lit())


## With the real car, on the first straight.
func _test_real_driving() -> void:
	print("\nDriving through one")
	_checkpoints.distances = [100.0, 1000.0]
	await _restart()
	_clear()
	_car._speed = 200.0 / 3.6
	_driver.commands.throttle = 1.0
	await _seconds_until(func() -> bool: return not _earned.is_empty())
	var expected := 500.0 * _car.get_speed() * 3.6 / 200.0
	_check("pays by speed, straight to the total", absf(_car.score.get_total() - expected) < 6.0 and not _earned[0][1], [_car.score.get_total(), expected])
	_check("nothing at risk", _car.score.get_points_at_risk() == 0.0)
	await _ticks(20)
	var label: Label = _car.find_child("CheckpointLabel", true, false)
	_check("the HUD says it", label.modulate.a > 0.9 and "+" in label.text, label.text)
	_check("it sounds", (_car.get_node("CarSound/Checkpoint") as AudioStreamPlayer).playing)
	await _ticks(120)
	_check("and the message goes away", label.modulate.a < 0.01)


func _test_real_drift() -> void:
	print("\nDrifting through one")
	_checkpoints.distances = [25.0, 1000.0]
	await _restart()
	_clear()
	_car._speed = 40.0
	_driver.commands.throttle = 1.0
	_driver.commands.steer = 1.0
	_driver.commands.handbrake = true
	await _seconds_until(func() -> bool: return not _earned.is_empty())
	if _earned.is_empty():
		_check("reaches it drifting", false, _progress.get_lap_distance())
		_checkpoints.distances = _distances
		return
	_check("joins the points at risk", _earned[0][1] and _car.score.get_total() == 0, _earned)
	await _ticks(5)
	var at_risk := _car.score.get_points_at_risk()
	_driver.commands = CarCommands.new()
	await _ticks(2)
	_check("and is safe after letting go", _car.score.get_total() >= roundi(at_risk) and at_risk > _earned[0][0], [at_risk, _car.score.get_total()])
	_checkpoints.distances = _distances


func _test_speed() -> void:
	print("\nPoints by speed")
	for kmh: float in [100.0, 200.0, 600.0]:
		await _start_at(_distances[0] - 20.0)
		await _move_along(_distances[0] - 20.0, _distances[0] + 20.0, kmh)
		_check("%.0f km/h" % kmh, _crossed == [0] and _car.score.get_total() == roundi(500.0 * kmh / 200.0), _car.score.get_total())


func _test_drifting() -> void:
	print("\nPoints on a drift with X9")
	await _start_at(_distances[0] - 20.0)
	_car.score._was_drifting = true
	await _move_along(_distances[0] - 20.0, _distances[0] + 20.0, 200.0)
	_check("wait at risk", is_equal_approx(_car.score.get_points_at_risk(), 500.0) and _car.score.get_total() == 0)
	_car.score._multiplier = 9
	_car.score._bank()
	_check("and get multiplied", _car.score.get_total() == 4500, _car.score.get_total())


func _test_whole_laps() -> void:
	print("\nThree laps")
	var in_order: Array[int] = []
	for lap in 3:
		for i in _distances.size():
			in_order.append(i)
	for kmh: float in [220.0, 600.0]:
		await _start_at(0.0)
		await _move_along(0.0, _length * 3.0, kmh)
		_check("%.0f km/h: each one once per lap, in order" % kmh, _crossed == in_order, _crossed)
	_check("the first one is lit again", _get_lit() == [0], _get_lit())


func _test_going_back() -> void:
	print("\nGoing back to collect again")
	var first := _distances[0]
	await _start_at(first - 20.0)
	for i in 3:
		await _move_along(first - 20.0, first + 20.0, 200.0)
		await _move_along(first + 20.0, first - 20.0, 200.0)
	_check("pays only once", _crossed == [0], _crossed)

	# After the last one, the first of the next lap is waiting: it can't be reached in reverse.
	await _start_at(0.0)
	await _move_along(0.0, _length - 20.0, 600.0)
	var before := _crossed.size()
	await _move_along(_length - 20.0, first - 20.0, 600.0)
	await _move_along(first - 20.0, first + 20.0, 600.0)
	_check("nor going back a whole lap", _crossed.size() == before, _crossed)

	await _start_at(20.0)
	await _move_along(20.0, _distances.back() - _length - 20.0, 600.0)
	await _move_along(_distances.back() - _length - 20.0, 20.0, 600.0)
	_check("nor leaving the start in reverse", _crossed.is_empty(), _crossed)


## Like cutting across the grass on a track without walls.
func _test_skipping() -> void:
	print("\nSkipping one")
	await _start_at(0.0)
	await _move_along(0.0, _distances[0] + 20.0, 600.0)
	_place(_distances[1] + 20.0)
	await _ticks(2)
	await _move_along(_distances[1] + 20.0, _distances[2] + 20.0, 600.0)
	_check("the skipped one doesn't count, nor the ones after", _crossed == [0], _crossed)
	_check("and is still lit", _get_lit() == [1], _get_lit())
	await _move_along(_distances[2] + 20.0, _distances[1] - 20.0, 600.0)
	await _move_along(_distances[1] - 20.0, _distances[2] + 20.0, 600.0)
	_check("going back for it fixes it", _crossed == [0, 1, 2], _crossed)


func _test_restart() -> void:
	print("\nBack to the start")
	await _start_at(0.0)
	await _move_along(0.0, _distances[1] + 20.0, 600.0)
	await _restart()
	_check("starts from the first one", _checkpoints.get_next() == 0 and _get_lit() == [0] and _car.score.get_total() == 0)


func _test_open_track() -> void:
	print("\nA track from one point to another")
	var circuit := _progress.line
	var road := Path3D.new()
	road.curve = Curve3D.new()
	road.curve.add_point(Vector3.ZERO)
	road.curve.add_point(Vector3(0.0, 0.0, -500.0))
	_track.add_child(road)
	_progress.line = road
	_checkpoints.distances = [100.0, 300.0]
	_car.started_over.emit()
	_clear()
	for z in range(0, 500, 3):
		_car.global_position = Vector3(0.0, 0.05, -z)
		await _ticks(1)
	_check("none left at the end", _crossed == [0, 1] and _checkpoints.get_next() == -1 and _get_lit().is_empty(), _crossed)
	_progress.line = circuit
	road.free()


func _test_plane() -> void:
	print("\nThe plane, without checkpoints")
	_track.free()
	_track = load(TestTrack.TRACKS[&"test_track_1"]).instantiate()
	root.add_child(_track)
	_car = _track.get_node("%PlayerCar")
	await _ticks(30)
	_check("works the same", _car.checkpoints.get_next() == -1)


func _start_at(offset: float) -> void:
	_place(offset)
	_car.teleported.emit()
	_car.started_over.emit()
	await _ticks(2)
	_clear()


func _clear() -> void:
	_crossed.clear()
	_earned.clear()


func _move_along(from: float, to: float, kmh: float) -> void:
	var step := kmh / 3.6 * TICK * signf(to - from)
	var offset := from
	while (to - offset) * step > 0.0:
		offset += step
		_place(offset)
		_car._speed = kmh / 3.6
		await _ticks(1)


func _place(offset: float) -> void:
	_car.global_position = _progress.line.curve.sample_baked(fposmod(offset, _length)) + Vector3.UP * 0.05


## Which arches have the curtain of light.
func _get_lit() -> Array[int]:
	var lit: Array[int] = []
	var arches := _route.get_checkpoints()
	for i in arches.size():
		if arches[i].is_highlighted:
			lit.append(i)
	return lit
