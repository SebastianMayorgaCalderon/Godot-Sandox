class_name ScoreDisplay
extends Control
## The score on screen. The points at risk grow next to the car, fly to the total
## when they are banked, and fall in red when a crash takes them.
##
## It fills the whole screen, so the points can travel across it. Sizes and times
## have one value for each drift level, starting with level 0.

@export_group("Points at risk")
@export var points_sizes: Array[int] = [26, 30, 34, 40, 48]
@export var multiplier_sizes: Array[int] = [26, 36, 44, 56, 72]
@export var level_up_pop: float = 0.5        ## How much bigger it gets for a moment on a new level.
@export var last_level_pulse: float = 0.05   ## How much it beats on the last level.
@export var pulse_speed: float = 12.0        ## In rad/s.

@export_group("Banked points")
@export var flight_sizes: Array[int] = [24, 32, 40, 54, 76]
## Seconds the points stay by the car before flying.
@export var hold_times: Array[float] = [0.6, 0.65, 0.75, 0.9, 1.1]
@export var flight_time: float = 0.4
@export var total_pops: Array[float] = [0.05, 0.15, 0.25, 0.4, 0.7]
@export var count_response: float = 10.0     ## Higher = the total counts up faster.
@export var pop_response: float = 8.0        ## Higher = everything goes back to its size faster.

@export_group("Flash")
@export_range(0.0, 1.0, 0.01) var flash_strength: float = 0.25 ## Only when banking on the last level.
@export var flash_time: float = 0.5

@export_group("Crash")
@export var lost_color: Color = Color("ff4d4d")
@export var fall_distance: float = 110.0
@export var fall_time: float = 1.1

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
var _flash_tween: Tween
var _send_waiting: Callable        ## Sends the points still waiting by the car.

@onready var _at_risk: Control = %AtRisk
@onready var _points_label: Label = %PointsLabel
@onready var _multiplier_label: Label = %MultiplierLabel
@onready var _total_label: Label = %TotalLabel
@onready var _last_points_label: Label = %LastPointsLabel
@onready var _flying: Control = %Flying
@onready var _flying_label: Label = %FlyingLabel
@onready var _flash: ColorRect = %Flash


func _ready() -> void:
	_style_at_risk()


func _process(delta: float) -> void:
	_time += delta
	var fade := exp(-pop_response * delta)
	_at_risk_pop *= fade
	_total_pop *= fade
	var pulse := last_level_pulse * sin(_time * pulse_speed) if _is_last_level() else 0.0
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

	# Two drifts in a row would be on top of each other.
	if _send_waiting.is_valid():
		_send_waiting.call()

	var label := _add_flying_label("+%s" % format_points(earned), _pick(flight_sizes), DriftPalette.get_level_color(level))
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, 0.2).from(Vector2.ONE * 0.4) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Out of the way, because the next drift may already be earning there.
	tween.parallel().tween_property(label, "position:y", _at_risk.position.y - label.size.y * 0.95, 0.2)
	tween.tween_interval(_pick(hold_times))
	_send_waiting = _fly_to_total.bind(label, tween, earned, _pick(total_pops))
	tween.tween_callback(_send_waiting)
	if _is_last_level():
		_show_flash()


func lose(at_risk: float) -> void:
	var text := "¡Choque! -%s" % format_points(roundi(at_risk))
	_last_points_label.modulate = lost_color
	_last_points_label.text = text

	var label := _add_flying_label(text, _pick(points_sizes), lost_color)
	label.position.y = _at_risk.position.y + _at_risk.size.y
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", label.position.y + fall_distance, fall_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(label, "rotation", deg_to_rad(-8.0), fall_time)
	tween.tween_property(label, "modulate:a", 0.0, fall_time * 0.4).set_delay(fall_time * 0.6)
	tween.chain().tween_callback(label.queue_free)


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


func _fly_to_total(label: Label, waiting: Tween, earned: int, pop: float) -> void:
	_send_waiting = Callable()
	waiting.kill()
	var target := _total_label.global_position + _total_label.size * Vector2(1.0, 0.5) - label.size * Vector2(0.75, 0.5)
	var tween := label.create_tween()
	tween.tween_property(label, "global_position", target, flight_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(label, "scale", Vector2.ONE * 0.5, flight_time).set_ease(Tween.EASE_IN)
	tween.tween_callback(_on_points_arrived.bind(label, earned, pop))


func _on_points_arrived(label: Label, earned: int, pop: float) -> void:
	label.queue_free()
	_in_flight -= earned
	_total_pop = maxf(_total_pop, pop)


## Appears where the points at risk are.
func _add_flying_label(text: String, font_size: int, color: Color) -> Label:
	var label: Label = _flying_label.duplicate()
	label.text = text
	label.modulate = color
	label.add_theme_font_size_override("font_size", font_size)
	label.show()
	_flying.add_child(label)
	label.reset_size()
	label.pivot_offset = label.size * 0.5
	label.position = _at_risk.position + _at_risk.size * Vector2(1.0, 0.5) - label.size * Vector2(1.0, 0.5)
	return label


func _show_flash() -> void:
	if _flash_tween and _flash_tween.is_running():
		return
	_flash.color = DriftPalette.get_level_color(level)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "color:a", 0.0, flash_time).from(flash_strength)


func _clear() -> void:
	for label in _flying.get_children():
		label.queue_free()
	_send_waiting = Callable()
	_in_flight = 0
	_shown_total = 0.0
	_last_points_label.text = ""


func _style_at_risk() -> void:
	if not is_node_ready():
		return
	_at_risk.modulate = DriftPalette.get_level_color(level)
	_points_label.add_theme_font_size_override("font_size", _pick(points_sizes))
	_multiplier_label.add_theme_font_size_override("font_size", _pick(multiplier_sizes))


func _is_last_level() -> bool:
	return level >= points_sizes.size() - 1


## The value for the current level.
func _pick(values: Array) -> Variant:
	return values[mini(level, values.size() - 1)]
