class_name DriftPalette
## One color per drift level, shared by everything that shows it, so the player
## learns a single code.

const LEVEL_COLORS: Array[Color] = [
	Color("4fc3f7"), Color("66e07a"), Color("ffd54a"), Color("ff9240"), Color("ff4d6d"),
]


static func get_level_color(level: int) -> Color:
	return LEVEL_COLORS[clampi(level, 0, LEVEL_COLORS.size() - 1)]
