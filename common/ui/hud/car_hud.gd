class_name CarHud
extends CanvasLayer
## Everything a car shows on screen. It only puts the layers together: each child
## is a [HudLayer] and takes care of itself. Lower in the tree = drawn on top.
##
## The README says what each layer shows and which part of the screen it uses.

var _hidden_layers: Array[HudLayer] = [] ## By the result of the race.


## Called once by the car, right after the HUD is added to the tree.
func bind_to_car(car: PlayerCarController) -> void:
	for layer in get_children():
		if layer is HudLayer:
			layer.bind_to_car(car)
	if car.race:
		car.race.result_ready.connect(_hide_for_results)
		car.started_over.connect(_show_again)


func _hide_for_results() -> void:
	for layer in get_children():
		if layer is HudLayer and layer.visible and not layer.shown_in_results:
			layer.hide()
			_hidden_layers.append(layer)


func _show_again() -> void:
	for layer in _hidden_layers:
		layer.show()
	_hidden_layers.clear()
