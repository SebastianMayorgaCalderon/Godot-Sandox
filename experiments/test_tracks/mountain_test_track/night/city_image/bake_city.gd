extends SceneTree
## Takes the picture of the city that the game shows. The 3D city is only used here.
## Run it again after changing city_model, then open the editor to import the picture:
##   godot --path . -s experiments/test_tracks/mountain_test_track/night/city_image/bake_city.gd

const FOLDER := "res://experiments/test_tracks/mountain_test_track/night/city_image/"
const PICTURE_SIZE := Vector2i(4096, 640)
const METERS_WIDE := 3300.0
const LOOKING_DOWN := 4.0              ## Degrees. About what is seen from the road.


func _init() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var viewport := SubViewport.new()
	viewport.size = PICTURE_SIZE
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_8X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	viewport.add_child(load(FOLDER + "city_model.tscn").instantiate())

	var meters_high := METERS_WIDE * PICTURE_SIZE.y / PICTURE_SIZE.x
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = meters_high
	camera.far = 8000.0
	viewport.add_child(camera)
	# The model's front points to -Z, and the nearest lights go at the bottom of the picture.
	camera.rotation_degrees = Vector3(-LOOKING_DOWN, 180.0, 0.0)
	var nearest_light := Vector3(0.0, 0.0, -950.0)
	camera.position = nearest_light + camera.basis.y * (meters_high * 0.5 - 6.0) + camera.basis.z * 3000.0
	camera.make_current()

	for i in 5:
		await process_frame
	var error := viewport.get_texture().get_image().save_png(FOLDER + "city.png")
	print("Saved the city: ", error_string(error))
	quit(error)
