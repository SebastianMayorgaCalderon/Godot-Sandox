class_name DriftRing
extends Control
## Circular bar that fills up on the way to the next drift level.
##
## The thin outer ring is the re-drift timer: it empties between drifts.

@export var bar_width: float = 14.0
@export var redrift_bar_width: float = 4.0
@export var background_color: Color = Color(0.0, 0.0, 0.0, 0.5)
@export var redrift_color: Color = Color.WHITE
## Bar color while working towards level 1, 2, 3 and 4. The last one is for the full bar.
@export var level_colors: Array[Color] = [
	Color("4fc3f7"), Color("66e07a"), Color("ffd54a"), Color("ff9240"), Color("ff4d6d"),
]

var level: int = 0:
	set(value):
		level = value
		_refresh()

var progress: float = 0.0: ## 0 to 1.
	set(value):
		progress = value
		_refresh()

var redrift_left: float = 0.0: ## 1 to 0.
	set(value):
		redrift_left = value
		_refresh()

@onready var _percent_label: Label = %PercentLabel
@onready var _level_label: Label = %LevelLabel


func _ready() -> void:
	_refresh()


func _draw() -> void:
	var outer_radius := minf(size.x, size.y) * 0.5 - redrift_bar_width * 0.5
	var radius := outer_radius - redrift_bar_width - bar_width * 0.5
	_draw_bar(radius, 1.0, background_color, bar_width)
	_draw_bar(radius, progress, _get_color(), bar_width)
	_draw_bar(outer_radius, redrift_left, redrift_color, redrift_bar_width)


## Fills clockwise, starting at the top.
func _draw_bar(radius: float, amount: float, color: Color, width: float) -> void:
	if amount <= 0.0:
		return
	var start := -PI * 0.5
	draw_arc(size * 0.5, radius, start, start + TAU * minf(amount, 1.0), 64, color, width, true)


func _get_color() -> Color:
	return level_colors[mini(level, level_colors.size() - 1)]


func _refresh() -> void:
	if not is_node_ready():
		return
	_percent_label.text = "%d%%" % floori(progress * 100.0)
	_level_label.text = "NIVEL %d" % level
	queue_redraw()
