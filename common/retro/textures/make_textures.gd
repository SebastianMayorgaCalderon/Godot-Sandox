extends SceneTree
## Draws every retro texture from scratch, so none of them needs a license.
## Run it only to change them: it overwrites the .png files of this folder.
##   godot --headless --path . -s common/retro/textures/make_textures.gd
##
## They are small on purpose: big pixels are what makes them look like an old console.

const FOLDER := "res://common/retro/textures/"

var _random := RandomNumberGenerator.new()


func _initialize() -> void:
	_random.seed = 1999
	_save("asphalt", _make_asphalt())
	_save("concrete", _make_concrete())
	_save("rock", _make_rock())
	_save("tree", _make_tree())
	_save("glow", _make_glow())
	quit()


## Gray, to be tinted by each material. Streaks follow the road (Y), like worn lanes.
func _make_asphalt() -> Image:
	var size := Vector2i(128, 128)
	var patches := _make_noise(size, 0.03, 1)
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGB8)
	var streaks: Array[float] = []
	for x in size.x:
		streaks.append(_random.randf_range(-0.05, 0.05))
	for y in size.y:
		for x in size.x:
			var tone := 0.62 + (patches.get_pixel(x, y).r - 0.5) * 0.35 + streaks[x] + _random.randf_range(-0.11, 0.11)
			image.set_pixel(x, y, Color(tone, tone, tone))
	return image


## One panel: a dark joint on its side, dirt at the bottom and stains that run down.
func _make_concrete() -> Image:
	var size := Vector2i(128, 64)
	var patches := _make_noise(size, 0.05, 2)
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGB8)
	var stains: Array[float] = []
	var stain := 0.0
	for x in size.x:
		stain = clampf(stain + _random.randf_range(-0.06, 0.06), 0.0, 0.3)
		stains.append(stain)
	for y in size.y:
		var down := float(y) / size.y
		for x in size.x:
			var tone := 0.72 + (patches.get_pixel(x, y).r - 0.5) * 0.25 + _random.randf_range(-0.05, 0.05)
			tone -= stains[x] * (1.0 - down * 0.5)
			tone -= smoothstep(0.7, 1.0, down) * 0.3
			if y < 3:
				tone += 0.15
			if x < 2:
				tone *= 0.45
			image.set_pixel(x, y, Color(tone, tone * 0.985, tone * 0.93))
	return image


func _make_rock() -> Image:
	var size := Vector2i(128, 128)
	var big := _make_noise(size, 0.025, 3, FastNoiseLite.FRACTAL_RIDGED)
	var small := _make_noise(size, 0.09, 4)
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGB8)
	for y in size.y:
		for x in size.x:
			var tone := 0.35 + big.get_pixel(x, y).r * 0.45 + (small.get_pixel(x, y).r - 0.5) * 0.5 + _random.randf_range(-0.05, 0.05)
			image.set_pixel(x, y, Color(tone, tone, tone))
	return image


## Clumps of leaves, lighter on top, with a trunk.
func _make_tree() -> Image:
	var size := Vector2i(64, 96)
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.1, 0.16, 0.1, 0.0))
	image.fill_rect(Rect2i(30, 60, 4, 36), Color(0.2, 0.15, 0.11))
	for i in 190:
		var angle := _random.randf() * TAU
		var away := sqrt(_random.randf())
		var center := Vector2(32.0 + cos(angle) * away * 25.0, 38.0 + sin(angle) * away * 33.0)
		var light := clampf(1.0 - center.y / 80.0 + _random.randf_range(-0.25, 0.25), 0.1, 1.0)
		var color := Color(0.07, 0.13, 0.08).lerp(Color(0.34, 0.47, 0.25), light)
		for k in 22:
			var at := Vector2i(center + Vector2(_random.randf_range(-5.0, 5.0), _random.randf_range(-4.0, 4.0)))
			if Rect2i(Vector2i.ZERO, size).has_point(at):
				image.set_pixelv(at, color * _random.randf_range(0.8, 1.15) + Color(0, 0, 0, 1))
	return image


## Round light with four rays, for lamps seen from far away.
func _make_glow() -> Image:
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var at := (Vector2(x, y) + Vector2.ONE * 0.5 - Vector2.ONE * 32.0) / 32.0
			var tone := pow(maxf(1.0 - at.length(), 0.0), 3.0)
			tone += maxf(1.0 - absf(at.x) * 1.1, 0.0) * maxf(1.0 - absf(at.y) * 16.0, 0.0) * 0.35
			tone += maxf(1.0 - absf(at.y) * 1.1, 0.0) * maxf(1.0 - absf(at.x) * 16.0, 0.0) * 0.35
			image.set_pixel(x, y, Color(tone, tone, tone))
	return image


## Its sides match, so it can repeat.
func _make_noise(size: Vector2i, frequency: float, number: int, fractal := FastNoiseLite.FRACTAL_FBM) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = number
	noise.frequency = frequency
	noise.fractal_type = fractal
	return noise.get_seamless_image(size.x, size.y)


func _save(name: String, image: Image) -> void:
	var error := image.save_png(FOLDER + name + ".png")
	print(name, ": ", error_string(error))
