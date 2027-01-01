extends "res://tests/car_test.gd"
## The sound follows what the car does, and every sound file has a known origin.
##   godot --headless --fixed-fps 60 --path . -s tests/test_car_sound.gd

const LEFT := 1.0
const CREDITS := "res://common/car/sound/README.md"

var _sound: CarSound


func _run_tests() -> void:
	_sound = _car.get_node("CarSound")
	_test_credits()
	_test_loops()
	await _test_engine_and_wind()
	await _test_drift()
	await _test_walls()


func _test_credits() -> void:
	print("\nCredits")
	var credits := FileAccess.get_file_as_string(CREDITS)
	var files := _find_sounds("res://")
	_check("there are sounds", files.size() >= 7, files.size())
	for file in files:
		_check("in the list of licenses", credits.contains("`%s`" % file.get_file()), file)


func _find_sounds(folder: String) -> Array[String]:
	var found: Array[String] = []
	for file in DirAccess.get_files_at(folder):
		if file.get_extension().to_lower() in ["wav", "ogg", "mp3"]:
			found.append(folder.path_join(file))
	for inner in DirAccess.get_directories_at(folder):
		if not inner.begins_with("."):
			found.append_array(_find_sounds(folder.path_join(inner)))
	return found


func _test_loops() -> void:
	print("\nLoops")
	for player: AudioStreamPlayer in _sound.get_children():
		var stream := player.stream as AudioStreamWAV
		var should_loop := player in [_sound._engine_low, _sound._engine_high, _sound._wind, _sound._tires]
		_check("%s %s" % [player.name, "repeats" if should_loop else "plays once"], \
				(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD) == should_loop)
		_check("uses the Effects bus", player.bus == &"Effects" and AudioServer.get_bus_index(&"Effects") > 0)


func _test_engine_and_wind() -> void:
	print("\nEngine and wind")
	await _restart()
	await _ticks(60)
	var idle := _sound._engine_low.pitch_scale
	_check("the engine idles when still", _sound._engine_low.playing and _volume(_sound._engine_low) > 0.3, idle)
	_check("no wind when still", _volume(_sound._wind) < 0.01)

	_driver.commands.throttle = 1.0
	var last := idle
	var biggest_step := 0.0
	var always_up := true
	var gear := 1
	var settled := 0
	var drops := 0
	while _speed < _car.get_max_speed() - 0.1:
		await _ticks(1)
		var pitch := _sound._engine_low.pitch_scale
		# Each change of gear drops it for a moment, while it catches up with the revs.
		settled = 0 if _car.get_gear() != gear else settled + 1
		gear = _car.get_gear()
		always_up = always_up and (pitch >= last or settled < 35)
		drops += 1 if settled == 15 and pitch < last and gear > 1 else 0
		biggest_step = maxf(biggest_step, pitch - last)
		last = pitch
	_check("it drops on each change of gear", drops == 4, drops)
	_check("and goes up the rest of the time", always_up and last > idle * 3.0, [idle, last])
	_check("without jumps", biggest_step < 0.05, biggest_step)
	var wind := _volume(_sound._wind)
	_check("there is wind at 220 km/h", wind > 0.2, wind)
	var pulling := _volume(_sound._engine_high)
	_driver.commands.throttle = 0.0
	await _ticks(30)
	_check("quieter without accelerating", _volume(_sound._engine_high) < pulling * 0.7)

	await _drive_at(130.0)
	await _ticks(60)
	_check("both keep going up past 220 km/h", _volume(_sound._wind) > wind and _sound._engine_low.pitch_scale > last)


func _test_drift() -> void:
	print("\nDrift")
	await _drive_at(40.0)
	await _ticks(30)
	_check("quiet tires when gripping", _volume(_sound._tires) < 0.01)

	var pitches: Array[float] = []
	_car.drift_level_changed.connect(func(level: int) -> void:
		if level > 0 and _sound._level_up.playing:
			pitches.append(_sound._level_up.pitch_scale))
	_driver.commands.steer = LEFT
	_driver.commands.handbrake = true
	await _ticks(40)
	_check("they squeal in a drift", _volume(_sound._tires) > 0.7, _volume(_sound._tires))
	await _seconds_until(func() -> bool: return _car.get_drift_level() == 4)
	await _ticks(1)
	var sorted := pitches.duplicate()
	sorted.sort()
	_check("each level sounds higher", pitches.size() == 4 and pitches == sorted and pitches[0] < pitches[3], pitches)

	_check("no release while holding", not _sound._release.playing)
	_driver.commands.handbrake = false
	_driver.commands.steer = 0.0
	await _ticks(2)
	var loud := _volume(_sound._release)
	_check("letting go sounds", _sound._release.playing, loud)
	await _ticks(40)
	_check("and the tires go quiet", _volume(_sound._tires) < 0.01)

	await _drive_at(40.0)
	_check("a reset stops it", not _sound._release.playing and not _sound._level_up.playing)
	_driver.commands.steer = LEFT
	_driver.commands.handbrake = true
	await _ticks(20)
	_driver.commands.handbrake = false
	await _ticks(2)
	_check("a short drift lets go softer", _sound._release.playing and _volume(_sound._release) < loud * 0.5)

	await _drive_at(40.0)
	_driver.commands.steer = LEFT
	_driver.commands.handbrake = true
	await _ticks(20)
	await _restart()
	_check("a reset is not a release", not _sound._release.playing)


## The plane has no walls, so this adds one across the road.
func _test_walls() -> void:
	print("\nWalls")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(400.0, 4.0, 4.0)
	wall.add_child(shape)
	_track.add_child(wall)
	wall.global_position = Vector3(0.0, 0.0, -30.0)
	var volumes: Array[float] = []
	for degrees: float in [0.0, 80.0]:
		await _restart()
		_car.reset_to(Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), Vector3(0.0, 0.05, -20.0)))
		_car._speed = 30.0
		_driver.commands.throttle = 1.0
		await _seconds_until(func() -> bool: return _sound._wall_hit.playing)
		volumes.append(_volume(_sound._wall_hit))
	_check("harder hits are louder", volumes[0] > volumes[1] * 1.5, volumes)
	wall.free()


## From 0 to 1, where 1 is the volume chosen in the scene.
func _volume(player: AudioStreamPlayer) -> float:
	return _sound._get_volume(player)


func _drive_at(speed: float) -> void:
	await _restart()
	_car._speed = speed
	_driver.commands.throttle = 1.0
	await _ticks(2)
