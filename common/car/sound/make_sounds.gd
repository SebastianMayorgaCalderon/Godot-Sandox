extends SceneTree
## Creates every car sound from scratch, so none of them needs a license.
## Run it only to change them: it overwrites the .wav files of this folder.
##   godot --headless --path . -s common/car/sound/make_sounds.gd

const FOLDER := "res://common/car/sound/"
const RATE := 44100
const LOUDNESS := 0.16 ## Average of every loop, so their volumes can be compared.

var _random := RandomNumberGenerator.new()


func _initialize() -> void:
	_random.seed = 2000
	_save("engine_low", _make_engine({90.0: 1.0, 190.0: 0.8, 420.0: 0.45}))
	_save("engine_high", _make_engine({240.0: 0.5, 620.0: 1.0, 1300.0: 0.7, 2500.0: 0.3}))
	_save("wind", _make_wind())
	_save("tires", _make_tires())
	_save("level_up", _make_level_up())
	_save("release", _make_release())
	_save("wall_hit", _make_wall_hit())
	_save("checkpoint", _make_checkpoint())
	_save("shift", _make_shift())
	_save("countdown", _make_beep([[523.3, 0.0]], 0.3))
	_save("go", _make_beep([[1046.5, 0.0]], 0.7))
	_save("finish", _make_beep([[523.3, 0.0], [659.3, 0.12], [784.0, 0.24], [1046.5, 0.36]], 1.3))
	quit()


## Four cylinders firing 120 times per second. They are not equally strong,
## which is what makes it growl. [param tones] is frequency -> strength.
func _make_engine(tones: Dictionary) -> PackedFloat32Array:
	const CYCLES := 60
	const CYLINDERS: Array[float] = [1.0, 0.78, 0.92, 0.7]
	var shots := _silence(2.0)
	var spacing := float(shots.size()) / (CYCLES * CYLINDERS.size())
	for i in CYCLES * CYLINDERS.size():
		var strength := CYLINDERS[i % CYLINDERS.size()] * _random.randf_range(0.92, 1.08)
		for j in 60:
			shots[(int(i * spacing) + j) % shots.size()] += strength * (1.0 - j / 60.0) * _random.randf_range(0.5, 1.0)
	var sound := _silence(2.0)
	for tone: float in tones:
		_add(sound, _ring(shots, tone, 2.0), tones[tone])
	for i in sound.size():
		sound[i] = tanh(sound[i] * 0.5)
	return _level(sound)


func _make_wind() -> PackedFloat32Array:
	var sound := _silence(4.0)
	for tone: Array in [[250.0, 0.7, 0.8], [700.0, 0.8, 0.7], [1600.0, 0.9, 0.35]]:
		_add(sound, _ring(_noise(4.0), tone[0], tone[1]), tone[2])
	for i in sound.size():
		var turn := TAU * i / sound.size()
		sound[i] *= 1.0 + 0.12 * sin(turn * 2.0) + 0.08 * sin(turn * 5.0 + 1.0)
	return _level(sound)


## Rubber squeals close to a few notes, over the hiss of the road.
func _make_tires() -> PackedFloat32Array:
	var sound := _silence(3.0)
	for tone: Array in [[820.0, 28.0, 0.8], [1240.0, 34.0, 0.5], [1880.0, 30.0, 0.2], [600.0, 0.6, 0.45]]:
		_add(sound, _ring(_noise(3.0), tone[0], tone[1]), tone[2])
	return _level(sound)


## Two short notes going up. The car plays it higher on each level.
func _make_level_up() -> PackedFloat32Array:
	var sound := _silence(0.6)
	for note: Array in [[660.0, 0.0], [990.0, 0.07]]:
		for i in sound.size():
			var time: float = float(i) / RATE - note[1]
			if time < 0.0:
				continue
			var attack := minf(time / 0.004, 1.0)
			for harmonic in 4:
				var fade := exp(-time * (7.0 + 6.0 * harmonic))
				sound[i] += attack * fade * sin(TAU * note[0] * (harmonic + 1) * time) / pow(harmonic + 1, 1.6)
	return _finish(sound)


## Air leaving a turbo: a hiss that drops and flutters.
func _make_release() -> PackedFloat32Array:
	var sound := _silence(0.45)
	var low := 0.0
	var band := 0.0
	for i in sound.size():
		var time := float(i) / RATE
		var tone := lerpf(4200.0, 1100.0, time / 0.45)
		var amount := 2.0 * sin(PI * tone / RATE)
		low += amount * band
		var high := _random.randf_range(-1.0, 1.0) - low - 0.7 * band
		band += amount * high
		var flutter := 1.0 - 0.45 * (0.5 - 0.5 * cos(TAU * 24.0 * time))
		sound[i] = band * minf(time / 0.01, 1.0) * exp(-time * 6.0) * flutter
	return _finish(sound)


## A deep thump, the crunch of the hit and metal ringing for a moment.
func _make_wall_hit() -> PackedFloat32Array:
	var sound := _silence(0.7)
	var thump_turn := 0.0
	var crunch := 0.0
	for i in sound.size():
		var time := float(i) / RATE
		thump_turn += TAU * lerpf(45.0, 130.0, exp(-time * 25.0)) / RATE
		crunch = lerpf(crunch, _random.randf_range(-1.0, 1.0), 0.35)
		sound[i] = sin(thump_turn) * exp(-time * 11.0) + crunch * 1.3 * exp(-time * 16.0) * minf(time / 0.003, 1.0)
		for metal: Array in [[410.0, 9.0], [733.0, 11.0], [1190.0, 14.0], [1870.0, 18.0]]:
			sound[i] += 0.14 * sin(TAU * metal[0] * time) * exp(-time * metal[1])
	return _finish(sound)


## Changing gear as heard from behind the car: the gearbox lets go and grabs the
## next gear, and with the throttle closed the turbo breathes out and the exhaust
## burbles. Everything comes from noise, because a clean note sounds like a toy.
func _make_shift() -> PackedFloat32Array:
	const SECONDS := 0.5
	# [second, strength, how fast it dies]: out of the old gear, and into the new one.
	var hits := _silence(SECONDS)
	for hit: Array in [[0.0, 0.55, 260.0], [0.085, 1.0, 190.0]]:
		for i in range(int(hit[0] * RATE), hits.size()):
			hits[i] += _random.randf_range(-1.0, 1.0) * hit[1] * exp(-(float(i) / RATE - hit[0]) * hit[2])
	var sound := _silence(SECONDS)
	# Heavy and dull, like metal inside a case full of oil.
	for tone: Array in [[85.0, 1.6, 1.0], [170.0, 2.2, 0.8], [390.0, 2.5, 0.35], [1150.0, 1.5, 0.12]]:
		_add(sound, _ring_once(hits, tone[0], tone[1]), tone[2])

	# Unburnt fuel popping in the exhaust: irregular, and weaker each time.
	var pops := _silence(SECONDS)
	var at := 0.05
	while at < 0.36:
		var strength := _random.randf_range(0.35, 1.0) * exp(-at * 5.0)
		for i in range(int(at * RATE), mini(int((at + 0.012) * RATE), pops.size())):
			pops[i] += _random.randf_range(-1.0, 1.0) * strength
		at += _random.randf_range(0.018, 0.05)
	for tone: Array in [[110.0, 2.0, 0.75], [240.0, 1.8, 0.5], [620.0, 1.2, 0.2]]:
		_add(sound, _ring_once(pops, tone[0], tone[1]), tone[2])

	# The turbo: air that comes out fast and dies out.
	var air := _silence(SECONDS)
	for i in air.size():
		var time := float(i) / RATE - 0.03
		if time > 0.0:
			air[i] = _random.randf_range(-1.0, 1.0) * minf(time / 0.025, 1.0) * exp(-time * 11.0)
	_add(sound, _ring_once(air, 1900.0, 0.8), 0.22)
	_add(sound, _ring_once(air, 3400.0, 0.9), 0.1)
	return _finish(sound)


## Like the lights of an old arcade race. [param notes] are frequency and second where each one begins.
func _make_beep(notes: Array, seconds: float) -> PackedFloat32Array:
	var sound := _silence(seconds)
	for i in sound.size():
		var now := float(i) / RATE
		for note: Array in notes:
			var time: float = now - note[1]
			if time < 0.0:
				continue
			var turn: float = TAU * note[0] * time
			# A few odd harmonics: almost a square wave, without its harshness.
			sound[i] += minf(time / 0.004, 1.0) * exp(-time * 5.0) * (sin(turn) + sin(turn * 3.0) / 4.0 + sin(turn * 5.0) / 10.0)
		sound[i] *= minf((seconds - now) / 0.03, 1.0) # Ends without a click.
	return _finish(sound)


## A bell with three notes, lower and longer than going up a level.
func _make_checkpoint() -> PackedFloat32Array:
	var sound := _silence(0.9)
	for note: Array in [[523.3, 0.0], [784.0, 0.09], [1046.5, 0.18]]:
		for i in sound.size():
			var time: float = float(i) / RATE - note[1]
			if time < 0.0:
				continue
			for tone: Array in [[1.0, 1.0, 5.0], [2.0, 0.35, 8.0], [2.76, 0.25, 12.0]]:
				sound[i] += minf(time / 0.003, 1.0) * tone[1] * exp(-time * tone[2]) * sin(TAU * note[0] * tone[0] * time)
	return _finish(sound)


func _silence(seconds: float) -> PackedFloat32Array:
	var sound := PackedFloat32Array()
	sound.resize(int(seconds * RATE))
	return sound


func _noise(seconds: float) -> PackedFloat32Array:
	var sound := _silence(seconds)
	for i in sound.size():
		sound[i] = _random.randf_range(-1.0, 1.0)
	return sound


## Keeps what is close to a frequency. Higher [param focus] = closer to a pure
## note. It goes around twice, so the end joins the start without a click.
func _ring(source: PackedFloat32Array, frequency: float, focus: float) -> PackedFloat32Array:
	var sound := _silence(float(source.size()) / RATE)
	var angle := TAU * frequency / RATE
	var decay := exp(-angle / (2.0 * focus))
	var last := 0.0
	var before_last := 0.0
	for i in source.size() * 2:
		var at := i % source.size()
		# Comparing with two samples ago removes the constant part.
		var value := source[at] - source[at - 2] + 2.0 * decay * cos(angle) * last - decay * decay * before_last
		before_last = last
		last = value
		sound[at] = value
	return _level(sound, 1.0)


## Like [method _ring], for sounds that don't repeat: the end doesn't reach the beginning.
func _ring_once(source: PackedFloat32Array, frequency: float, focus: float) -> PackedFloat32Array:
	var padded := source.duplicate()
	padded.resize(source.size() * 2)
	return _ring(padded, frequency, focus).slice(0, source.size())


func _add(sound: PackedFloat32Array, other: PackedFloat32Array, strength: float) -> void:
	for i in sound.size():
		sound[i] += other[i] * strength


func _level(sound: PackedFloat32Array, loudness: float = LOUDNESS) -> PackedFloat32Array:
	var total := 0.0
	for value in sound:
		total += value * value
	var gain := loudness / sqrt(total / sound.size())
	for i in sound.size():
		sound[i] *= gain
	return sound


## For sounds that play once: same peak for all, and silence at the end.
func _finish(sound: PackedFloat32Array) -> PackedFloat32Array:
	var peak := 0.0
	for value in sound:
		peak = maxf(peak, absf(value))
	for i in sound.size():
		sound[i] *= 0.8 / peak * minf((sound.size() - 1 - i) / (0.03 * RATE), 1.0)
	return sound


func _save(file_name: String, sound: PackedFloat32Array) -> void:
	var data := PackedByteArray()
	data.resize(sound.size() * 2)
	for i in sound.size():
		data.encode_s16(i * 2, int(clampf(sound[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	stream.save_to_wav(FOLDER + file_name + ".wav")
	print(file_name)
