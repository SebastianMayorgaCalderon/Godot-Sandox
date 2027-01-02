extends HudLayer
## Rear-view mirror. It hides while the whole screen looks back.
##
## The streaks and the air of the speed effect use the visual layer 2, and the
## mirror doesn't show them: they would pass right in front of it.
##
## It draws the world a second time, so it is small and stops when nobody sees it.

var _camera: ChaseCamera

@onready var _mirror: Control = %Mirror
@onready var _view: SubViewport = %View
@onready var _view_camera: Camera3D = %ViewCamera


func bind_to_car(car: PlayerCarController) -> void:
	_camera = car.camera
	if _camera == null:
		return
	_camera.looking_back_changed.connect(_on_looking_back_changed)
	_on_looking_back_changed(_camera.is_looking_back)


# One picture per physics frame is enough, even on faster screens.
func _physics_process(_delta: float) -> void:
	if _camera == null or not _mirror.is_visible_in_tree():
		return
	_view_camera.global_transform = _camera.get_mirror_place()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _on_looking_back_changed(is_looking_back: bool) -> void:
	_mirror.visible = not is_looking_back
