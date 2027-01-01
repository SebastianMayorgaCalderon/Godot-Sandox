extends Node
## Autoload. F11 switches between fullscreen and a window that fills the screen. The game starts in
## the mode chosen in Project Settings > Display > Window > Mode.
##
## It also keeps the game from drawing more frames than the screen can show. Without that
## limit, when V-Sync is off, the graphics card works at 100% for frames nobody sees.

const TIME_BETWEEN_CHECKS := 1.0       ## Seconds. The window can be moved to another screen.


func _ready() -> void:
	_limit_frames()
	var timer := Timer.new()
	timer.wait_time = TIME_BETWEEN_CHECKS
	timer.autostart = true
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	timer.timeout.connect(_limit_frames)
	add_child(timer)


func _limit_frames() -> void:
	var refresh_rate := DisplayServer.screen_get_refresh_rate(get_window().current_screen)
	Engine.max_fps = maxi(ceili(refresh_rate), 0) # Unknown rates are negative: no limit.


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		var window := get_window()
		var is_fullscreen := window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
		window.mode = Window.MODE_MAXIMIZED if is_fullscreen else Window.MODE_FULLSCREEN
