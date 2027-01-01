extends "res://tests/test_mountain_track.gd"
## Ramps of the mountain: fast cars land every jump and can go on, slow ones fall,
## and it is worth it in time and in points.
##   godot --headless --fixed-fps 60 --path . -s tests/test_jumps.gd

var _landings := 0
var _crashes := 0


func _run_tests() -> void:
	_prepare()
	_car.jump_landed.connect(func(_ramp: JumpRamp) -> void: _landings += 1)
	_car.crashed.connect(func() -> void: _crashes += 1)
	for ramp: JumpRamp in _track.get_node("%Ramps").get_children():
		await _test_ramp(ramp)
	await _test_shortcuts_are_faster()
	await _test_nothing_stops_the_car()
	await _test_bad_aim()
	await _test_hitting_the_mountain()


func _test_ramp(ramp: JumpRamp) -> void:
	print("\n%s, %.0f m" % [ramp.name, ramp.get_landing().distance_to(ramp._end)])
	var road := ramp.landing_distance + 40.0 - (ramp.distance - 40.0)
	for kmh: float in [ramp.min_speed + 10.0, 220.0, 320.0, 450.0]:
		await _take(ramp, kmh, 0.0)
		var lost := kmh - _speed * KMH
		_check("%.0f km/h: lands on the road" % kmh, _landings == 1 and _get_side() > -_half_road and _get_side() < 18.0,
				[_landings, _get_offset(), _get_side()])
		var highest := 0.0
		for i in 20:
			_drive(false)
			await physics_frame
			highest = maxf(highest, _get_height())
			if i == 10:
				_check("without bouncing", _get_height() < 0.4, _get_height())
		_check("it stays down", highest < 1.5, highest)
		_check("without losing much speed", lost < kmh * 0.12, lost)
		_check("it pays once", _score.get_total() > 1000, _score.get_total())
		_crashes = 0
		var ticks := 0
		while _get_offset() < ramp.landing_distance + 40.0 and ticks < 600:
			_drive(false)
			await physics_frame
			ticks += 1
		if kmh <= 320.0:
			_check("and the car goes on", ticks < 600 and _respawns == 0 and (_crashes == 0 or kmh > 220.0), [ticks * TICK, _respawns, _crashes, _get_offset()]) # Much faster, touching the rock is a fair risk.
		if kmh == 220.0:
			var index := 0
			while _car.checkpoints.distances[index] < ramp.landing_distance + 40.0:
				index += 1
			_crossed.clear()
			_car.checkpoints._set_next(index)
			while _crossed.is_empty() and ticks < 1800:
				_drive(false)
				await physics_frame
				ticks += 1
			_check("the next checkpoint counts", _crossed == [index], _crossed)
	for checkpoint: float in _car.checkpoints.distances:
		if checkpoint > ramp.distance - 20.0 and checkpoint < ramp.landing_distance + 45.0:
			_check("no checkpoint is skipped by the shortcut", false, checkpoint)
	await _take(ramp, ramp.min_speed - 60.0, 0.0)
	_check("too slow: falls", _landings == 0 and _respawns == 1, [_landings, _respawns])
	print("info  skips %.0f m of road" % (road - 80.0 - ramp.get_landing().distance_to(ramp._end)))


## From the middle of the road, 130 m before the ramp.
func _test_shortcuts_are_faster() -> void:
	print("\nRamp or road")
	for ramp: JumpRamp in _track.get_node("%Ramps").get_children():
		var seconds: Array[float] = []
		for jumps: bool in [false, true]:
			await _go_to_start()
			_place(ramp.distance - 130.0, 0.0, 0.0, 200.0)
			_landings = 0
			_respawns = 0
			_crashes = 0
			var ticks := 0
			while _get_offset() < ramp.landing_distance + 40.0 and ticks < 900:
				_drive(false)
				if jumps and _landings == 0 and _get_offset() > ramp.distance - 95.0:
					_drive_to_ramp(ramp)
				await physics_frame
				ticks += 1
			seconds.append(ticks * TICK)
			if jumps:
				_check("%s: can be reached from the road" % ramp.name, _landings == 1 and _respawns == 0 and _crashes == 0,
						[_landings, _respawns, _crashes])
		_check("and it is faster", seconds[1] < seconds[0], "%.2f s by the road, %.2f s jumping" % seconds)


## First to where the paint starts, and then along the ramp.
func _drive_to_ramp(ramp: JumpRamp) -> void:
	var along := (_car.global_position - ramp._end).dot(ramp.get_direction())
	var target := ramp._get_point(clampf(along + ramp.length + 18.0, -12.0, 30.0), 0.0)
	var way := target - _car.global_position
	var error := angle_difference(_car.get_travel_yaw(), atan2(-way.x, -way.z))
	_driver.commands.steer = clampf(error * 4.0, -1.0, 1.0)
	_driver.commands.throttle = 1.0
	_driver.commands.brake = 0.0


## Small differences in the way in, because a car could get caught on the surface only sometimes.
func _test_nothing_stops_the_car() -> void:
	print("\nMany ways into every ramp")
	var stopped := 0
	var tries := 0
	for ramp: JumpRamp in _track.get_node("%Ramps").get_children():
		for across: float in [-4.0, -1.3, 2.1, 4.3]:
			for turn: float in [-4.0, 0.0, 3.0]:
				for kmh: float in [93.0, 171.0, 223.0, 307.0]:
					await _go_to_start()
					var direction := ramp.get_direction().rotated(Vector3.UP, deg_to_rad(turn))
					_car._appear_at(Transform3D(Basis.looking_at(direction), ramp._get_point(-15.0, across) + Vector3.UP * 0.05), kmh / KMH)
					_driver.commands.throttle = 1.0
					var ticks := 0
					while not _car.is_falling() and ticks < 120 and _speed * KMH > kmh * 0.8:
						await physics_frame
						ticks += 1
					tries += 1
					stopped += int(not _car.is_falling())
	_check("the car always gets to fly, %d tries" % tries, stopped == 0, stopped)


func _test_bad_aim() -> void:
	print("\nBad aim")
	var ramp: JumpRamp = _track.get_node("%Ramps").get_child(1)
	await _take(ramp, 220.0, -25.0)
	_check("misses the road, and comes back", _landings == 0 and _respawns == 1, [_landings, _respawns])


func _get_height() -> float:
	return _car.global_position.y - _curve.get_closest_point(_car.global_position).y


func _test_hitting_the_mountain() -> void:
	print("\nFlying into the rock")
	var wrecks := [0]
	_car.wrecked.connect(func() -> void: wrecks[0] += 1)
	for height: float in [4.0, 10.0, 18.0]:
		for kmh: float in [120.0, 300.0]:
			await _go_to_start()
			_place(1060.0, 0.0, 60.0, 0.0)
			_car.global_position.y += height
			_respawns = 0
			wrecks[0] = 0
			_score._total = 1000
			var moving := -_car.global_basis.z * kmh / KMH
			_car.fall.start(_car.global_transform, moving, Vector3.ZERO)
			await _seconds_until(func() -> bool: return wrecks[0] > 0 or _respawns > 0)
			_check("%.0f m high at %.0f km/h: it is a crash" % [height, kmh], wrecks[0] == 1, wrecks[0])
			await _ticks(20)
			_check("the car doesn't bounce away", _car.velocity.length() < kmh / KMH * 0.5, _car.velocity.length() * KMH)
			_driver.commands.throttle = 1.0
			var seconds := await _seconds_until(func() -> bool: return _respawns > 0)
			_check("and comes back without points", seconds < 1.5 and _score.get_total() == 0, [seconds, _score.get_total()])
			_check("only one crash", wrecks[0] == 1, wrecks[0])


## Drives over the ramp, turned some degrees from it. + = left. Waits until the car lands or comes back.
func _take(ramp: JumpRamp, kmh: float, degrees: float) -> void:
	await _go_to_start()
	var direction := ramp.get_direction().rotated(Vector3.UP, deg_to_rad(degrees))
	var from := ramp._get_point(-14.0, 0.0) if is_zero_approx(degrees) else ramp._get_point(8.0, 0.0)
	_car._appear_at(Transform3D(Basis.looking_at(direction), from + Vector3.UP * 0.05), kmh / KMH)
	_landings = 0
	_respawns = 0
	_driver.commands.throttle = 1.0 if kmh > 100.0 else 0.0
	await _seconds_until(func() -> bool: return _landings > 0 or _respawns > 0)
