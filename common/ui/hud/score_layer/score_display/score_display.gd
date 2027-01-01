class_name ScoreDisplay
extends Control
## The score on screen: the points at risk grow next to the car, and the total
## stays in the corner. [PointsFlight] takes the points from one to the other.
##
## It fills the whole screen, so the points can travel across it. Sizes have one
## value for each drift level, starting with level 0.

@export_group("Points at risk")
@export var points_sizes: Array[int] = [26, 30, 34, 40, 48]
@export var multiplier_sizes: Array[int] = [26, 36, 44, 56, 72]
@export var level_up_pop: float = 0.5        ## How much bigger it gets for a moment on a new level.
@export var last_level_pulse: float = 0.05   ## How much it beats on the last level.
@export var pulse_speed: float = 12.0        ## In rad/s.

@export_group("Total")
@export var count_response: float = 10.0     ## Higher = the total counts up faster.
@export var pop_response: float = 8.0        ## Higher = everything goes back to its size faster.

var settings: GameSettings         ## How long the points wait by the car before flying.

var level: int = 0:
	set(value):
		if value > level:
			_at_risk_pop = level_up_pop
		level = value
		_style_at_risk()

var _total: int = 0
var _in_flight: int = 0            ## Already in the total, but still on their way on screen.
var _shown_total: float = 0.0
var _at_risk_pop: float = 0.0      ## Extra size, going back to 0.
var _total_pop: float = 0.0
var _time: float = 0.0

@onready var _at_risk: Control = %AtRisk
@onready var _points_label: Label = %PointsLabel
@onready var _multiplier_label: Label = %MultiplierLabel
@onready var _total_label: Label = %TotalLabel
@onready var _last_points_label: Label = %LastPointsLabel
@onready var _flight: PointsFlight = %PointsFlight


func _ready() -> void:
	_flight.arrived.connect(_on_points_arrived)
	_style_at_risk()


func _process(delta: float) -> void:
	_time += delta
	var fade := exp(-pop_response * delta)
	_at_risk_pop *= fade
	_total_pop *= fade
	var is_last_level := level >= points_sizes.size() - 1
	var pulse := last_level_pulse * sin(_time * pulse_speed) if is_last_level else 0.0
	_at_risk.scale = Vector2.ONE * (1.0 + _at_risk_pop + pulse)
	_total_label.scale = Vector2.ONE * (1.0 + _total_pop)
	_count_total(delta)


## Call it every frame, or whenever something changes.
func show_score(at_risk: float, multiplier: int, total: int) -> void:
	_at_risk.visible = at_risk > 0.0
	_points_label.text = format_points(roundi(at_risk))
	_multiplier_label.text = "X%d" % multiplier
	if total < _total: # Back to the start.
		_clear()
	_total = total


## Sends the points to the total, which only counts them when they arrive.
func bank(at_risk: float, multiplier: int, earned: int) -> void:
	_last_points_label.modulate = Color.WHITE
	_last_points_label.text = "%s x %d = +%s" % [format_points(roundi(at_risk)), multiplier, format_points(earned)]
	_in_flight += earned
	_flight.fly(earned, level, _pick(settings.points_wait_times))


## Pushing against a wall crashes again and again for a few points, and only the
## first one matters.
func lose(at_risk: float) -> void:
	if _flight.is_falling():
		return
	var text := "Crash! -%s" % format_points(roundi(at_risk))
	_last_points_label.modulate = _flight.lost_color
	_last_points_label.text = text
	_flight.fall(text, level)


## 12345 -> "12,345"
static func format_points(points: int) -> String:
	var text := str(points)
	for i in range(text.length() - 3, 0, -3):
		text = text.insert(i, ",")
	return text


func _count_total(delta: float) -> void:
	var target := float(_total - _in_flight)
	_shown_total = lerpf(target, _shown_total, exp(-count_response * delta))
	if absf(target - _shown_total) < 1.0:
		_shown_total = target
	_total_label.text = format_points(roundi(_shown_total))


func _on_points_arrived(earned: int, pop: float) -> void:
	_in_flight -= earned
	_total_pop = maxf(_total_pop, pop)


func _clear() -> void:
	_flight.clear()
	_in_flight = 0
	_shown_total = 0.0
	_last_points_label.text = ""


func _style_at_risk() -> void:
	if not is_node_ready():
		return
	_at_risk.modulate = DriftPalette.get_level_color(level)
	_points_label.add_theme_font_size_override("font_size", _pick(points_sizes))
	_multiplier_label.add_theme_font_size_override("font_size", _pick(multiplier_sizes))


## The value for the current level.
func _pick(values: Array) -> Variant:
	return values[mini(level, values.size() - 1)]
