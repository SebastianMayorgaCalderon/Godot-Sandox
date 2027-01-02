class_name SpeedScreen
extends CanvasLayer
## The edges of the picture blur, with lines that come out of the point the car
## travels to. It has levels, so the player feels each step up in speed: a flash of
## lines announces the new one. It is under the HUD, so the data stays sharp.
##
## V turns the blur off, together with the shake of the camera.

const MPS_TO_KMH := 3.6

@export var car: PlayerCarController

## From the slowest to the fastest. Below the first one there is no effect.
@export var levels: Array[SpeedLevel] = []
## The car has to slow down this much to lose a level, so it doesn't flicker between two.
@export_range(0.0, 50.0, 1.0, "suffix:km/h") var margin: float = 8.0
@export var line_flow: float = 0.11          ## How fast they go by, for each meter travelled.
@export var response: float = 5.0            ## Higher = it changes level faster.

@export_group("Flash of a new level")
@export_range(0.0, 2.0, 0.1) var flash_strength: float = 0.8 ## 0 = none.
@export var flash_time: float = 0.45         ## Seconds.

var _level: int = 0                          ## 0 = no effect, 1 = the first of the list.
var _blur: float = 0.0
var _lines: float = 0.0
var _line_width: float = 1.0
var _line_inner: float = 0.3
var _line_color: Color = Color.WHITE
var _flash: float = 0.0                      ## From 1, just arrived, to 0.
var _flow: float = 0.0

@onready var _picture: ColorRect = %Picture
@onready var _material: ShaderMaterial = _picture.material


func _ready() -> void:
	car.teleported.connect(_stop)
	_stop()


func _stop() -> void:
	_level = 0
	_blur = 0.0
	_lines = 0.0
	_flash = 0.0
	hide()


# Runs after the car's own _physics_process, because parents go first.
func _physics_process(delta: float) -> void:
	_update_level(0.0 if car.is_falling() else absf(car.get_speed()) * MPS_TO_KMH)
	_approach_level(delta)
	var camera := get_viewport().get_camera_3d()
	# The result of the race shows the car without effects.
	visible = camera != null and camera == car.camera and (_blur > 0.002 or _lines > 0.01)
	if visible:
		_follow(camera, delta)


func _update_level(kmh: float) -> void:
	while _level < levels.size() and kmh >= levels[_level].from_speed:
		_level += 1
		_flash = 1.0
	while _level > 0 and kmh < levels[_level - 1].from_speed - margin:
		_level -= 1


func _approach_level(delta: float) -> void:
	var pace := 1.0 - exp(-response * delta)
	_flash = move_toward(_flash, 0.0, delta / flash_time)
	if _level == 0:
		_blur = lerpf(_blur, 0.0, pace)
		_lines = lerpf(_lines, 0.0, pace)
		return
	var level := levels[_level - 1]
	_blur = lerpf(_blur, level.blur if ChaseCamera.is_shake_on() else 0.0, pace)
	_lines = lerpf(_lines, level.lines, pace)
	_line_width = lerpf(_line_width, level.line_width, pace)
	_line_inner = lerpf(_line_inner, level.line_inner, pace)
	_line_color = _line_color.lerp(level.line_color, pace)


func _follow(camera: Camera3D, delta: float) -> void:
	var travel := Vector3.FORWARD.rotated(Vector3.UP, car.get_travel_yaw()) * (-1.0 if car.get_speed() < 0.0 else 1.0)
	# Looking back, everything goes away into the point the car comes from.
	var ahead := 1.0 if travel.dot(-camera.global_basis.z) >= 0.0 else -1.0
	_flow += absf(car.get_speed()) * delta * line_flow * ahead
	var screen := camera.get_viewport().get_visible_rect().size
	# Travelling sideways to the camera, that point isn't on the screen: the last one stays.
	if absf(travel.dot(camera.global_basis.z)) > 0.05:
		var way := camera.unproject_position(camera.global_position + travel * ahead * 100.0) / screen
		_material.set_shader_parameter("vanishing_point", way)
	_material.set_shader_parameter("car_point", camera.unproject_position(car.global_position + Vector3.UP * 0.5) / screen)
	_material.set_shader_parameter("aspect", screen.x / screen.y)
	_material.set_shader_parameter("pixel_lines", get_window().size.y * get_window().scaling_3d_scale)
	_material.set_shader_parameter("flow", fposmod(_flow, 1000.0))
	_material.set_shader_parameter("blur", _blur)
	_material.set_shader_parameter("lines", _lines)
	_material.set_shader_parameter("line_glow", 1.0 + _flash * flash_strength)
	_material.set_shader_parameter("line_width", _line_width * (1.0 + _flash * flash_strength * 0.5))
	_material.set_shader_parameter("line_inner", _line_inner)
	_material.set_shader_parameter("line_color", _line_color)
