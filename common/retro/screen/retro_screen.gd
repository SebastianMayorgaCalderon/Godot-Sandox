extends CanvasLayer
## Autoload. Makes the 3D world look like an old console: few lines and few colors.
## The HUD is drawn on top, at full size. L turns it on and off, to compare.

@export var lines: int = 480 ## Height of the picture. Less = bigger pixels, and less work for the graphics card.

var is_on: bool = true:
	set(value):
		is_on = value
		_refresh()

@onready var _colors: ColorRect = %Colors


func _ready() -> void:
	get_window().size_changed.connect(_refresh)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_retro_screen"):
		is_on = not is_on


## Each pixel of the picture takes a whole number of pixels of the screen, so all are the same size.
func _refresh() -> void:
	if not is_node_ready():
		return
	visible = is_on
	var window := get_window()
	var pixel_size := maxi(roundi(float(window.size.y) / lines), 1) if is_on else 1
	window.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST if is_on else Viewport.SCALING_3D_MODE_BILINEAR
	window.scaling_3d_scale = 1.0 / pixel_size
	(_colors.material as ShaderMaterial).set_shader_parameter("pixel_size", float(pixel_size))
