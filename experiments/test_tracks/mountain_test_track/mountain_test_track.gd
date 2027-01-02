@tool
class_name MountainTestTrack
extends RoadTrack
## Road from A to B that goes down a mountain, with rock on the left and nothing
## on the right: a car that goes over the edge falls. It is night, and the road goes
## down to a city.

const APRON_SEGMENTS := 8      ## Road behind the start.
const ROCK_STEP := 2           ## Road sections for each section of rock. Fewer pieces look more like rock.
const WALL_HEIGHT := 12.0      ## Of the invisible blocks in front of the rock.
const WALL_THICKNESS := 6.0
const POST_SPACING := 3        ## Road sections between two posts of the edge.
## Shape of the rock: meters away from the road and up, from its base to its top.
const ROCK_SHAPE: Array[Vector2] = [
	Vector2(0.0, -1.0), Vector2(1.2, 6.0), Vector2(3.5, 15.0), Vector2(11.0, 27.0), Vector2(24.0, 44.0), Vector2(40.0, 52.0),
]
const CLIFF_STEPS: Array[float] = [0.0, 0.04, 0.14, 0.34, 0.62, 1.0] ## Parts of the whole drop.
const CLIFF_LEAN := 0.12       ## Meters away from the road for each meter down.

@export_range(0.0, 10.0, 0.5, "suffix:m") var shoulder_width: float = 2.5: ## Gravel between the edge line and the drop.
	set(value):
		shoulder_width = value
		_rebuild()

@export_range(5.0, 100.0, 1.0, "suffix:m") var fall_depth: float = 30.0 ## Falling this far under the road counts as lost.
@export var valley_height: float = -40.0
@export var rock_color: Color = Color(0.56, 0.33, 0.23)
@export var dark_rock_color: Color = Color(0.33, 0.2, 0.17)
@export var city_distance: float = 1600.0      ## From the end of the road to the center of the city.
@export var ridge_distance: float = 330.0      ## From the road to the other side of the canyon.

var _noise := FastNoiseLite.new()

@onready var _finish_arch: TrackArch = %FinishArch
@onready var _ground: StaticBody3D = %Ground
@onready var _shoulder_mesh: MeshInstance3D = %ShoulderMesh
@onready var _rock: StaticBody3D = %Rock
@onready var _rock_mesh: MeshInstance3D = %RockMesh
@onready var _scenery_shape: CollisionShape3D = %SceneryShape
@onready var _ridge_mesh: MeshInstance3D = %RidgeMesh
@onready var _road_lights: RoadLights = %RoadLights
@onready var _scenery: RoadScenery = %RoadScenery
@onready var _city: Node3D = %City
@onready var _environment: WorldEnvironment = %WorldEnvironment
@onready var _ramps: Node3D = %Ramps
@onready var _posts: MultiMeshInstance3D = %Posts


func _ready() -> void:
	super()
	if not Engine.is_editor_hint():
		_car.lights.is_on = true
		_car.progress.finish_distance = _finish_arch.distance


func _is_out_of_bounds(point: Vector3) -> bool:
	return point.y < _centerline.curve.get_closest_point(point).y - fall_depth


func _get_drivable_half_width() -> float:
	return road_width * 0.5 + shoulder_width


## The line starts at the start, but the road begins a little before.
func _sample_centerline() -> PackedVector3Array:
	var centers := super()
	var backwards := (centers[0] - centers[1]) * Vector3(1.0, 0.0, 1.0)
	_first_distance = -APRON_SEGMENTS * _spacing
	for i in APRON_SEGMENTS:
		centers.insert(0, centers[0] + backwards)
	return centers


func _build_sides(centers: PackedVector3Array, rights: PackedVector3Array) -> void:
	_noise.frequency = 0.02
	_noise.seed = 7
	_build_ground(centers, rights)
	_build_rock_walls(centers, rights)
	_build_mountain(centers, rights)
	_build_far_ridge(centers)
	_place_posts(centers, rights)
	_road_lights.place(centers, rights, road_width, road_width * 0.5 + shoulder_width * 0.6)
	_build_scenery(centers, rights)
	_place_city(centers)
	_finish_arch.place(_centerline, road_width)
	for ramp: JumpRamp in _ramps.get_children():
		ramp.place(_centerline, road_width * 0.5 + shoulder_width)
	(_road_mesh.material_override as ShaderMaterial).set_shader_parameter("finish_line_at", _finish_arch.distance)


## What the car drives on: the road and the gravel beside it.
func _build_ground(centers: PackedVector3Array, rights: PackedVector3Array) -> void:
	var half_width := road_width * 0.5
	var edge := half_width + shoulder_width
	var gravel := SurfaceTool.new()
	gravel.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	for i in _get_segment_count(centers):
		var left_a := centers[i] - rights[i] * (half_width + 1.0)
		var left_b := centers[i + 1] - rights[i + 1] * (half_width + 1.0)
		var right_a := centers[i] + rights[i] * edge
		var right_b := centers[i + 1] + rights[i + 1] * edge
		faces.append_array([left_a, right_b, right_a, left_a, left_b, right_b])
		_add_quad(gravel, Vector3.UP, [
			centers[i] + rights[i] * half_width, right_a, right_b, centers[i + 1] + rights[i + 1] * half_width,
		])
	_shoulder_mesh.mesh = gravel.commit()

	_remove_shapes(_ground)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	_ground.shape_owner_add_shape(_ground.create_shape_owner(_ground), shape)


## Flat blocks in front of the rock, so the car glides along it. Two more close
## the road behind the start and at the end.
func _build_rock_walls(centers: PackedVector3Array, rights: PackedVector3Array) -> void:
	_remove_shapes(_rock)
	_add_wall_blocks(_rock, centers, rights, -1.0, WALL_HEIGHT, WALL_THICKNESS)
	var end := centers.size() - 1
	var shapes_owner := _rock.create_shape_owner(_rock)
	for cap: Array in [[0, centers[0] - centers[1]], [end, centers[end] - centers[end - 1]]]:
		var out: Vector3 = (cap[1] * Vector3(1.0, 0.0, 1.0)).normalized()
		var across: Vector3 = rights[cap[0]] * (road_width * 0.5 + shoulder_width)
		var points := PackedVector3Array()
		for corner: Vector3 in [-across, across, -across + out * WALL_THICKNESS, across + out * WALL_THICKNESS]:
			points.append(centers[cap[0]] + corner + Vector3.DOWN)
			points.append(centers[cap[0]] + corner + Vector3.UP * WALL_HEIGHT)
		var block := ConvexPolygonShape3D.new()
		block.points = points
		_rock.shape_owner_add_shape(shapes_owner, block)


func _build_mountain(centers: PackedVector3Array, rights: PackedVector3Array) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rock_before := PackedVector3Array()
	var cliff_before := PackedVector3Array()
	var sections := range(0, centers.size(), ROCK_STEP)
	if sections.back() != centers.size() - 1:
		sections.append(centers.size() - 1)
	for i: int in sections:
		var rock := _get_rock_section(centers[i] - rights[i] * road_width * 0.5, -rights[i])
		var cliff := _get_cliff_section(centers[i] + rights[i] * (road_width * 0.5 + shoulder_width), rights[i])
		if not rock_before.is_empty():
			_add_strip(surface, rock_before, rock, rights[i] + Vector3.UP * 0.5)
			_add_strip(surface, cliff_before, cliff, rights[i] + Vector3.UP * 0.2)
		rock_before = rock
		cliff_before = cliff

	# The blocks that close the road, covered with rock.
	var end := centers.size() - 1
	for cap: Array in [[0, centers[1] - centers[0]], [end, centers[end - 1] - centers[end]]]:
		var across: Vector3 = rights[cap[0]] * (road_width * 0.5 + shoulder_width)
		var left: Vector3 = centers[cap[0]] - across
		var right: Vector3 = centers[cap[0]] + across
		_add_strip(surface, [left + Vector3.DOWN * 2.0, left + Vector3.UP * WALL_HEIGHT], [right + Vector3.DOWN * 2.0, right + Vector3.UP * 7.0], cap[1])
	_rock_mesh.mesh = surface.commit()
	var shape: ConcavePolygonShape3D = _rock_mesh.mesh.create_trimesh_shape()
	shape.backface_collision = true
	_scenery_shape.shape = shape


## Noise only pushes the rock away from the road, so it never covers the blocks.
func _get_rock_section(base: Vector3, outwards: Vector3) -> PackedVector3Array:
	var points := PackedVector3Array()
	for step in ROCK_SHAPE:
		var point := base + outwards * step.x + Vector3.UP * step.y
		if step.y > 0.0:
			var push := _noise.get_noise_3dv(point * 2.0) + 0.5
			point += outwards * maxf(push, 0.0) * minf(step.y * 0.3, 7.0) + Vector3.UP * push * step.y * 0.35
		points.append(point)
	return points


func _get_cliff_section(edge: Vector3, outwards: Vector3) -> PackedVector3Array:
	var points := PackedVector3Array()
	var drop := edge.y - valley_height
	for step in CLIFF_STEPS:
		var down := drop * step
		var point := edge + Vector3.DOWN * down
		if step > 0.0:
			point += outwards * (down * CLIFF_LEAN + _noise.get_noise_3dv(point * 2.0) * minf(down * 0.25, 7.0))
		points.append(point)
	return points


## The other side of the canyon. It follows the road from far away, in a straight line.
func _build_far_ridge(centers: PackedVector3Array) -> void:
	var box := AABB(centers[0], Vector3.ZERO)
	for center in centers:
		box = box.expand(center)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var before := PackedVector3Array()
	var z := box.end.z + 500.0
	while z > box.position.z - 500.0:
		var section := PackedVector3Array()
		var road_height := remap(z, box.end.z, box.position.z, box.end.y, box.position.y)
		for step: Vector2 in [Vector2(0.0, 0.0), Vector2(50.0, 0.35), Vector2(75.0, 0.7), Vector2(150.0, 0.85), Vector2(190.0, 1.0), Vector2(330.0, 1.1)]:
			var point := Vector3(box.end.x + ridge_distance + step.x, 0.0, z)
			var height := (clampf(road_height, box.position.y, box.end.y) - valley_height + 70.0) * step.y
			point.y = valley_height + height * (1.0 + _noise.get_noise_3dv(point * 0.5) * 0.5)
			point.x += _noise.get_noise_3dv(point * 0.6) * 70.0
			section.append(point)
		if not before.is_empty():
			_add_strip(surface, before, section, Vector3(-1.0, 0.5, 0.0))
		before = section
		z -= 40.0
	_ridge_mesh.mesh = surface.commit()


## Joins two sections with flat pieces, each with its own tone.
func _add_strip(surface: SurfaceTool, a: PackedVector3Array, b: PackedVector3Array, visible_from: Vector3) -> void:
	for i in a.size() - 1:
		for corners: Array in [[a[i], a[i + 1], b[i + 1]], [a[i], b[i + 1], b[i]]]:
			var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
			if normal.dot(visible_from) < 0.0:
				normal = -normal
				corners.reverse()
			var middle: Vector3 = (corners[0] + corners[1] + corners[2]) / 3.0
			# Layers of rock, one on top of the other.
			var tone := 0.5 + 0.5 * _noise.get_noise_2d(middle.y * 6.0, (middle.x + middle.z) * 0.3)
			surface.set_color(dark_rock_color.lerp(rock_color, clampf(tone * 1.3, 0.0, 1.0)))
			surface.set_normal(normal)
			for corner: Vector3 in corners:
				surface.add_vertex(corner)


## In the gallery there is a wall on both sides, so nobody falls through the steel.
func _build_scenery(centers: PackedVector3Array, rights: PackedVector3Array) -> void:
	var half_width := road_width * 0.5
	_scenery.place(centers, rights, half_width, half_width + shoulder_width, _first_distance, _spacing, _ramps.get_children())
	var gallery := _scenery.get_gallery_sections(_first_distance, _spacing, centers.size())
	_add_wall_blocks(_rock, centers.slice(gallery.x, gallery.y + 1), rights.slice(gallery.x, gallery.y + 1), 1.0, WALL_HEIGHT, shoulder_width)


## Down in the valley, where the road points at its end.
func _place_city(centers: PackedVector3Array) -> void:
	var end := centers[centers.size() - 1]
	var direction := ((end - centers[centers.size() - 2]) * Vector3(1.0, 0.0, 1.0)).normalized()
	_city.position = end + direction * city_distance
	_city.position.y = valley_height
	_city.basis = Basis.looking_at(direction)
	var from_start := ((_city.position - centers[0]) * Vector3(1.0, 0.0, 1.0)).normalized()
	(_environment.environment.sky.sky_material as ShaderMaterial).set_shader_parameter("city_direction", from_start)


## They show where the road ends. Cars go through them.
func _place_posts(centers: PackedVector3Array, rights: PackedVector3Array) -> void:
	var sections := range(0, centers.size(), POST_SPACING)
	_posts.multimesh.instance_count = sections.size()
	for i in sections.size():
		var section: int = sections[i]
		var place := centers[section] + rights[section] * (road_width * 0.5 + shoulder_width * 0.6)
		_posts.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, place + Vector3.UP * 0.5))
