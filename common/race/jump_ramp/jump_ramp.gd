@tool
class_name JumpRamp
extends StaticBody3D
## Shortcut over the void: a ramp beside the road that throws fast cars to another
## part of it. It builds itself from two distances of the track.
##
## Any car going at least at [member min_speed] gets the exact push to come down at
## the landing, so the player only has to aim and be brave. Slower cars fall short.

const STEP := 1.0                 ## Meters between two points of the surface.
const SKIRT := 1.2                ## Meters the sides go down.
const SOLID_SKIRT := 0.5          ## The sides are only solid this far below the surface, or cars leaving it get caught.
const PAINT_HEIGHT := 0.04        ## The paint over the road is a little above it, to be seen.
const GRAVITY := 18.0             ## m/s2 during a jump. Softer than in a fall, to fly longer.
const LOWEST_PUSH := -10.0        ## m/s upwards. Extremely fast cars are held down a little, or they would fly too far.
const COLORS: Array[Color] = [Color(1.0, 0.45, 0.1), Color(0.12, 0.12, 0.15)]

## Meters of the track where the end of the ramp is.
@export_range(0.0, 10000.0, 1.0, "or_greater", "suffix:m") var distance: float = 0.0
## Meters of the track where cars come down.
@export_range(0.0, 10000.0, 1.0, "or_greater", "suffix:m") var landing_distance: float = 100.0
@export_range(50.0, 500.0, 5.0, "suffix:km/h") var min_speed: float = 150.0
@export var width: float = 12.0
@export var length: float = 16.0          ## From where it starts to rise to its end.
@export var height: float = 3.0
@export var painted_length: float = 18.0  ## Flat part before it, to show the way in.
@export var end_side: float = 27.0        ## Meters from the center line to the end. + = right.
@export var landing_side: float = 6.0

var _line: Path3D
var _solid_from: float = 0.0
var _end: Vector3
var _landing: Vector3

@onready var _mesh: MeshInstance3D = %Mesh
@onready var _shape: CollisionShape3D = %Shape
@onready var _sign: Label3D = %Sign


## The track calls it. Closer to the center line than [param road_edge] there is already a road.
func place(line: Path3D, road_edge: float) -> void:
	_line = line
	_solid_from = road_edge - 1.0
	_end = _get_road_point(distance, end_side)
	_landing = _get_road_point(landing_distance, landing_side)
	global_transform = Transform3D.IDENTITY
	_build()


## Where cars come down if they follow the ramp.
func get_landing() -> Vector3:
	return _landing


## Horizontal direction of the jump.
func get_direction() -> Vector3:
	return ((_landing - _end) * Vector3(1.0, 0.0, 1.0)).normalized()


func is_fast_enough(velocity: Vector3) -> bool:
	return Vector2(velocity.x, velocity.z).length() * 3.6 >= min_speed


## The same direction, faster by [param boost] m/s, and with the push upwards that ends at the landing.
func get_launch(from: Vector3, velocity: Vector3, boost: float) -> Vector3:
	var flat := velocity * Vector3(1.0, 0.0, 1.0)
	flat += flat.normalized() * boost
	var time := maxf((_landing - from).dot(flat.normalized()), 1.0) / flat.length()
	flat.y = maxf((_landing.y - from.y) / time + GRAVITY * time * 0.5, LOWEST_PUSH)
	return flat


func _get_road_point(at: float, side: float) -> Vector3:
	var curve := _line.curve
	var direction := curve.sample_baked(at + 1.0) - curve.sample_baked(at - 1.0)
	return _line.to_global(curve.sample_baked(at) + direction.cross(Vector3.UP).normalized() * side)


## A point of the surface, [param along] meters from where it starts to rise. It follows the slope of the road.
func _get_point(along: float, across: float) -> Vector3:
	var direction := get_direction()
	var point := _end + direction * (along - length) + direction.cross(Vector3.UP) * across
	point.y = _line.to_global(_line.curve.get_closest_point(_line.to_local(point * Vector3(1.0, 0.0, 1.0) + Vector3.UP * _end.y))).y
	return point + Vector3.UP * height * pow(maxf(along, 0.0) / length, 1.6)


func _build() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var half := width * 0.5
	var along := -painted_length
	while along < length:
		var next := minf(along + STEP, length)
		surface.set_color(COLORS[posmod(floori(along / 2.0), 2)])
		var across := -half
		while across < half:
			var corners: Array[Vector3] = [
				_get_point(along, across), _get_point(along, across + STEP),
				_get_point(next, across + STEP), _get_point(next, across),
			]
			if along >= 0.0 or _is_beyond_road(corners):
				faces.append_array([corners[0], corners[1], corners[2], corners[0], corners[2], corners[3]])
			_add_quad(surface, corners, Vector3.UP * PAINT_HEIGHT)
			across += STEP
		if along >= 0.0:
			for side: float in [-half, half]:
				_add_wall(surface, faces, _get_point(along, side), _get_point(next, side))
		along = next
	_add_wall(surface, faces, _get_point(length, -half), _get_point(length, half))
	surface.generate_normals()
	_mesh.mesh = surface.commit()

	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	_shape.shape = shape

	_sign.text = "SHORTCUT\n%d km/h" % roundi(min_speed)
	_sign.position = _get_point(length, 0.0) + Vector3.UP * 5.0
	_sign.basis = Basis.looking_at(get_direction())


func _is_beyond_road(corners: Array[Vector3]) -> bool:
	for corner in corners:
		var flat := _line.to_global(_line.curve.get_closest_point(_line.to_local(corner))) - corner
		if Vector2(flat.x, flat.z).length() > _solid_from:
			return true
	return false


func _add_wall(surface: SurfaceTool, faces: PackedVector3Array, a: Vector3, b: Vector3) -> void:
	var down := Vector3.DOWN * SKIRT
	_add_quad(surface, [a, b, b + down, a + down], Vector3.ZERO)
	a += Vector3.DOWN * SOLID_SKIRT
	b += Vector3.DOWN * SOLID_SKIRT
	faces.append_array([a, b, b + down, a, b + down, a + down])


func _add_quad(surface: SurfaceTool, corners: Array[Vector3], offset: Vector3) -> void:
	for i: int in [0, 2, 1, 0, 3, 2]:
		surface.add_vertex(corners[i] + offset)
