class_name SpeedLevel
extends Resource
## How the screen looks from one speed on. See [SpeedScreen].

@export_range(0.0, 600.0, 5.0, "suffix:km/h") var from_speed: float = 130.0
@export_range(0.0, 0.5, 0.01) var blur: float = 0.05
@export_range(0.0, 1.0, 0.05) var lines: float = 0.3      ## How many, from 0 to 1.
@export_range(0.2, 3.0, 0.1) var line_width: float = 1.0
## Screen heights without lines around the point the car travels to. Less = they close in on the car.
@export_range(0.0, 1.0, 0.05) var line_inner: float = 0.3
@export var line_color: Color = Color(0.25, 0.72, 1.0)
