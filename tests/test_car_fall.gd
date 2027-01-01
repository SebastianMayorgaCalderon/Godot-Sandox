extends "res://tests/test_mountain_track.gd"
## Going over an edge: the car tips towards the side that goes first, its heavy
## nose drops, and it always ends up driving again.
##   godot --headless --fixed-fps 60 --path . -s tests/test_car_fall.gd

const EDGE := 17.5  ## Meters from the center line where the ground ends.


func _run_tests() -> void:
	_prepare()
	await _test_angles()
	await _test_nobody_drives_it()
	await _test_slow_falls()
	await _test_clipping_the_edge()


func _test_angles() -> void:
	print("\nTipping")
	# Name, where the car faces while it moves straight over the edge, and the side that must dip.
	var cases := [
		["nose first", 0.0, Vector3.FORWARD], ["left side first", -90.0, Vector3.LEFT],
		["right side first", 90.0, Vector3.RIGHT], ["tail first", 180.0, Vector3.BACK],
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
		_check("and then the nose points down", lowest_nose < -0.75, lowest_nose)
		await _ticks(10)
		_check("it comes back on its wheels", _car.is_touching_ground() and _car.global_basis.y.y > 0.95, _car.global_basis.y.y)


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
	_check("the camera stays above, looking down", camera.global_position.y > _car.global_position.y + 5.0
			and camera.global_basis.z.y > 0.3, camera.global_position.y - _car.global_position.y)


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
