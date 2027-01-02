class_name SpeedScreen
extends CanvasLayer
## The faster the car goes, the more the edges of the picture blur, with lines that
## come out of the point it travels to. It is under the HUD, so the data stays sharp.
##
## V turns the blur off, together with the shake of the camera.

const MPS_TO_KMH := 3.6

@export var car: PlayerCarController

@export_group("Blur")
@export_range(0.0, 600.0, 5.0, "suffix:km/h") var blur_from: float = 130.0
@export_range(0.0, 600.0, 5.0, "suffix:km/h") var blur_full: float = 290.0
@export_range(0.0, 0.5, 0.01) var strongest_blur: float = 0.16

@export_group("Lines")
@export_range(0.0, 600.0, 5.0, "suffix:km/h") var lines_from: float = 140.0
@export_range(0.0, 600.0, 5.0, "suffix:km/h") var lines_full: float = 290.0
@export var line_flow: float = 0.11          ## How fast they go by, for each meter travelled.

@export var response: float = 4.0            ## Higher = it follows the speed faster.

var _blur: float = 0.0                       ## From 0 to 1.
var _lines: float = 0.0
var _flow: float = 0.0

@onready var _picture: ColorRect = %Picture
@onready var _material: ShaderMaterial = _picture.material


func _ready() -> void:
	car.teleported.connect(_stop)
	_stop()


func _stop() -> void:
	_blur = 0.0
	_lines = 0.0
	hide()


# Runs after the car's own _physics_process, because parents go first.
func _physics_process(delta: float) -> void:
	var kmh := 0.0 if car.is_falling() else absf(car.get_speed()) * MPS_TO_KMH
	var pace := 1.0 - exp(-response * delta)
	_blur = lerpf(_blur, smoothstep(blur_from, blur_full, kmh) if ChaseCamera.is_shake_on() else 0.0, pace)
	_lines = lerpf(_lines, smoothstep(lines_from, lines_full, kmh), pace)
	var camera := get_viewport().get_camera_3d()
	# The result of the race shows the car without effects.
	visible = camera != null and camera == car.camera and maxf(_blur, _lines) > 0.01
	if visible:
		_follow(camera, delta)


func _follow(camera: Camera3D, delta: float) -> void:
	var travel := Vector3.FORWARD.rotated(Vector3.UP, car.get_travel_yaw()) * signf(car.get_speed())
	# Looking back, everything goes away into the point the car comes from.
	var ahead := 1.0 if travel.dot(-camera.global_basis.z) >= 0.0 else -1.0
	_flow += absf(car.get_speed()) * delta * line_flow * ahead
	var screen := camera.get_viewport().get_visible_rect().size
	var way := camera.unproject_position(camera.global_position + travel * ahead * 100.0) / screen
	_material.set_shader_parameter("vanishing_point", way)
	_material.set_shader_parameter("car_point", camera.unproject_position(car.global_position + Vector3.UP * 0.5) / screen)
	_material.set_shader_parameter("aspect", screen.x / screen.y)
	_material.set_shader_parameter("pixel_lines", get_window().size.y * get_window().scaling_3d_scale)
	_material.set_shader_parameter("flow", fposmod(_flow, 1000.0))
	_material.set_shader_parameter("blur", _blur * strongest_blur)
	_material.set_shader_parameter("lines", _lines)
