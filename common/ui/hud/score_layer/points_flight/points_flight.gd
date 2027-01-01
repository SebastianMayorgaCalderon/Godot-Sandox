class_name PointsFlight
extends Control
## How the points of a drift travel to the total, and how they fall in a crash.
## Every size, time and effect of it is here, and nothing else is.
##
## To try another style, change the values in the Inspector or replace this scene
## in [code]score_display.tscn[/code]. A replacement needs [signal arrived],
## [method fly], [method fall], [method is_falling] and [method clear]. See it without driving in
## [code]preview/score_preview.tscn[/code].
##
## Sizes have one value for each drift level, starting with level 0.

## The points reached the total. [param pop] is how much bigger the total gets for a moment.
signal arrived(earned: int, pop: float)

@export var from: Control    ## The points start here. Like this scene, it is placed from the corner of the screen.
@export var target: Control  ## And end here.

@export_group("Appear")
@export var sizes: Array[int] = [24, 32, 40, 54, 76]
@export var appear_time: float = 0.2
@export_range(0.0, 2.0, 0.05) var appear_scale: float = 0.4 ## Smaller than 1 = they grow when they appear.

@export_group("Flight")
@export var flight_time: float = 0.4
@export var flight_curve: Tween.TransitionType = Tween.TRANS_CUBIC
@export_range(0.0, 2.0, 0.05) var arrival_scale: float = 0.5
@export var total_pops: Array[float] = [0.05, 0.15, 0.25, 0.4, 0.7]

@export_group("Flash")
@export_range(0.0, 1.0, 0.01) var flash_strength: float = 0.25 ## Only on the last level.
@export var flash_time: float = 0.5

@export_group("Crash")
@export var lost_sizes: Array[int] = [26, 30, 34, 40, 48]
@export var lost_color: Color = Color("ff4d4d")
@export var fall_distance: float = 110.0
@export var fall_time: float = 1.1
@export_range(-45.0, 45.0, 1.0, "radians_as_degrees") var fall_tilt: float = deg_to_rad(-8.0)

var _flash_tween: Tween
var _fall_tween: Tween
var _send_waiting: Callable  ## Sends the points still waiting by the car.

@onready var _flying: Control = %Flying
@onready var _flying_label: Label = %FlyingLabel
@onready var _flash: ColorRect = %Flash


## The points appear, wait by the car for [param wait] seconds and fly to the total.
func fly(earned: int, level: int, wait: float) -> void:
	# Two drifts in a row would be on top of each other.
	if _send_waiting.is_valid():
		_send_waiting.call()

	var label := _add_label("+%s" % ScoreDisplay.format_points(earned), _pick(sizes, level), DriftPalette.get_level_color(level))
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, appear_time).from(Vector2.ONE * appear_scale) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Out of the way, because the next drift may already be earning there.
	tween.parallel().tween_property(label, "position:y", from.position.y - label.size.y * 0.95, appear_time)
	tween.tween_interval(wait)
	_send_waiting = _fly_to_target.bind(label, tween, earned, _pick(total_pops, level))
	tween.tween_callback(_send_waiting)
	if level >= sizes.size() - 1:
		_show_flash(DriftPalette.get_level_color(level))


## The points are lost: they fall and disappear.
func fall(text: String, level: int) -> void:
	var label := _add_label(text, _pick(lost_sizes, level), lost_color)
	label.position.y = from.position.y + from.size.y
	var tween := label.create_tween().set_parallel()
	_fall_tween = tween
	tween.tween_property(label, "position:y", label.position.y + fall_distance, fall_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(label, "rotation", fall_tilt, fall_time)
	tween.tween_property(label, "modulate:a", 0.0, fall_time * 0.4).set_delay(fall_time * 0.6)
	tween.chain().tween_callback(label.queue_free)


func is_falling() -> bool:
	return _fall_tween != null and _fall_tween.is_running()


## Removes everything on its way, without arriving.
func clear() -> void:
	for label in _flying.get_children():
		label.queue_free()
	_send_waiting = Callable()
	if _fall_tween:
		_fall_tween.kill()


func _fly_to_target(label: Label, waiting: Tween, earned: int, pop: float) -> void:
	_send_waiting = Callable()
	waiting.kill()
	var end := target.global_position + target.size * Vector2(1.0, 0.5) - label.size * Vector2(0.75, 0.5)
	var tween := label.create_tween()
	tween.tween_property(label, "global_position", end, flight_time).set_trans(flight_curve).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(label, "scale", Vector2.ONE * arrival_scale, flight_time).set_ease(Tween.EASE_IN)
	tween.tween_callback(_arrive.bind(label, earned, pop))


func _arrive(label: Label, earned: int, pop: float) -> void:
	label.queue_free()
	arrived.emit(earned, pop)


func _add_label(text: String, font_size: int, color: Color) -> Label:
	var label: Label = _flying_label.duplicate()
	label.text = text
	label.modulate = color
	label.add_theme_font_size_override("font_size", font_size)
	label.show()
	_flying.add_child(label)
	label.reset_size()
	label.pivot_offset = label.size * 0.5
	label.position = from.position + from.size * Vector2(1.0, 0.5) - label.size * Vector2(1.0, 0.5)
	return label


func _show_flash(color: Color) -> void:
	if _flash_tween and _flash_tween.is_running():
		return
	_flash.color = color
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "color:a", 0.0, flash_time).from(flash_strength)


func _pick(values: Array, level: int) -> Variant:
	return values[mini(level, values.size() - 1)]
