extends "res://tests/car_test.gd"
## Automatic checks for drift levels, the boost and chains. Run from the project folder with:
##   godot --headless --fixed-fps 60 --path . -s tests/test_drift_boost.gd

const LEFT := 1.0
const RIGHT := -1.0
const KMH := 3.6

var _released: Array[int] = []
var _chain := {drifts = 0, progress = 0.0, redrift_left = 0.0}


func _run_tests() -> void:
	_car.boost_released.connect(func(level: int, _added: float) -> void: _released.append(level))
	_car.drift_chain_updated.connect(func(drifts: int, progress: float, redrift_left: float) -> void:
		_chain = {drifts = drifts, progress = progress, redrift_left = redrift_left})
	_car.max_speed = RULES_TOP_SPEED
	# The kick is checked on its own, so it doesn't hide the real boost.
	_car.boost_kick = 0.0
	_car.keep_extra_speed = false
	await _test_every_level()
	# Bigger boosts than the real ones, so the rest is easy to measure.
	_car.drift_level_boosts = [10.0, 20.0, 35.0, 50.0]
	await _test_boost_is_instant()
	await _test_extra_speed_fades()
	await _test_drift_stops_the_fade()
	await _test_other_ways_of_slowing_down()
	await _test_boost_from_a_slower_speed()
	await _test_chain_window()
	await _test_chain_continues_level()
	await _test_short_chained_drift_gives_no_boost()
	await _test_level_progress()
	await _test_full_turn_keeps_chain()
	await _test_half_turn_ends_chain()
	await _test_braking_and_reset()
	await _test_aim()
	await _test_hud_ring()
	_car.boost_kick = 40.0
	_car.boost_kick_time = 0.5
	await _test_kick()
	_car.keep_extra_speed = true
	await _test_keeping_extra_speed()


func _test_every_level() -> void:
	var cases := [[0.9, 0, 144.0], [1.1, 1, 147.0], [2.4, 1, 147.0], [2.6, 2, 149.0],
			[4.9, 2, 149.0], [5.1, 3, 152.0], [7.9, 3, 152.0], [8.1, 4, 156.0], [12.0, 4, 156.0]]
	for case: Array in cases:
		await _drift_for(case[0])
		_check("%.1f s is level %d" % [case[0], case[1]], _car.get_drift_level() == case[1], _car.get_drift_level())
		_let_go()
		var top := 0.0
		for i in 90:
			await _ticks(1)
			top = maxf(top, _speed)
		_check("%.1f s reaches %d km/h" % [case[0], case[2]], absf(top * KMH - case[2]) < 0.3, top * KMH)
		_check("%.1f s gives one boost or none" % case[0], _released == ([] if case[1] == 0 else [case[1]]), _released)
		await _ticks(30)
		_check("%.1f s goes back to level 0" % case[0], _car.get_drift_level() == 0)


func _test_boost_is_instant() -> void:
	await _drift_for(2.6)
	_let_go()
	await _ticks(2)
	_check("the push starts as soon as you let go", _released == [2] and _speed > 40.1, _speed)
	var pushing := await _seconds_until(func() -> bool: return _speed * KMH > 163.9)
	_check("and arrives in about 0.1 s", pushing <= 0.1, pushing)


func _test_extra_speed_fades() -> void:
	await _drift_for(8.1)
	_let_go()
	var top := 0.0
	var fading_from := 0.0
	var ticks := 0
	while ticks < 600 and (ticks < 40 or _speed * KMH > 144.01):
		await _ticks(1)
		ticks += 1
		if _speed > top - 0.001:
			top = _speed
			fading_from = ticks * TICK
	_check("the whole boost arrives before fading", absf(top * KMH - 194.0) < 0.3, top * KMH)
	_check("then 50 km/h fade in about 3.3 s", absf(ticks * TICK - fading_from - 50.0 / 15.0) < 0.1, ticks * TICK - fading_from)
	await _ticks(300)
	_check("and it stays at 144", absf(_speed * KMH - 144.0) < 0.01, _speed * KMH)


func _test_drift_stops_the_fade() -> void:
	await _drift_for(8.1)
	_let_go()
	await _ticks(60)
	await _seconds_until(func() -> bool: return _speed * KMH <= 170.0)
	_pull(RIGHT)
	await _ticks(2)
	var before := _speed
	await _ticks(50)
	_check("drifting stops the fade", is_equal_approx(_speed, before) and _speed * KMH > 169.0, _speed * KMH)
	_check("but the chain started again", _car.get_drift_level() == 0 and _chain.drifts == 1, _chain)


func _test_other_ways_of_slowing_down() -> void:
	await _drift_for(8.1)
	_let_go()
	await _ticks(40)
	_driver.commands.throttle = 0.0
	var before := _speed
	await _ticks(60)
	_check("without throttle it just coasts", absf(before - _speed - 5.0) < 0.2, before - _speed)

	await _reach_top_speed()
	var fastest := 0.0
	for i in 600:
		await _ticks(1)
		fastest = maxf(fastest, _speed)
	_check("driving straight never passes 144 km/h", fastest * KMH < 144.01, fastest * KMH)


func _test_boost_from_a_slower_speed() -> void:
	await _restart()
	_released.clear()
	_driver.commands.throttle = 1.0
	await _seconds_until(func() -> bool: return _speed >= 20.0)
	_driver.commands.throttle = 0.0
	_driver.commands.handbrake = true
	_driver.commands.steer = LEFT
	await _ticks(70)
	_let_go()
	_driver.commands.throttle = 0.0
	var before := _speed
	await _seconds_until(func() -> bool: return not _released.is_empty())
	await _ticks(30)
	# Coasting takes 5 m/s every second.
	var added := _speed - before + 31 * TICK * 5.0
	_check("adds 10 km/h at any speed", absf(added * KMH - 10.0) < 0.7, added * KMH)


func _test_chain_window() -> void:
	for case: Array in [[0.3, true], [0.5, false]]:
		await _drift_for(2.6)
		_let_go()
		await _ticks(roundi(case[0] * 60.0))
		_pull(RIGHT)
		await _ticks(3)
		var continues: bool = _car.get_drift_level() == 2 and _chain.drifts == 2
		_check("%.1f s later the chain %s" % [case[0], "continues" if case[1] else "starts again"], continues == case[1], [_car.get_drift_level(), _chain.drifts])


func _test_chain_continues_level() -> void:
	# 1.5 s + 1.5 s = 3 s, so the second drift reaches level 2.
	await _drift_for(1.5)
	_let_go()
	await _ticks(12)
	_check("the level waits between drifts", _car.get_drift_level() == 1)
	_check("the re-drift timer goes down", absf(_chain.redrift_left - 0.5) < 0.03, _chain.redrift_left)
	_pull(RIGHT)
	await _ticks(90)
	_check("the second drift reaches level 2", _car.get_drift_level() == 2 and _car.get_slip_angle() < 0.0)
	_let_go()
	await _ticks(15)
	_check("each release gives the level's boost", _released == [1, 2], _released)
	_check("boosts add up: 144 + 10 + 20", absf(_speed * KMH - 174.0) < 0.5, _speed * KMH)


func _test_short_chained_drift_gives_no_boost() -> void:
	await _drift_for(1.1)
	_let_go()
	await _ticks(12)
	_pull(RIGHT)
	await _ticks(24)
	_let_go()
	await _ticks(10)
	_check("a 0.4 s chained drift gives no boost", _released == [1], _released)
	_check("but keeps the chain", _car.get_drift_level() == 1 and _chain.drifts == 2, _chain.drifts)


func _test_level_progress() -> void:
	for case: Array in [[0.5, 0.5], [1.75, 0.5], [3.75, 0.5], [6.5, 0.5], [9.0, 1.0]]:
		await _drift_for(case[0])
		_check("%.2f s fills %d%% of the bar" % [case[0], case[1] * 100.0], absf(_chain.progress - case[1]) < 0.04, _chain.progress)


func _test_full_turn_keeps_chain() -> void:
	await _drift_for(2.4)
	await _spin(45)
	await _ticks(10)
	_check("a full turn gives no second boost", _released == [1], _released)
	_check("a full turn keeps the level without raising it", _car.get_drift_level() == 1 and _chain.drifts == 1, _chain)
	_pull(RIGHT)
	await _ticks(15)
	_check("and the chain can continue after it", _car.get_drift_level() == 2 and _chain.drifts == 2, _chain)


func _test_half_turn_ends_chain() -> void:
	await _drift_for(2.6)
	await _spin(5)
	await _ticks(2)
	_check("half a turn ends the chain", _car.get_drift_level() == 0 and _chain.drifts == 0 and _speed < 0.0, _chain)
	_check("half a turn gives no second boost", _released == [2], _released)


func _test_braking_and_reset() -> void:
	await _drift_for(1.1)
	_let_go()
	await _ticks(5)
	_driver.commands.throttle = 0.0
	_driver.commands.brake = 1.0
	await _ticks(30)
	_check("braking stops the push", _speed < 28.0, _speed)

	await _drift_for(1.1)
	_let_go()
	await _ticks(5)
	await _restart()
	_check("reset ends the chain", is_zero_approx(_speed) and _car.get_drift_level() == 0 and _chain.drifts == 0, _speed)


func _test_kick() -> void:
	await _drift_for(1.1)
	_let_go()
	var top := 0.0
	for i in 10:
		await _ticks(1)
		top = maxf(top, _speed)
	_check("letting go kicks the car about 40 km/h", top * KMH > 180.0 and top * KMH < 195.0, top * KMH)
	_check("the car really moves that fast", absf(_car.velocity.length() - _speed) < 0.1, _car.velocity.length() * KMH)
	await _ticks(20)
	# The chain ended 0.1 s ago, so the normal boost has just started to fade.
	_check("in 0.5 s only the normal boost is left", absf(_speed * KMH - 153.0) < 1.5, _speed * KMH)

	# Three quick releases: 144 + 10 + 10 + 10, plus a single kick.
	await _drift_for(1.1)
	top = 0.0
	for side: float in [RIGHT, LEFT]:
		_let_go()
		await _ticks(6)
		_pull(side)
		await _ticks(33)
	_let_go()
	for i in 10:
		await _ticks(1)
		top = maxf(top, _speed)
	_check("kicks don't add up", top * KMH < 144.0 + 30.0 + 40.0 + 1.0, top * KMH)

	await _drift_for(1.1)
	_let_go()
	await _ticks(3)
	_driver.commands.throttle = 0.0
	_driver.commands.brake = 1.0
	await _ticks(2)
	_check("braking cuts the kick", _speed * KMH < 156.0, _speed * KMH)

	await _drift_for(0.9)
	_let_go()
	await _ticks(3)
	_check("no kick without a boost", absf(_speed * KMH - 144.0) < 0.1, _speed * KMH)


func _test_keeping_extra_speed() -> void:
	await _drift_for(1.1)
	_let_go()
	await _ticks(600)
	_check("while accelerating nothing fades: 144 + 10 + 40", absf(_speed * KMH - 194.0) < 0.5, _speed * KMH)
	_pull(RIGHT)
	await _ticks(70)
	_let_go()
	await _ticks(60)
	_check("another boost renews the kick instead of adding it", absf(_speed * KMH - 204.0) < 0.5, _speed * KMH)
	_driver.commands.throttle = 0.0
	await _seconds_until(func() -> bool: return is_zero_approx(_speed))
	_check("without throttle it still coasts to a stop", is_zero_approx(_speed), _speed)


## The boost goes where the stick points, wherever the car faces.
func _test_aim() -> void:
	for drift_side: float in [LEFT, RIGHT]:
		for stick: float in [LEFT, 0.5, 0.0, RIGHT]:
			await _drift_for(1.1, drift_side)
			var before := _car.get_travel_yaw()
			_let_go()
			_driver.commands.steer = stick
			await _ticks(roundi(_car.boost_aim_time * 60.0) + 1)
			var turned := rad_to_deg(angle_difference(before, _car.get_travel_yaw()))
			var expected := stick * rad_to_deg(_car.boost_aim_angle)
			var label := "drift %+d, stick %+.1f" % [drift_side, stick]
			_check("%s: the boost goes there" % label, absf(turned - expected) < 1.0, turned)
			_check("%s: and the car faces there" % label, absf(_car.get_slip_angle()) < 0.01, _car.get_slip_angle())


func _test_hud_ring() -> void:
	var ring: DriftRing = _car.find_child("DriftRing", true, false)
	await _drift_for(1.75)
	_check("the ring shows the level and progress", ring.visible and ring.level == 1 and absf(ring.progress - 0.5) < 0.04, [ring.level, ring.progress])
	_check("with its percentage", (ring.get_node("%PercentLabel") as Label).text.to_int() in [48, 49, 50], (ring.get_node("%PercentLabel") as Label).text)
	_let_go()
	await _ticks(120)
	_check("the ring hides when the chain ends", not ring.visible)


func _drift_for(seconds: float, side: float = LEFT) -> void:
	await _reach_top_speed()
	_released.clear()
	_pull(side)
	await _ticks(roundi(seconds * 60.0))


## Lets go for 0.1 s and pulls again, until the spin ends.
func _spin(held: int) -> void:
	_let_go()
	await _ticks(6)
	_driver.commands.handbrake = true
	await _ticks(held)
	_driver.commands.handbrake = false
	await _seconds_until(func() -> bool: return not _car.is_spinning())


func _reach_top_speed() -> void:
	await _restart()
	_driver.commands.throttle = 1.0
	await _seconds_until(func() -> bool: return _speed >= _car.max_speed - 0.01)


func _pull(side: float) -> void:
	_driver.commands.handbrake = true
	_driver.commands.steer = side


func _let_go() -> void:
	_driver.commands.handbrake = false
	_driver.commands.steer = 0.0
