extends "res://tests/car_test.gd"
## Curved track: solid walls at any speed, softer angles glide, and the track can
## be finished both gripping and drifting.
##   godot --headless --fixed-fps 60 --path . -s tests/test_curved_track.gd

const KMH := 3.6
const LOOK_AHEAD := 0.6  ## Seconds the scripted driver looks ahead.

var _curve: Curve3D
var _half_road := 0.0
var _farthest_from_center := 0.0


func _get_track_path() -> String:
	return TestTrack.TRACKS[&"test_track_2"]


func _run_tests() -> void:
	_curve = (_track.get_node("%Centerline") as Path3D).curve
	_half_road = (_track as CurvedTestTrack).road_width * 0.5
	await _test_start()
	await _test_walls_are_solid()
	await _test_hits()
	await _test_scraping_around_the_curves()
	await _test_getting_unstuck()
	await _test_release_into_wall()
	await _test_hit_while_spinning()
	await _test_laps()
	await _test_minimap()
	await _test_switching_tracks()


func _test_start() -> void:
	print("\nTrack")
	await _restart()
	_check("the car rests on the road", absf(_car.global_position.y) < 0.1, _car.global_position.y)
	print("info  %.0f m long" % _curve.get_baked_length())


## Throws the car at both walls all around the track.
func _test_walls_are_solid() -> void:
	print("\nWalls")
	for drifts: bool in [false, true]:
		for kmh: float in [144.0, 300.0, 600.0]:
			await _throw_all_around(kmh, drifts)


func _throw_all_around(kmh: float, drifts: bool) -> void:
	var escaped := 0
	var throws := 0
	for angle: float in [5.0, 20.0, 40.0, 60.0, 90.0]:
		for side: float in [-1.0, 1.0]:
			for place in 12:
				var offset := _curve.get_baked_length() * place / 12.0
				await _throw_at_wall(offset, angle * side, kmh)
				_driver.commands.throttle = 1.0
				if drifts:
					_pull(side)
				await _ticks(45)
				throws += 1
				if _get_side_distance() > _half_road or absf(_car.global_position.y) > 0.5:
					escaped += 1
	_check("no car gets out %s at %.0f km/h, %d throws" % [
			"drifting" if drifts else "gripping", kmh, throws], escaped == 0, escaped)


func _test_hits() -> void:
	print("\nHits on the first straight at 300 km/h")
	for angle: float in [10.0, 30.0, 60.0, 90.0]:
		await _throw_at_wall(20.0, angle, 300.0)
		_driver.commands.throttle = 1.0
		await _ticks(110)
		var facing := absf(rad_to_deg(_car.global_rotation.y))
		print("info  %.0f degrees: %.0f km/h left, facing %.0f degrees from the road" % [angle, _speed * KMH, facing])
		if angle < 45.0:
			if angle < 30.0:
				_check("%.0f degrees only scrapes" % angle, absf(_speed * KMH - 270.0) < 3.0, _speed * KMH)
			else:
				_check("%.0f degrees loses half, and goes on" % angle, _speed * KMH > 150.0 and _speed * KMH < 220.0, _speed * KMH)
			_check("and lines up with the wall", facing < 2.0, facing)
		else:
			_check("%.0f degrees loses more than half" % angle, _speed * KMH < 150.0, _speed * KMH)


## The walls are made of blocks, and the joints between them must not count as crashes.
func _test_scraping_around_the_curves() -> void:
	print("\nPushing against the wall all around the track")
	var kinds: Array[int] = []
	var on_judged := func(kind: int) -> void: kinds.append(kind)
	_car.wall_hit_judged.connect(on_judged)
	for side: float in [-1.0, 1.0]:
		kinds.clear()
		await _throw_at_wall(20.0, 10.0 * side, 200.0)
		_driver.commands.throttle = 1.0
		for i in 1800:
			# Always 12 degrees into the wall, following the curves.
			var road := _car.progress.get_track_direction()
			var wanted := atan2(-road.x, -road.z) + deg_to_rad(12.0) * side
			_driver.commands.steer = clampf(angle_difference(_car.get_travel_yaw(), wanted) * 4.0, -1.0, 1.0)
			await _ticks(1)
		_check("side %+d: only scrapes" % side, not kinds.is_empty() and kinds.max() == WallHits.Kind.SCRAPE, [kinds.size(), kinds.max()])
		print("info  %d scrapes in 30 s, %.0f km/h left" % [kinds.size(), _speed * KMH])
		_check("and the car never gets stuck", _speed * KMH > 120.0, _speed * KMH)
	_car.wall_hit_judged.disconnect(on_judged)


## After a head-on hit the player needs a way out.
func _test_getting_unstuck() -> void:
	print("\nGetting out after a hard hit")
	for angle: float in [60.0, 90.0]:
		for reversing: bool in [false, true]:
			await _throw_at_wall(20.0, angle, 300.0)
			_driver.commands.throttle = 1.0
			await _ticks(60)
			_driver.commands.steer = -1.0
			if reversing:
				_driver.commands.throttle = 0.0
				_driver.commands.brake = 1.0
			var seconds := await _seconds_until(func() -> bool: return _get_side_distance() < _half_road - 6.0)
			var way := "reversing" if reversing else "accelerating and steering"
			if reversing:
				_check("%.0f degrees, %s" % [angle, way], seconds < 3.0, seconds)
			else:
				print("info  %.0f degrees, %s: %.1f s" % [angle, way, seconds])


## Lets go of a drift while steering into the closest wall.
func _test_release_into_wall() -> void:
	print("\nReleasing a drift into a wall")
	for side: float in [-1.0, 1.0]:
		await _throw_at_wall(5.0, 0.0, 220.0)
		_driver.commands.throttle = 1.0
		_pull(side)
		await _ticks(30)
		_let_go()
		_driver.commands.steer = side
		await _ticks(60)
		_check("side %+d: stays on the road, lined up with the wall" % side,
				_get_side_distance() < _half_road and absf(_car.get_slip_angle()) < 0.05, [_get_side_distance(), _car.get_slip_angle()])


func _test_hit_while_spinning() -> void:
	print("\nSpinning into a wall")
	await _throw_at_wall(20.0, 10.0, 300.0)
	_driver.commands = CarCommands.new()
	_driver.commands.throttle = 1.0
	_pull(1.0)
	await _ticks(10)
	_let_go()
	await _ticks(4)
	_pull(1.0)
	await _ticks(50)
	_let_go()
	await _ticks(90)
	_check("stays on the road", _get_side_distance() < _half_road, _get_side_distance())
	_check("ends up gripping", not _car.is_drifting() and absf(_car.get_slip_angle()) < 0.05, _car.get_slip_angle())


func _test_laps() -> void:
	print("\nLaps from a standstill")
	for drifts: bool in [false, true]:
		await _restart()
		_farthest_from_center = 0.0
		var top := 0.0
		var drift_ticks := 0
		var highest_bump := 0.0
		var ticks := 0
		var done := 0.0
		var last := _get_offset()
		while done < _curve.get_baked_length() and ticks < 7200:
			_drive(drifts)
			await physics_frame
			ticks += 1
			highest_bump = maxf(highest_bump, absf(_car.global_position.y))
			drift_ticks += int(_car.is_drifting())
			var offset := _get_offset()
			var step := wrapf(offset - last, -_curve.get_baked_length() * 0.5, _curve.get_baked_length() * 0.5)
			done += step
			last = offset
			top = maxf(top, _speed)
			_farthest_from_center = maxf(_farthest_from_center, _get_side_distance())
		var name := "drifting" if drifts else "gripping"
		_check("%s finishes the lap" % name, ticks < 7200, "%.1f s, top %.0f km/h, %.1f m from the center, %.1f s drifting" % [ticks * TICK, top * KMH, _farthest_from_center, drift_ticks * TICK])
		_check("the floor has no bumps", highest_bump < 0.02, highest_bump)
		_check("it only drifts when asked", (drift_ticks > 60) == drifts, drift_ticks)


## Aims at a point ahead on the centerline. Pulls the handbrake in curves if [param drifts].
func _drive(drifts: bool) -> void:
	var ahead := maxf(_speed * LOOK_AHEAD, 12.0)
	var error := _get_error(ahead)
	var commands := _driver.commands
	commands.throttle = 1.0
	commands.steer = clampf(error * 4.0, -1.0, 1.0)
	var curve_ahead := absf(_get_error(ahead * 1.5))
	# To drift to the other side, it has to let go first.
	var needs_other_side := _car.is_drifting() and commands.steer * _car.get_slip_angle() < 0.0 and absf(commands.steer) > 0.6
	commands.handbrake = drifts and _speed > 15.0 and not needs_other_side \
			and (curve_ahead > 0.2 or (_car.is_drifting() and curve_ahead > 0.08))


## Angle from the path of the car to a point of the centerline. + = left.
func _get_error(ahead: float) -> float:
	var offset := fposmod(_get_offset() + ahead, _curve.get_baked_length())
	var to_target := _curve.sample_baked(offset) - _car.global_position
	return angle_difference(_car.get_travel_yaw(), atan2(-to_target.x, -to_target.z))


func _test_minimap() -> void:
	print("\nMinimap")
	var minimap: Minimap = _car.find_children("*", "Minimap", true, false)[0]
	var roads: Node2D = minimap.get_node("%Roads")
	var arrow: Node2D = minimap.get_node("%Arrow")
	_check("shows on a track with a road", minimap.visible)
	for degrees: float in [0.0, 90.0, 200.0]:
		var basis := Basis(Vector3.UP, deg_to_rad(degrees))
		_car.reset_to(Transform3D(basis, Vector3(-120.0, 0.05, 30.0)))
		await _frames(3)
		var center := minimap.size * 0.5
		var car_on_map := _get_point_on_map(roads, _car.global_position)
		var ahead := _get_point_on_map(roads, _car.global_position + basis * Vector3.FORWARD * 100.0) - center
		var right := _get_point_on_map(roads, _car.global_position + basis * Vector3.RIGHT * 100.0) - center
		_check("facing %.0f degrees: the car is in the center" % degrees, car_on_map.distance_to(center) < 0.5, car_on_map)
		_check("ahead is up", absf(ahead.x) < 0.5 and ahead.y < -20.0, ahead)
		_check("right is right", right.x > 20.0 and absf(right.y) < 0.5, right)
	_car.rotate_y(deg_to_rad(40.0))
	minimap._process(0.0)
	_check("the arrow turns left with a car sliding to the left", arrow.rotation < -0.1, arrow.rotation)


func _get_point_on_map(roads: Node2D, point: Vector3) -> Vector2:
	return roads.transform * Vector2(point.x, point.z)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _test_switching_tracks() -> void:
	print("\nSwitching tracks")
	await _restart()
	_car.reset_to(Transform3D(Basis.IDENTITY, Vector3(5.0, 0.05, -50.0)))
	await _press(&"reset_to_start")
	_check("R goes back to the start", _car.global_position.length() < 0.5, _car.global_position)

	root.remove_child(_track)
	_track.queue_free()
	change_scene_to_file(TestTrack.TRACKS[&"test_track_1"])
	await _ticks(3)
	await _press(&"test_track_2")
	_check("2 opens the curves", current_scene is CurvedTestTrack, current_scene)
	await _press(&"test_track_1")
	_check("1 opens the plane", current_scene is FlatTestPlane, current_scene)
	var minimap: Minimap = current_scene.find_children("*", "Minimap", true, false)[0]
	_check("the plane has no road, so no minimap", not minimap.visible)


func _press(action: StringName) -> void:
	Input.action_press(action)
	await _ticks(2)
	Input.action_release(action)
	await _ticks(4)


func _throw_at_wall(offset: float, degrees: float, kmh: float) -> void:
	var center := _curve.sample_baked(offset)
	var next := _curve.sample_baked(fposmod(offset + 1.0, _curve.get_baked_length()))
	var direction := next - center
	var yaw := atan2(-direction.x, -direction.z) + deg_to_rad(degrees)
	_driver.commands = CarCommands.new()
	_car.reset_to(Transform3D(Basis(Vector3.UP, yaw), center + Vector3.UP * 0.05))
	await _ticks(2)
	_car._speed = kmh / KMH


func _pull(steer: float) -> void:
	_driver.commands.steer = steer
	_driver.commands.handbrake = true


func _let_go() -> void:
	_driver.commands.steer = 0.0
	_driver.commands.handbrake = false


func _get_offset() -> float:
	return _curve.get_closest_offset(_car.global_position)


func _get_side_distance() -> float:
	var flat := _car.global_position * Vector3(1.0, 0.0, 1.0)
	return flat.distance_to(_curve.get_closest_point(flat))
