extends "res://tests/car_test.gd"
## Automatic checks for the drift and the 360 spin. Run from the project folder with:
##   godot --headless --fixed-fps 60 --path . -s tests/test_drift.gd

const LEFT := 1.0
const RIGHT := -1.0


func _run_tests() -> void:
	var real_top_speed := _car.settings.max_speed
	_car.settings.max_speed = RULES_TOP_SPEED
	_car.settings.drift_level_gains = [0.0, 0.0, 0.0, 0.0, 0.0] # Checked in test_drift_speed.gd.
	await _test_skid_marks() # First, before the marks run out and start replacing old ones.
	await _test_faces_and_travels_differently()
	await _test_steering_tightens_and_opens()
	await _test_release_grips_again()
	await _test_needs_steering_and_speed()
	await _test_breaks_loose_little_by_little()
	await _test_never_straightens_while_drifting()
	await _test_changing_sides_needs_a_release()
	await _test_braking_ends_drift()
	await _test_reset_ends_drift()
	await _test_full_spin_keeps_travel_direction()
	await _test_short_pull_ends_backwards()
	await _test_longer_pull_ends_forward()
	await _test_rolling_backwards()
	await _test_holding_second_pull_keeps_spinning()
	await _test_when_it_does_not_spin()
	await _test_handbrake_only_brakes_without_steering()
	await _test_spin_counter()
	_car.settings.max_speed = real_top_speed
	await _test_zigzag_fits_in_lane()
	await _test_steering_against_makes_drifts_longer()


func _test_faces_and_travels_differently() -> void:
	for side: float in [LEFT, RIGHT]:
		await _reach_top_speed()
		_hold_drift(side)
		await _ticks(90)
		var slip := _car.get_slip_angle() * side
		_check("side %+d opens up to 50 degrees" % side, absf(rad_to_deg(slip) - 50.0) < 1.0, rad_to_deg(slip))
		var moving := Vector3(_car.velocity.x, 0.0, _car.velocity.z).normalized()
		var real_angle := (-_car.global_basis.z).angle_to(moving)
		_check("side %+d really moves in another direction" % side, absf(real_angle - slip) < 0.03, rad_to_deg(real_angle))
		_check("side %+d curves to its own side" % side, signf(_car.position.x) == -side, _car.position.x)
		_check("side %+d keeps all its speed" % side, is_equal_approx(_speed, 40.0), _speed)


func _test_steering_tightens_and_opens() -> void:
	var turned: Array[float] = []
	for steer: float in [RIGHT, 0.0, 0.5, LEFT]:
		await _reach_top_speed()
		_hold_drift(LEFT)
		await _ticks(30)
		_driver.commands.steer = steer
		await _ticks(45)
		turned.append(_car.get_travel_yaw())
	_check("against < neutral < half < into", turned[0] < turned[1] and turned[1] < turned[2] and turned[2] < turned[3], turned)


func _test_release_grips_again() -> void:
	await _reach_top_speed()
	_hold_drift(LEFT)
	await _ticks(60)
	_driver.commands.handbrake = false
	_driver.commands.steer = 0.0
	var path := _car.get_travel_yaw()
	var seconds := await _seconds_until(func() -> bool: return is_zero_approx(_car.get_slip_angle()))
	_check("lines up in about 0.4 s", absf(seconds - 0.4) < 0.04, seconds)
	var carried := rad_to_deg(angle_difference(path, _car.get_travel_yaw()))
	_check("keeps its path, plus a little momentum", carried >= 0.0 and carried < 6.0, carried)
	_check("release keeps all the speed", is_equal_approx(_speed, 40.0), _speed)


func _test_needs_steering_and_speed() -> void:
	await _reach_top_speed()
	_driver.commands.handbrake = true
	await _ticks(30)
	_check("no drift without steering", not _car.is_drifting())
	_driver.commands.steer = LEFT
	await _ticks(10)
	_check("steering later starts it", _car.is_drifting())

	for kmh: float in [48.0, 52.0]:
		await _restart()
		_driver.commands.throttle = 1.0
		await _seconds_until(func() -> bool: return _speed * 3.6 >= kmh)
		_hold_drift(LEFT)
		await _ticks(12)
		_check("at %d km/h it %s" % [kmh, "drifts" if kmh > 50.0 else "only brakes"], _car.is_drifting() == (kmh > 50.0), _speed * 3.6)


## The drift comes from the turn, not from the button.
func _test_breaks_loose_little_by_little() -> void:
	await _reach_top_speed()
	_hold_drift(LEFT)
	await _ticks(1)
	_driver.commands.steer = 0.0
	await _ticks(30)
	_check("a tap of the stick is not enough", not _car.is_drifting() and absf(_car.get_slip_angle()) < 0.01)

	var opened: Array[float] = []
	for steer: float in [0.5, 1.0]:
		await _reach_top_speed()
		_hold_drift(steer)
		var biggest_step := 0.0
		var last := 0.0
		for i in 30:
			await _ticks(1)
			biggest_step = maxf(biggest_step, rad_to_deg(_car.get_slip_angle()) - last)
			last = rad_to_deg(_car.get_slip_angle())
			if i == 11:
				_check("%.1f stick: after 0.2 s it is still opening" % steer, last < 20.0, last)
		_check("it never jumps", biggest_step < 3.0, biggest_step)
		opened.append(last)
	_check("a softer turn slides less", opened[0] < opened[1] * 0.6, opened)


func _test_never_straightens_while_drifting() -> void:
	for side: float in [LEFT, RIGHT]:
		for steer: float in [0.0, 0.5, -1.0]:
			for opening_ticks: int in [15, 60]:
				var label := "side %+d, stick to %+.1f after %d ticks:" % [side, steer * side, opening_ticks]
				await _reach_top_speed()
				_hold_drift(side)
				await _ticks(opening_ticks)
				_driver.commands.steer = steer * side
				var narrowest := INF
				var last := rad_to_deg(_car.get_slip_angle()) * side
				var last_path := _car.get_travel_yaw()
				var closed := 0.0
				var turned_back := 0.0
				var always_drifting := true
				for i in 240:
					await _ticks(1)
					var slip := rad_to_deg(_car.get_slip_angle()) * side
					closed = maxf(closed, last - slip)
					narrowest = minf(narrowest, slip)
					turned_back = maxf(turned_back, -angle_difference(last_path, _car.get_travel_yaw()) * side)
					always_drifting = always_drifting and _car.is_drifting()
					last = slip
					last_path = _car.get_travel_yaw()
				_check(label + " never closes in 4 s", always_drifting and closed < 0.01, [narrowest, last])
				_check(label + " never curves to the other side", turned_back < 0.0001, turned_back)
				_check(label + " slides 20 to 50 degrees", last > 19.0 and last < 51.0, last)


func _test_changing_sides_needs_a_release() -> void:
	var drifts := {count = 0}
	var on_chain := func(count: int, _progress: float, _left: float) -> void: drifts.count = count
	_car.drift_chain_updated.connect(on_chain)
	for pause: int in [2, 6, 18]:
		await _reach_top_speed()
		_hold_drift(LEFT)
		await _ticks(60)
		_driver.commands.steer = RIGHT
		await _ticks(60)
		_check("steering to the other side doesn't change sides", _car.get_slip_angle() > 0.3 and drifts.count == 1, rad_to_deg(_car.get_slip_angle()))
		_driver.commands.handbrake = false
		await _ticks(pause)
		_check("letting go ends the drift", not _car.is_drifting())
		_hold_drift(RIGHT)
		var seconds := await _seconds_until(func() -> bool: return rad_to_deg(_car.get_slip_angle()) < -35.0)
		_check("pulling %d ticks later drifts to the other side" % pause, seconds < 1.0, seconds)
		_check("in the same chain", drifts.count == 2 and not _car.is_spinning(), drifts.count)
	_car.drift_chain_updated.disconnect(on_chain)


func _test_braking_ends_drift() -> void:
	await _reach_top_speed()
	_hold_drift(LEFT)
	await _ticks(20)
	_driver.commands.throttle = 0.0
	_driver.commands.brake = 1.0
	await _ticks(180)
	_check("braking ends the drift", not _car.is_drifting() and is_zero_approx(_car.get_slip_angle()))
	_check("the handbrake holds the car still", is_zero_approx(_speed), _speed)
	_driver.commands.handbrake = false
	await _ticks(60)
	_check("and it can reverse after letting go", is_equal_approx(_speed, -10.0), _speed)


func _test_reset_ends_drift() -> void:
	await _reach_top_speed()
	_hold_drift(LEFT)
	await _ticks(20)
	await _restart()
	_check("reset ends the drift", not _car.is_drifting() and is_zero_approx(_car.get_slip_angle()))
	_check("reset stays in place", _car.position.length() < 0.1, _car.position)


## Combos in v5 spin the car, so the drift must not depend on where it faces.
func _test_full_spin_keeps_travel_direction() -> void:
	var original := [_car.settings.drift_turn, _car.settings.drift_open_speed, _car.settings.drift_kick]
	await _reach_top_speed()
	_car.settings.drift_turn = 0.0
	_car.settings.drift_open_speed = 0.0
	_car.settings.drift_kick = 0.0
	_hold_drift(LEFT)
	await _ticks(20)
	var travel := _car.get_travel_yaw()
	var start_x := _car.position.x
	var start_z := _car.position.z
	for i in 60:
		_car.rotate_y(TAU / 60.0)
		await _ticks(1)
	_check("a 360 doesn't change the travel direction", absf(angle_difference(travel, _car.get_travel_yaw())) < 0.001)
	_check("a 360 moves 40 m straight on", absf(start_z - _car.position.z - 40.0) < 1.0 and absf(_car.position.x - start_x) < 1.0, start_z - _car.position.z)
	_check("a 360 keeps all the speed", is_equal_approx(_speed, 40.0), _speed)
	_car.settings.drift_turn = original[0]
	_car.settings.drift_open_speed = original[1]
	_car.settings.drift_kick = original[2]


func _test_short_pull_ends_backwards() -> void:
	for side: float in [LEFT, RIGHT]:
		for held: int in [1, 10, 25]:
			var label := "side %+d, %d ticks:" % [side, held]
			var before := await _start_spin(side, held)
			var moving := _car.velocity.normalized()
			_check(label + " half a turn", absf(before.total - 180.0) < 3.0, before.total)
			_check(label + " takes under 1 s", before.seconds < 1.0, before.seconds)
			_check(label + " never jumps", before.biggest_step < 10.0, before.biggest_step)
			_check(label + " rolls backwards the same way", absf(rad_to_deg((_car.global_basis.z).angle_to(moving))) < 1.0 and moving.dot(before.moving) > 0.999, moving.dot(before.moving))
			_check(label + " keeps its speed", _speed < -39.0 and not _car.is_drifting(), _speed)


func _test_longer_pull_ends_forward() -> void:
	for side: float in [LEFT, RIGHT]:
		for held: int in [35, 50]:
			var label := "side %+d, %d ticks:" % [side, held]
			var before := await _start_spin(side, held)
			var moving := _car.velocity.normalized()
			_check(label + " a full turn", absf(before.total - 360.0) < 3.0, before.total)
			_check(label + " never jumps", before.biggest_step < 10.0, before.biggest_step)
			_check(label + " faces forward the same way", moving.dot(before.moving) > 0.999, moving.dot(before.moving))
			_check(label + " keeps its speed", is_equal_approx(_speed, 40.0) and not _car.is_drifting(), _speed)


func _test_rolling_backwards() -> void:
	var camera: Camera3D = _car.get_node("Camera3D")
	# Letting go of everything keeps the car rolling backwards.
	await _start_spin(LEFT, 10)
	var road := _car.velocity.normalized()
	_driver.commands = CarCommands.new()
	await _ticks(120)
	_check("stays backwards while rolling", _speed < -25.0 and is_zero_approx(_car.get_slip_angle()), _speed)
	_check("the camera keeps looking down the road", (-camera.global_basis.z).slide(Vector3.UP).normalized().dot(road) > 0.99)
	# Reversing is not a harder brake than letting go.
	_driver.commands.brake = 1.0
	await _ticks(60)
	_check("S keeps rolling", _speed < -20.0, _speed)
	# The throttle stops it and drives off the other way.
	_driver.commands = CarCommands.new()
	_driver.commands.throttle = 1.0
	await _seconds_until(func() -> bool: return _speed > 15.0)
	_check("W drives back the other way", _car.velocity.normalized().dot(road) < -0.99)
	_check("the camera ends up behind the car", (-camera.global_basis.z).slide(Vector3.UP).normalized().dot(road) < -0.9)


## Drifts, lets go for a moment and pulls again for [param held] ticks.
## [code]total[/code] is where the car ended up facing, in degrees from its path.
func _start_spin(side: float, held: int) -> Dictionary:
	await _reach_top_speed()
	_hold_drift(side)
	await _ticks(45)
	await _let_go_briefly()
	_driver.commands.steer = 0.0
	var slip := rad_to_deg(_car.get_slip_angle()) * side
	var moving := _car.velocity.normalized()
	var result := await _spin(held)
	result.total = rad_to_deg(result.turned) * side + slip
	result.moving = moving
	return result


func _test_holding_second_pull_keeps_spinning() -> void:
	await _reach_top_speed()
	_hold_drift(LEFT)
	await _ticks(45)
	await _let_go_briefly()
	var result := await _spin(120)
	var turns: float = result.turned / TAU
	_check("holding it for 2 s spins more than 2 turns", turns > 2.0, turns)
	if _speed < 0.0:
		await _seconds_until(func() -> bool: return _speed >= 20.0)
	_hold_drift(LEFT)
	await _ticks(12)
	_check("a drift can follow the spin", _car.is_drifting() and not _car.is_spinning())


func _test_when_it_does_not_spin() -> void:
	await _reach_top_speed()
	_hold_drift(LEFT)
	var spun := false
	for i in 300:
		await _ticks(1)
		spun = spun or _car.is_spinning()
	_check("one long pull never spins", not spun)

	await _let_go_briefly()
	_hold_drift(RIGHT)
	await _ticks(20)
	_check("pulling to the other side drifts there", not _car.is_spinning() and _car.get_slip_angle() < 0.0, rad_to_deg(_car.get_slip_angle()))

	await _reach_top_speed()
	_hold_drift(LEFT)
	await _ticks(45)
	_driver.commands.handbrake = false
	await _ticks(25)
	_hold_drift(LEFT)
	await _ticks(12)
	_check("pulling after it grips is a new drift", _car.is_drifting() and not _car.is_spinning())

	await _restart()
	_driver.commands.throttle = 1.0
	await _seconds_until(func() -> bool: return _speed >= 20.0)
	_driver.commands.throttle = 0.0
	_hold_drift(LEFT)
	await _ticks(20)
	await _let_go_briefly()
	_hold_drift(LEFT)
	await _ticks(12)
	_check("no spin under 100 km/h, it drifts", _car.is_drifting() and not _car.is_spinning(), _speed * 3.6)


func _test_handbrake_only_brakes_without_steering() -> void:
	await _reach_top_speed()
	_driver.commands.throttle = 0.0
	_driver.commands.handbrake = true
	await _ticks(30)
	_check("without steering it brakes", _speed < 30.0 and not _car.is_drifting(), _speed)


## As fast as a player double tapping: 0.1 s without the handbrake.
func _let_go_briefly() -> void:
	_driver.commands.handbrake = false
	await _ticks(6)


## Pulls the handbrake for [param held_ticks] and measures the whole spin.
func _spin(held_ticks: int) -> Dictionary:
	var turned := 0.0
	var biggest_step := 0.0
	var ticks := 0
	var last_yaw := _car.global_rotation.y
	_driver.commands.handbrake = true
	while ticks < 600 and (ticks <= held_ticks or _car.is_spinning()):
		await _ticks(1)
		ticks += 1
		if ticks == held_ticks:
			_driver.commands.handbrake = false
		var step := angle_difference(last_yaw, _car.global_rotation.y)
		last_yaw = _car.global_rotation.y
		turned += step
		biggest_step = maxf(biggest_step, absf(rad_to_deg(step)))
	return {turned = turned, biggest_step = biggest_step, seconds = ticks * TICK}


func _test_spin_counter() -> void:
	var label: Label = _car.find_child("SpinLabel", true, false)
	var spin := {turns = -1}
	_car.spin_updated.connect(func(_is_spinning: bool, half_turns: int) -> void: spin.turns = half_turns)
	await _reach_top_speed()
	_check("no counter without a spin", spin.turns == 0 and not label.visible)
	for side: float in [LEFT, RIGHT]:
		for case: Array in [[5, "180°"], [45, "360°"], [70, "540°"], [90, "720°"]]:
			await _start_spin(side, case[0])
			await _ticks(2)
			_check("side %+d, %d ticks counts %s" % [side, case[0], case[1]], label.visible and label.text == case[1], label.text)
	await _ticks(100)
	_check("the counter hides after a moment", not label.visible)


func _test_skid_marks() -> void:
	var marks: MultiMesh = _car.get_node("SkidMarks").multimesh
	await _reach_top_speed()
	var before := marks.visible_instance_count
	await _ticks(30)
	_check("no marks when driving straight", marks.visible_instance_count == before)
	_hold_drift(LEFT)
	await _ticks(60)
	_check("drifting leaves marks", marks.visible_instance_count > before + 80, marks.visible_instance_count - before)


## A chain of drifts, one on each side. Without gaining speed, to check only the path.
func _test_zigzag_fits_in_lane() -> void:
	_car.settings.drift_level_times = []
	for seconds: float in [0.4, 0.7]:
		await _reach_top_speed()
		var side := LEFT
		var widest := 0.0
		var start_z := _car.position.z
		# The first swing is half as long, so the zigzag stays centered.
		var ticks := roundi(seconds * 30.0)
		var spun := false
		for i in 8:
			_driver.commands.handbrake = false
			_driver.commands.steer = side
			await _ticks(3)
			_hold_drift(side)
			for tick in ticks:
				await _ticks(1)
				widest = maxf(widest, absf(_car.position.x))
				spun = spun or _car.is_spinning()
			side = -side
			ticks = roundi(seconds * 60.0)
		_check("zigzag of %.1f s swings fits the 60 m lane" % seconds, widest < 30.0, widest)
		_check("zigzag of %.1f s swings goes down the road" % seconds, start_z - _car.position.z > 120.0, start_z - _car.position.z)
		_check("zigzag of %.1f s swings never spins or loses speed" % seconds, not spun and absf(_speed - _car.get_max_speed()) < 0.01, _speed)


## Following a straight road, each drift lasts until the path points too far to its side.
func _test_steering_against_makes_drifts_longer() -> void:
	var longest: Array[float] = []
	for steers_against: bool in [false, true]:
		await _reach_top_speed()
		var side := LEFT
		var widest := 0.0
		var duration := 0
		var best := 0
		for i in 900:
			if _driver.commands.handbrake and _car.get_travel_yaw() * side > 0.3 + _car.position.x * side * 0.02:
				side = -side
				_driver.commands.handbrake = false
				_driver.commands.steer = side
				await _ticks(3)
			var is_open := absf(_car.get_slip_angle()) > 0.35 and _car.get_slip_angle() * side > 0.0
			_hold_drift(-side if steers_against and is_open else side)
			await _ticks(1)
			duration = duration + 1 if _car.is_drifting() and _car.get_slip_angle() * side > 0.0 else 0
			best = maxi(best, duration)
			widest = maxf(widest, absf(_car.position.x))
		longest.append(best * TICK)
		_check("15 s of zigzag fit the 60 m lane, steering against: %s" % steers_against, widest < 30.0, widest)
	_check("steering against it makes each drift longer", longest[1] > longest[0] * 1.3, longest)
	_check("but not endless", longest[1] < 4.0, longest[1])


func _reach_top_speed() -> void:
	await _restart()
	_driver.commands.throttle = 1.0
	await _seconds_until(func() -> bool: return _speed >= _car.get_max_speed() - 0.01)


func _hold_drift(side: float) -> void:
	_driver.commands.handbrake = true
	_driver.commands.steer = side
