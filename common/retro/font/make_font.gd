extends SceneTree
## Draws the retro font from scratch, so it needs no license. Run it only to
## change it: it overwrites retro_font.res and retro_font_italic.res.
##   godot --headless --path . -s common/retro/font/make_font.gd
##
## Every letter has a black border drawn in, because fonts made of pixels can't
## have an outline added by a Label.

const FOLDER := "res://common/retro/font/"
const DOT := 2                ## Pixels of each dot of a letter.
const BORDER := 2             ## Pixels.
const ROWS := 8               ## Dots of each letter, from top to bottom. The last one is for tails.
const SIZE := 20              ## The size where a pixel of the font is a pixel of the screen.
const ITALIC_LEAN := 0.28

## Each letter from "!" to "~": five columns of dots. The lowest bit is the top one.
const LETTERS := """00005F0000 0007000700 147F147F14 242A7F2A12 2313086462 3649562050 0005030000 001C224100
0041221C00 2A1C7F1C2A 08083E0808 0050300000 0808080808 0060600000 2010080402 3E5149453E 00427F4000 4261514946
2141454B31 1814127F10 2745454539 3C4A494930 0171090503 3649494936 064949291E 0036360000 0056360000 0008142241
1414141414 4122140800 0201510906 324979413E 7E1111117E 7F49494936 3E41414122 7F4141221C 7F49494941 7F09090101
3E41415132 7F0808087F 00417F4100 2040413F01 7F08142241 7F40404040 7F0204027F 7F0408107F 3E4141413E 7F09090906
3E4151215E 7F09192946 4649494931 01017F0101 3F4040403F 1F2040201F 7F2018207F 6314081463 0304780403 6151494543
00007F4141 0204081020 41417F0000 0402010204 4040404040 0001020400 2054545478 7F48444438 3844444420 384444487F
3854545418 087E090102 081454543C 7F08040478 00447D4000 2040443D00 007F102844 00417F4000 7C04180478 7C08040478
3844444438 7C14141408 081414187C 7C08040408 4854545420 043F444020 3C4040207C 1C2040201C 3C4030403C 4428102844
0C5050503C 4464544C44 0008364100 00007F0000 0041360800 08082A1C08"""


func _initialize() -> void:
	_save("retro_font", 0.0)
	_save("retro_font_italic", ITALIC_LEAN)
	quit()


func _save(name: String, lean: float) -> void:
	var letters := LETTERS.replace("\n", " ").split(" ", false)
	assert(letters.size() == 94)
	var height := ROWS * DOT + BORDER * 2
	var extra := ceili(height * lean)
	var cell := Vector2i(5 * DOT + 1 + BORDER * 2 + extra, height)
	var image := Image.create_empty((cell.x + 1) * 16, (cell.y + 1) * 6, false, Image.FORMAT_RGBA8)

	var font := FontFile.new()
	var size := Vector2i(SIZE, 0)
	font.fixed_size = SIZE
	font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.set_cache_ascent(0, SIZE, 7 * DOT + BORDER)
	font.set_cache_descent(0, SIZE, DOT + BORDER)
	for i in letters.size():
		var place := Vector2i(i % 16, i / 16) * (cell + Vector2i.ONE)
		_draw_letter(image, place, cell, letters[i].hex_decode(), lean)
		_add_glyph(font, size, 33 + i, Rect2(place, cell), 6 * DOT + 1)
	_add_glyph(font, size, 32, Rect2(0, 0, 0, 0), 4 * DOT)
	font.set_texture_image(0, size, 0, image)
	print(name, ": ", error_string(ResourceSaver.save(font, FOLDER + name + ".res", ResourceSaver.FLAG_COMPRESS)))


## White with a black border, so a Label can paint it with any color.
func _draw_letter(image: Image, place: Vector2i, cell: Vector2i, columns: PackedByteArray, lean: float) -> void:
	var dots: Dictionary[Vector2i, bool] = {}
	for column in 5:
		for row in ROWS:
			if columns[column] & (1 << row) == 0:
				continue
			# One pixel wider than tall: the letters look bolder.
			for y in DOT:
				for x in DOT + 1:
					var at := Vector2i(column * DOT + x + BORDER, row * DOT + y + BORDER)
					at.x += roundi((cell.y - at.y) * lean)
					dots[at] = true
	for at in dots:
		for y in range(-BORDER, BORDER + 1):
			for x in range(-BORDER, BORDER + 1):
				var near := at + Vector2i(x, y)
				if absi(x) + absi(y) <= BORDER + 1 and Rect2i(Vector2i.ZERO, cell).has_point(near):
					image.set_pixelv(place + near, Color.BLACK)
	for at in dots:
		if Rect2i(Vector2i.ZERO, cell).has_point(at):
			image.set_pixelv(place + at, Color.WHITE)


func _add_glyph(font: FontFile, size: Vector2i, character: int, area: Rect2, advance: int) -> void:
	font.set_glyph_advance(0, SIZE, character, Vector2(advance, 0))
	font.set_glyph_offset(0, size, character, Vector2(-BORDER, -7 * DOT - BORDER))
	font.set_glyph_size(0, size, character, area.size)
	font.set_glyph_uv_rect(0, size, character, area)
	font.set_glyph_texture_idx(0, size, character, 0)
