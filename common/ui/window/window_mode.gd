extends Node
## Autoload. F11 switches between fullscreen and a window that fills the screen. The game starts in
## the mode chosen in Project Settings > Display > Window > Mode.


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		var window := get_window()
		var is_fullscreen := window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
		window.mode = Window.MODE_MAXIMIZED if is_fullscreen else Window.MODE_FULLSCREEN
