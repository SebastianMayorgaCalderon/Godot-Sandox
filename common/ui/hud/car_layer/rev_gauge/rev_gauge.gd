class_name RevGauge
extends Control
## Round dial of the engine, from 0 to 10. Set [member revs], from 0 to 1.

const START := deg_to_rad(130.0)   ## Lower left. Angles go clockwise.
const SWEEP := deg_to_rad(280.0)
const NUMBERS := 10

@export var font: Font
@export var font_size: int = 16
@export var line_color: Color = Color(0.93, 0.95, 0.93)
@export var limit_color: Color = Color(0.86, 0.1, 0.08)
@export var needle_color: Color = Color(1.0, 0.9, 0.1)
@export var limit: float = 0.85          ## Where the red part begins.
@export var response: float = 20.0       ## Higher = the needle moves faster.

var revs: float = 0.0

var _shown_revs: float = 0.0

@onready var _needle: Control = %Needle


func _ready() -> void:
	_needle.draw.connect(_draw_needle)


func _process(delta: float) -> void:
	_shown_revs = lerpf(_shown_revs, clampf(revs, 0.0, 1.0), 1.0 - exp(-response * delta))
	_needle.queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var radius := _get_radius()
	draw_circle(center, radius, Color(0.0, 0.0, 0.0, 0.35))
	var red_start := START + SWEEP * limit
	draw_arc(center, radius - 7.0, red_start, START + SWEEP, 24, limit_color, 12.0)
	draw_arc(center, radius, START, START + SWEEP, 64, Color.BLACK, 6.0)
	draw_arc(center, radius, START, START + SWEEP, 64, line_color, 3.0)
	for i in NUMBERS * 2 + 1:
		var direction := Vector2.from_angle(START + SWEEP * i / (NUMBERS * 2.0))
		var is_number := i % 2 == 0
		draw_line(center + direction * radius, center + direction * (radius - (12.0 if is_number else 7.0)), line_color, 3.0 if is_number else 2.0)
		if is_number:
			var text := str(i / 2)
			var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
			var middle := center + direction * (radius - 25.0)
			draw_string(font, middle + Vector2(-text_size.x * 0.5, font_size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)


func _draw_needle() -> void:
	var direction := Vector2.from_angle(START + SWEEP * _shown_revs)
	_needle.draw_line(size * 0.5 - direction * 8.0, size * 0.5 + direction * (_get_radius() - 12.0), needle_color, 3.0)


func _get_radius() -> float:
	return minf(size.x, size.y) * 0.5 - 3.0
