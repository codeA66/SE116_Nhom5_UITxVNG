class_name DotPath
extends MultiMeshInstance3D
## Hàng chấm trôi dọc một đường cong: chỉ hướng đi mà không cần chữ. Gọi show_path rồi hide_path.

@export var dot_count: int = 18
@export var dot_height: float = 0.35
## Số chấm trôi qua mỗi giây: nhìn chiều trôi là biết chạy hướng nào
@export var flow_speed: float = 3.0

var _flow: float = 0.0
var _samples: PackedVector3Array = []


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_samples.resize(dot_count + 1)
	multimesh.instance_count = dot_count
	hide_path()


func _process(delta: float) -> void:
	_flow = fmod(_flow + flow_speed * delta, 1.0)
	_place_dots()


## points: đường gấp khúc trong toạ độ thế giới, ít nhất hai điểm
func show_path(points: PackedVector3Array) -> void:
	var total := 0.0
	for i in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	var segment := 0
	var walked := 0.0
	var bounds := AABB(points[0], Vector3.ZERO)
	# Rải các mốc cách đều, mỗi khung chỉ còn việc trượt chấm giữa hai mốc
	for i in dot_count + 1:
		var wanted := total * i / dot_count
		var span := points[segment].distance_to(points[segment + 1])
		while segment < points.size() - 2 and wanted > walked + span:
			walked += span
			segment += 1
			span = points[segment].distance_to(points[segment + 1])
		var ratio := clampf((wanted - walked) / maxf(span, 0.001), 0.0, 1.0)
		_samples[i] = points[segment].lerp(points[segment + 1], ratio) + Vector3.UP * dot_height
		bounds = bounds.expand(_samples[i])
	custom_aabb = bounds.grow(1.0)
	_place_dots()
	visible = true
	set_process(true)


func hide_path() -> void:
	visible = false
	set_process(false)


func _place_dots() -> void:
	for i in dot_count:
		var along := i + _flow
		# Nhỏ dần ở hai đầu để chấm không bật ra và biến mất đột ngột
		var size := clampf(minf(along, dot_count - along) * 0.5, 0.05, 1.0)
		var spot := _samples[i].lerp(_samples[i + 1], _flow)
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), spot))
