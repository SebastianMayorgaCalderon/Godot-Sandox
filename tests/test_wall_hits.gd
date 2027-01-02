extends "res://tests/car_test.gd"
## What each hit against a wall does, just before and after every limit.
## Run from the project folder with:
##   godot --headless --fixed-fps 60 --path . -s tests/test_wall_hits.gd

const KMH := 3.6
const WALL_FACE := -28.0 ## The side of the wall that faces the car.
const Kind := WallHits.Kind

var _wall: StaticBody3D
var _kinds: Array[int] = []
var _crashes := 0
var _speed_at_hit := 0.0


func _run_tests() -> void:
	_car.settings.coast_drag = 0.0 # It arrives with all its speed.
	_add_wall()
	_car.wall_hit_judged.connect(func(kind: int) -> void:
		_kinds.append(kind)
		_speed_at_hit = _car.get_speed())
	_car.crashed.connect(func() -> void: _crashes += 1)
	await _test_every_limit()
	await _test_judged_by_the_path()
	await _test_scrape_keeps_the_drift()
	await _test_staying_on_the_wall()
	await _test_pause()
	await _test_rebound()
	await _test_rolling_backwards()
	await _test_camera()


func _test_every_limit() -> void:
	for kmh: float in [50.0, 118.0, 123.0, 300.0, 600.0]:
		print("\n%.0f km/h" % kmh)
		for degrees: float in [10.0, 29.0, 31.0, 59.0, 61.0, 89.0]:
			for side: float in [-1.0, 1.0]:
				var expected := Kind.SCRAPE if degrees < 30.0 else Kind.CRASH
				if degrees > 60.0 and kmh >= 120.0:
					expected = Kind.HEAD_ON
				var left := 0.9 if expected == Kind.SCRAPE else 0.5
				if degrees > 60.0:
					left = 0.0 if expected == Kind.HEAD_ON else -_car.wall_rebound
				await _throw(degrees * side, kmh)
				await _seconds_until(func() -> bool: return not _kinds.is_empty())
				var share := _speed_at_hit * KMH / kmh
				_check("%.0f degrees: %s, %.0f%% of the speed left" % [degrees * side, Kind.keys()[expected], left * 100.0],
						not _kinds.is_empty() and _kinds[0] == expected and absf(share - left) < 0.05 and (_crashes > 0) == (expected != Kind.SCRAPE), [_kinds, share])
				_driver.commands.throttle = 1.0
				await _ticks(30)
				if _car.global_position.z < WALL_FACE or _kinds.size() > 1:
					_check("one hit, and it doesn't go through", false, [_car.global_position.z, _kinds])


## A car that is almost sideways in a drift still travels along the wall.
func _test_judged_by_the_path() -> void:
	print("\nFacing the wall, but travelling along it")
	await _throw(12.0, 150.0)
	_car.global_rotation.y += deg_to_rad(-45.0)
	_car._drift_side = -1.0
	_driver.commands.handbrake = true
	await _seconds_until(func() -> bool: return not _kinds.is_empty())
	_check("is a scrape", _kinds == [Kind.SCRAPE], _kinds)


func _test_scrape_keeps_the_drift() -> void:
	print("\nScraping in a drift")
	await _start_drift_near_the_wall()
	_car._chain_duration = 5.5
	await _seconds_until(func() -> bool: return not _kinds.is_empty())
	await _ticks(5)
	_check("the drift and its level continue", _kinds == [Kind.SCRAPE] and _car.is_drifting() and _car.get_drift_level() == 3 and _crashes == 0, [_kinds, _car.get_drift_level()])


func _test_staying_on_the_wall() -> void:
	print("\nThree seconds pushing against the wall")
	for drifts: bool in [false, true]:
		if drifts:
			await _start_drift_near_the_wall()
		else:
			await _throw(15.0, 140.0)
			_driver.commands.steer = -1.0
		_driver.commands.throttle = 1.0
		await _seconds_until(func() -> bool: return not _kinds.is_empty())
		await _ticks(180)
		_check("%s: most of the speed is left" % ("drifting" if drifts else "gripping"), _speed * KMH > 90.0, [_speed * KMH, _kinds])
		_check("without a crash", _crashes == 0 and Kind.CRASH not in _kinds, _crashes)


func _test_pause() -> void:
	print("\nOne crash counts once")
	var hits := WallHits.new(_car.settings)
	var soft := deg_to_rad(10.0)
	var hard := deg_to_rad(45.0)
	_check("a scrape counts", hits.count(soft, 40.0) == Kind.SCRAPE)
	hits.update(0.3)
	_check("the same again doesn't", hits.count(soft, 40.0) == Kind.NONE)
	_check("something worse does", hits.count(hard, 40.0) == Kind.CRASH)
	hits.update(0.45)
	_check("and starts the pause again", hits.count(hard, 40.0) == Kind.NONE and hits.count(soft, 40.0) == Kind.NONE)
	hits.update(0.1)
	_check("after it, they count", hits.count(soft, 40.0) == Kind.SCRAPE)


func _test_rebound() -> void:
	print("\nGetting away")
	await _throw(90.0, 100.0)
	await _seconds_until(func() -> bool: return not _kinds.is_empty())
	var place := _car.global_position.z
	await _ticks(20)
	_check("a slow head-on bounces back", _car.global_position.z - place > 1.0, _car.global_position.z - place)
	await _throw(45.0, 200.0)
	await _seconds_until(func() -> bool: return not _kinds.is_empty())
	_driver.commands.throttle = 1.0
	place = _car.global_position.x
	await _ticks(60)
	_check("after a hard hit it goes on along the wall", absf(_car.global_position.x - place) > 20.0 and absf(_car.get_slip_angle()) < 0.05, [_car.global_position.x - place, _car.get_slip_angle()])


func _test_rolling_backwards() -> void:
	print("\nRolling backwards into the wall")
	for case: Array in [[100.0, Kind.CRASH], [200.0, Kind.HEAD_ON]]:
		await _throw(90.0, case[0])
		_car.global_rotation.y = PI
		_car._travel_yaw = PI
		_car._speed *= -1.0
		await _seconds_until(func() -> bool: return not _kinds.is_empty())
		_check("%.0f km/h: %s" % [case[0], Kind.keys()[case[1]]], _kinds == [case[1]] and _speed_at_hit >= 0.0, [_kinds, _speed_at_hit])
	print("\nIn the middle of a spin")
	await _throw(90.0, 200.0)
	_car._drift_side = 1.0
	_car._is_spinning = true
	_car._spin_angle = PI * 0.9
	_car.global_rotation.y += PI * 0.9
	_driver.commands.handbrake = true
	await _seconds_until(func() -> bool: return not _kinds.is_empty())
	await _ticks(2)
	_check("the spin ends", not _car.is_spinning() and not _car.is_drifting())
	await _ticks(60)
	_check("and the car lines up", absf(_car.get_slip_angle()) < 0.05, _car.get_slip_angle())


func _test_camera() -> void:
	print("\nCamera")
	var last := 0.0
	for case: Array in [[15.0, "a scrape"], [45.0, "a hard hit"], [90.0, "a head-on"]]:
		await _throw(case[0], 200.0)
		await _seconds_until(func() -> bool: return not _kinds.is_empty())
		_check("%s shakes it more than the one before" % case[1], _car.camera._hit_shake > last and _car.camera._get_hit_part() > 0.9, _car.camera._hit_shake)
		last = _car.camera._hit_shake
	await _ticks(40)
	_check("and it stops", _car.camera._get_hit_part() == 0.0)


## Towards the wall at that angle, close enough to hit it right away.
func _throw(degrees: float, kmh: float) -> void:
	_driver.commands = CarCommands.new()
	var side := signf(degrees)
	var yaw := (PI * 0.5 - deg_to_rad(absf(degrees))) * side
	_car.reset_to(Transform3D(Basis(Vector3.UP, yaw), Vector3(0.0, 0.05, WALL_FACE + 5.0)))
	await _ticks(2)
	_kinds.clear()
	_crashes = 0
	_car._speed = kmh / KMH


## Sliding to the left with the wall on its right, and steering towards it.
func _start_drift_near_the_wall() -> void:
	await _throw(12.0, 160.0)
	_driver.commands.steer = -1.0
	_driver.commands.handbrake = true
	_driver.commands.throttle = 1.0
	await _ticks(1)
	_car._turn_rate = -1.0
	_car._start_drift()


## The plane has no walls, so this adds one across the road.
func _add_wall() -> void:
	_wall = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(4000.0, 4.0, 4.0)
	_wall.add_child(shape)
	_track.add_child(_wall)
	_wall.global_position = Vector3(0.0, 0.0, -30.0)
