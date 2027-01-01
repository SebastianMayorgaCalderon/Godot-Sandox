extends "res://tests/test_mountain_track.gd"
## Going over an edge: the car tips towards the side that goes first, its heavy
## nose drops, and it always ends up driving again.
##   godot --headless --fixed-fps 60 --path . -s tests/test_car_fall.gd

const EDGE := 17.5  ## Meters from the center line where the ground ends.


func _run_tests() -> void:
	_prepare()
	await _test_saving_it()
	await _test_hanging()
	await _test_arc()
	await _test_angles()
	await _test_rolling()
	await _test_nobody_drives_it()
	await _test_slow_falls()
	await _test_clipping_the_edge()


func _test_saving_it() -> void:
	print("\nSteering back with wheels in the air")
	# Speed, angle towards the edge, whether it steers back, and whether it must fall.
	var cases := [
		[50.0, 15.0, true, false], [100.0, 10.0, true, false], [150.0, 6.0, true, false], [220.0, 3.0, true, false],
		[150.0, 25.0, true, true], [220.0, 15.0, true, true], [100.0, 6.0, false, true],
	]
	for case: Array in cases:
		await _go_to_start()
		_place(60.0, 14.5, -case[1], case[0])
		_driver.commands.throttle = 1.0
		var hung := false
		var ticks := 0
		while ticks < 150 and not _car.is_falling() and not (hung and _get_side() < 13.0):
			await physics_frame
			ticks += 1
			if _car.get_hanging_side() != Vector2.ZERO:
				hung = true
				_driver.commands.steer = 1.0 if case[2] else 0.0
		_check("%.0f km/h, %.0f degrees, %s: %s" % [case[0], case[1], "steering back" if case[2] else "not steering",
				"falls" if case[3] else "is saved"], hung and _car.is_falling() == case[3], [hung, _get_side()])


func _test_hanging() -> void:
	print("\nTwo wheels over the edge")
	await _go_to_start()
	_place(100.0, EDGE - 0.5, 0.0, 0.0)
	await _ticks(60)
	var model: Node3D = _car.get_node("CarModel")
	_check("it stays there", not _car.is_falling() and _car.get_hanging_side().is_equal_approx(Vector2(1.0, 0.0)), _car.get_hanging_side())
	_check("leaning towards the drop", rad_to_deg(model.rotation.z) < -6.0, rad_to_deg(model.rotation.z))
	_place(100.0, 0.0, 0.0, 0.0)
	await _ticks(10)
	_check("and straight on the road", is_zero_approx(model.rotation.z), model.rotation.z)


func _test_arc() -> void:
	print("\nFlying off")
	var distances: Array[float] = []
	for kmh: float in [40.0, 200.0]:
		await _go_over(kmh, 0.0)
		var from := _car.global_position
		await _ticks(60)
		var moved := _car.global_position - from
		distances.append(Vector2(moved.x, moved.z).length())
		_check("%.0f km/h: falls about the same height in a second" % kmh, moved.y < -9.0 and moved.y > -13.5, moved.y)
	_check("but the fast one gets much further", distances[1] > distances[0] * 4.0, distances)


func _test_angles() -> void:
	print("\nTipping")
	# Name, where the car faces while it moves straight over the edge, and the side that must dip.
	var cases := [
		["nose first", 0.0, Vector3.FORWARD], ["tail first", 180.0, Vector3.BACK],
	]
	for case: Array in cases:
		await _go_over(100.0, case[1])
		await _ticks(12)
		var dip := (_car.global_basis * (case[2] as Vector3)).y
		_check("%s: that side dips" % case[0], dip < -0.1, dip)
		var lowest_nose := 0.0
		var height := _car.global_position.y
		while _car.is_falling():
			lowest_nose = minf(lowest_nose, -_car.global_basis.z.y)
			height = minf(height, _car.global_position.y)
			await physics_frame
		_check("and then the nose goes down", lowest_nose < -0.45, lowest_nose)
		await _ticks(10)
		_check("it comes back on its wheels", _car.is_touching_ground() and _car.global_basis.y.y > 0.95, _car.global_basis.y.y)


func _test_rolling() -> void:
	print("\nOff by one side")
	# Name, speed along the road, and speed sliding out.
	for case: Array in [["slowly along the edge", 30.0, 3.0], ["fast along the edge", 200.0, 15.0], ["sliding sideways", 0.0, 60.0]]:
		await _go_to_start()
		_place(100.0, EDGE - 0.6, 0.0, 0.0)
		var out := Vector3(case[2], 0.0, -case[1]) / KMH
		_car._travel_yaw = atan2(-out.x, -out.z)
		_car._speed = out.length()
		_car._recovery_rate = 0.0
		await _seconds_until(func() -> bool: return _car.is_falling())
		var rolled := 0.0
		var lowest_nose := 0.0
		var last_side := _car.global_basis.x
		_respawns = 0
		var seconds := 0.0
		while _respawns == 0 and seconds < 5.0:
			await physics_frame
			seconds += TICK
			if _respawns == 0:
				var axis := -_car.global_basis.z
				rolled += rad_to_deg(last_side.signed_angle_to(_car.global_basis.x, axis))
				last_side = _car.global_basis.x
				lowest_nose = minf(lowest_nose, axis.y)
		_check("%s: rolls towards the drop" % case[0], rolled > 120.0, rolled)
		_check("without diving nose first", lowest_nose > -0.6, lowest_nose)
		_check("and comes back sooner than before", seconds < 2.2, seconds)


func _test_nobody_drives_it() -> void:
	print("\nIn the air")
	var paths: Array[Vector3] = []
	for steer: float in [0.0, 1.0]:
		await _go_over(100.0, 0.0)
		_driver.commands.steer = steer
		_driver.commands.throttle = 1.0
		await _ticks(40)
		paths.append(_car.global_position)
	_check("steering and accelerating do nothing", paths[0].distance_to(paths[1]) < 0.1, paths)
	var camera: Camera3D = _car.get_node("Camera3D")
	_check("the camera stays above, looking down", camera.global_position.y > _car.global_position.y + 3.5
			and camera.global_basis.z.y > 0.2, camera.global_position.y - _car.global_position.y)


func _test_slow_falls() -> void:
	print("\nSlowly over the edge")
	for facing: float in [0.0, 90.0, 180.0]:
		for kmh: float in [4.0, 15.0]:
			await _go_over(kmh, facing)
			_respawns = 0
			var warnings := [0]
			var count := func(is_wrong: bool) -> void: warnings[0] += int(is_wrong)
			_car.progress.wrong_way_changed.connect(count)
			var seconds := await _seconds_until(func() -> bool: return _respawns > 0)
			_car.progress.wrong_way_changed.disconnect(count)
			_check("without a wrong way warning", warnings[0] == 0, warnings[0])
			_check("%.0f km/h, facing %.0f: falls and comes back" % [kmh, facing], seconds < 4.2, seconds)


func _test_clipping_the_edge() -> void:
	print("\nClipping the edge and coming back to the road")
	await _go_to_start()
	_place(100.0, EDGE - 0.3, 0.0, 100.0)
	_respawns = 0
	_car.fall.start(_car.global_transform, _car.velocity + Vector3.LEFT * 6.0, Vector3.ZERO)
	await _ticks(30)
	_check("it lands and goes on", not _car.is_falling() and _respawns == 0 and _speed * KMH > 70.0, _speed * KMH)
	await _ticks(30)
	_check("on its wheels", _car.is_touching_ground() and _car.global_basis.y.y > 0.98, _car.global_basis.y.y)


## Moves the car over the edge, across the road. [param facing] is in degrees from there, + = left.
func _go_over(kmh: float, facing: float) -> void:
	await _go_to_start()
	_place(110.0, EDGE - 1.0, -90.0, kmh)
	_car.global_rotation.y += deg_to_rad(facing)
	_car._recovery_rate = 0.0
	var ticks := 0
	while not _car.is_falling() and ticks < 300:
		_car._speed = kmh / KMH
		await physics_frame
		ticks += 1
