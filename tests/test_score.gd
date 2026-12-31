extends "res://tests/car_test.gd"
## Automatic checks for the points earned by drifting. Run from the project folder with:
##   godot --headless --fixed-fps 60 --path . -s tests/test_score.gd

const LEFT := 1.0
const RIGHT := -1.0

var _score: DriftScore
var _banked: Array[int] = []
var _lost: Array[float] = []


func _run_tests() -> void:
	_score = _car.score
	_score.points_banked.connect(func(_at_risk: float, _multiplier: int, earned: int) -> void: _banked.append(earned))
	_score.points_lost.connect(func(at_risk: float) -> void: _lost.append(at_risk))
	_car.drift_level_times = RULES_LEVEL_TIMES.duplicate()
	# A steady speed, so the points are easy to calculate.
	_car.drift_level_gains = [0.0, 0.0, 0.0, 0.0, 0.0]
	await _test_points_follow_speed()
	await _test_multiplier_and_banking()
	await _test_chain_keeps_multiplier()
	await _test_chain_ends()
	await _test_spins()
	await _test_spin_points()
	await _test_reset()
	await _test_every_car_has_its_own()
	await _test_crashes()


func _test_points_follow_speed() -> void:
	print("\nPoints")
	for case: Array in [[100.0, 100.0], [200.0, 200.0], [300.0, 300.0]]:
		await _drift_for(1.0, case[0])
		_check("1 s at %.0f km/h earns %.0f" % case, absf(_score.get_points_at_risk() - case[1]) < 5.0, _score.get_points_at_risk())
	await _drive_at(200.0)
	await _ticks(120)
	_check("driving straight earns nothing", _score.get_points_at_risk() == 0.0 and _score.get_total() == 0)


func _test_multiplier_and_banking() -> void:
	print("\nMultiplier")
	# Seconds, multiplier and total after letting go, at 200 km/h.
	for case: Array in [[0.5, 1, 100], [1.5, 2, 600], [3.0, 3, 1800], [5.1, 9, 9180], [8.1, 20, 32400]]:
		await _drift_for(case[0])
		_check("%.1f s is X%d" % [case[0], case[1]], _score.get_multiplier() == case[1], _score.get_multiplier())
		_check("nothing is safe yet", _score.get_total() == 0)
		_let_go()
		await _ticks(2)
		_check("letting go adds about %d" % case[2], absf(_score.get_total() - case[2]) <= case[2] * 0.02, _score.get_total())
		_check("nothing is left at risk", _score.get_points_at_risk() == 0.0)
		await _ticks(60)
		_check("the points are added once", _banked.size() == 1 and _banked[0] == _score.get_total(), _banked)


func _test_chain_keeps_multiplier() -> void:
	print("\nChain")
	await _drift_for(5.1)
	_let_go()
	await _ticks(12)
	_check("the multiplier waits between drifts", _score.get_multiplier() == 9, _score.get_multiplier())
	var before := _score.get_total()
	_pull(RIGHT)
	await _keep_drifting(1.0)
	_let_go()
	await _ticks(2)
	_check("a 1 s drift in the chain is worth X9", absf(_score.get_total() - before - 1800) < 60, _score.get_total() - before)
	await _ticks(30)
	_check("without another drift it goes back to X1", _score.get_multiplier() == 1, _score.get_multiplier())


## These drifts end the chain at the same time, and still have to pay in full.
func _test_chain_ends() -> void:
	print("\nDrifts that end the chain")
	await _drift_for(5.1)
	_car._speed = _car.drift_end_speed - 0.5
	await _ticks(2)
	_check("getting too slow pays X9", not _car.is_drifting() and _banked.size() == 1 and absf(_banked[0] - 9180) < 200, _banked)


func _test_spins() -> void:
	print("\nSpins")
	await _drift_for(5.1)
	_let_go()
	await _ticks(6)
	_driver.commands.handbrake = true
	await _ticks(5)
	_check("spinning earns like a drift", _car.is_spinning() and _score.get_points_at_risk() > 0.0, _score.get_points_at_risk())
	_let_go()
	await _seconds_until(func() -> bool: return not _car.is_spinning())
	await _ticks(2)
	_check("landing backwards still pays X9", _car.get_speed() < 0.0 and _banked.size() == 2 and _banked[1] > 500, _banked)
	var total := _score.get_total()
	await _ticks(30)
	_check("rolling backwards earns nothing", _score.get_total() == total and _score.get_points_at_risk() == 0.0)


func _test_spin_points() -> void:
	print("\nPoints for each half turn")
	var paid: Array[float] = []
	_score.spin_points_earned.connect(func(points: float) -> void: paid.append(points))
	# Ticks holding the handbrake, km/h, half turns and extra points.
	for case: Array in [[5, 200.0, 1, 100], [45, 200.0, 2, 200], [45, 400.0, 2, 400], [100, 200.0, 4, 400]]:
		await _drift_for(1.5, case[1])
		_let_go()
		await _ticks(6)
		paid.clear()
		_banked.clear()
		_driver.commands.handbrake = true
		await _ticks(1)
		var ticks := 1
		while _car.is_spinning():
			_driver.commands.handbrake = ticks < case[0]
			await _ticks(1)
			ticks += 1
		await _ticks(2)
		var label := "%d degrees at %.0f km/h" % [case[2] * 180, case[1]]
		_check(label + " pays every half turn", paid.size() == case[2] and _car.get_spin_half_turns() == case[2], paid)
		_check("%d extra" % case[3], absf(paid[-1] - case[3]) < 3.0, paid[-1])
		_check("the HUD shows it", _get_text("SpinPointsLabel") == "+%d" % roundi(paid[-1]) and _is_shown("SpinPointsLabel"), _get_text("SpinPointsLabel"))
		# Drift points for the time spinning, plus the extra, all at X2.
		var drift_points: float = ticks * TICK * case[1]
		_check("and it is multiplied", _banked.size() == 1 and absf(_banked[0] - (drift_points + case[3]) * 2.0) < 30.0, [_banked, (drift_points + case[3]) * 2.0])
	await _ticks(100)
	_check("the points hide with the counter", not _is_shown("SpinPointsLabel"))


func _test_reset() -> void:
	print("\nReset")
	await _drift_for(2.0)
	_let_go()
	await _ticks(3)
	_pull(RIGHT)
	await _ticks(30)
	_check("there were points", _score.get_total() > 0 and _score.get_points_at_risk() > 0.0)
	await _restart()
	_check("going back to the start sets everything to 0", _score.get_total() == 0 and _score.get_points_at_risk() == 0.0 and _score.get_multiplier() == 1)


func _test_every_car_has_its_own() -> void:
	print("\nTwo cars")
	var other: PlayerCarController = load("res://common/car/player_car.tscn").instantiate()
	other.hud_scene = null
	other.position = Vector3(60.0, 0.05, 0.0)
	_track.add_child(other)
	other.input_source = null
	await _drift_for(1.0)
	_check("only the one drifting earns", _score.get_points_at_risk() > 100.0 and other.score.get_points_at_risk() == 0.0)
	other.free()


## The plane has no walls, so this adds one across the road.
func _test_crashes() -> void:
	print("\nCrashes")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(4000.0, 4.0, 4.0)
	wall.add_child(shape)
	_track.add_child(wall)
	wall.global_position = Vector3(0.0, 0.0, -30.0)

	# Angle into the wall, and if it is a crash.
	for case: Array in [[90.0, true], [45.0, true], [15.0, false]]:
		var hits: Array[float] = []
		var on_hit := func(_point: Vector3, _normal: Vector3, impact: float) -> void: hits.append(impact)
		_car.wall_hit.connect(on_hit)
		await _drift_towards_wall(case[0])
		_score._total = 5000
		var before := _score.get_points_at_risk()
		await _seconds_until(func() -> bool: return not hits.is_empty())
		await _ticks(3)
		if case[1]:
			_check("%.0f degrees loses the points at risk" % case[0], _lost.size() == 1 and _lost[0] >= before, _lost)
			_check("and the multiplier", _score.get_multiplier() == 1 and _car.get_drift_level() == 0, _score.get_multiplier())
			_check("the banked ones are safe", absf(_score.get_total() - 5000) < 5, _score.get_total())
			_check("the HUD tells it", "Choque" in _get_text("LastPointsLabel"), _get_text("LastPointsLabel"))
		else:
			_check("%.0f degrees loses nothing" % case[0], _lost.is_empty() and _score.get_points_at_risk() > before, _score.get_points_at_risk())
			_check("the drift and multiplier continue", _car.is_drifting() and _score.get_multiplier() == 9, _score.get_multiplier())
			_check("the HUD shows them", _get_text("MultiplierLabel") == "X9" and (_car.find_child("AtRisk", true, false) as Control).visible, _get_text("MultiplierLabel"))
			_let_go()
			await _ticks(3)
			_check("and they are added", "x 9 = +" in _get_text("LastPointsLabel") and "," in _get_text("TotalLabel"), [_get_text("LastPointsLabel"), _get_text("TotalLabel")])
		_car.wall_hit.disconnect(on_hit)
	wall.free()


## Already at X9, a moment before reaching the wall.
func _drift_towards_wall(degrees: float) -> void:
	await _drive_at(150.0)
	var angle := deg_to_rad(90.0 - degrees)
	_car.reset_to(Transform3D(Basis(Vector3.UP, angle), Vector3(0.0, 0.05, -20.0 if degrees > 30.0 else -23.0)))
	_car._speed = 150.0 / 3.6
	_pull(LEFT if degrees > 30.0 else RIGHT)
	await _ticks(1)
	_car._chain_duration = 5.5
	await _ticks(1)
	_banked.clear()
	_lost.clear()


## Counts from the moment the car breaks loose.
func _drift_for(seconds: float, kmh: float = 200.0) -> void:
	await _drive_at(kmh)
	_pull(LEFT)
	await _keep_drifting(seconds)


func _keep_drifting(seconds: float) -> void:
	await _seconds_until(_car.is_drifting)
	await _ticks(roundi(seconds * 60.0) - 1)


func _drive_at(kmh: float) -> void:
	await _restart()
	_car.max_speed = kmh / 3.6
	_car._speed = _car.max_speed
	_driver.commands.throttle = 1.0
	_banked.clear()
	_lost.clear()
	await _ticks(1)


func _pull(side: float) -> void:
	_driver.commands.handbrake = true
	_driver.commands.steer = side


func _let_go() -> void:
	_driver.commands.handbrake = false
	_driver.commands.steer = 0.0


func _get_text(label: String) -> String:
	return (_car.find_child(label, true, false) as Label).text


func _is_shown(label: String) -> bool:
	return (_car.find_child(label, true, false) as Label).visible
