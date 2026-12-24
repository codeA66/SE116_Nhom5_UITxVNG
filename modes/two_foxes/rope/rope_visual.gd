class_name RopeVisual
extends MeshInstance3D
## Vẽ dây thành một ống mảnh: chùng thì võng xuống, căng thì thẳng và đổi màu. Dùng ImmediateMesh vì
## hình đổi mỗi khung; chỉ khoảng 200 tam giác, không tạo node hay vật liệu mới.

const SIDES := 5

@export var link: RopeLink
@export var segments: int = 20
@export var radius: float = 0.1
## Dây chùng hẳn thì võng tối đa bấy nhiêu mét
@export var max_sag: float = 0.62
@export var slack_color: Color = Color(0.46, 0.36, 0.2)
@export var taut_color: Color = Color(0.62, 0.14, 0.05)

var _mesh: ImmediateMesh = ImmediateMesh.new()
var _points: PackedVector3Array = []
var _material: StandardMaterial3D


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mesh = _mesh
	_points.resize(segments + 1)
	_material = StandardMaterial3D.new()
	_material.roughness = 0.9
	# Hộp bao tự đặt: ImmediateMesh đổi mỗi khung, để engine tự tính sẽ chậm một khung và chớp ở rìa màn hình
	custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(1000, 100, 1000))


func _process(_delta: float) -> void:
	var path := link.get_path_points()
	_sample(path)
	var strain := clampf((link.tension - 0.85) / 0.3, 0.0, 1.0)
	_material.albedo_color = slack_color.lerp(taut_color, strain)
	_draw_tube()


## Rải đều các đốt theo chiều dài đường đi, rồi võng xuống ở giữa mỗi khúc
func _sample(path: PackedVector3Array) -> void:
	var total := 0.0
	for i in path.size() - 1:
		total += path[i].distance_to(path[i + 1])
	var slack := clampf(1.0 - link.tension, 0.0, 1.0)
	var corner := 0
	var walked := 0.0
	for i in segments + 1:
		var wanted := total * i / segments
		var span := path[corner].distance_to(path[corner + 1])
		while corner < path.size() - 2 and wanted > walked + span:
			walked += span
			corner += 1
			span = path[corner].distance_to(path[corner + 1])
		var t := clampf((wanted - walked) / maxf(span, 0.001), 0.0, 1.0)
		var point := path[corner].lerp(path[corner + 1], t)
		point.y -= sin(t * PI) * max_sag * slack
		_points[i] = point


func _draw_tube() -> void:
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _material)
	for i in segments:
		var a := _points[i]
		var b := _points[i + 1]
		var axis := (b - a).normalized()
		var side := axis.cross(Vector3.UP)
		side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
		var up := side.cross(axis)
		for s in SIDES:
			var n0 := side * cos(TAU * s / SIDES) + up * sin(TAU * s / SIDES)
			var n1 := side * cos(TAU * (s + 1) / SIDES) + up * sin(TAU * (s + 1) / SIDES)
			_vertex(a, n0)
			_vertex(b, n1)
			_vertex(b, n0)
			_vertex(a, n0)
			_vertex(a, n1)
			_vertex(b, n1)
	_mesh.surface_end()


func _vertex(center: Vector3, normal: Vector3) -> void:
	_mesh.surface_set_normal(normal)
	_mesh.surface_add_vertex(center + normal * radius)
