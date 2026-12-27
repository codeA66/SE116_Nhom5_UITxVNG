class_name ScytheRush
extends MeshInstance3D
## Vệt gió nối từ điểm bắt đầu lướt tới chỗ quái đang đứng, dừng lướt thì tan dần từ đuôi.
## Mesh là tấm phẳng 1 x 1 m dùng chung, chỉ kéo dài bằng scale nên không dựng lại hình lúc chạy.

@export var width: float = 1.3
@export var height: float = 0.45
@export_range(0.01, 1.0) var fade_time: float = 0.22

## Ngắn hơn chừng này thì chưa vẽ (m): tấm ngắn hơn bề ngang làm các sợi gió trông thành sọc ngang
const MIN_LENGTH := 0.9

var _origin: Vector3
var _source: Node3D
var _age: float = -1.0

@onready var _material: ShaderMaterial = material_override as ShaderMaterial


func _ready() -> void:
	top_level = true
	stop()


func begin(source: Node3D) -> void:
	_source = source
	_origin = source.global_position
	_age = -1.0
	_material.set_shader_parameter(&"fade", 0.0)
	set_process(true)


## Hết lướt: ngừng bám theo quái và bắt đầu tan
func release() -> void:
	if is_processing() and _age < 0.0:
		_stretch()
		_age = 0.0


func stop() -> void:
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	if _age < 0.0:
		_stretch()
		return
	_age += delta
	_material.set_shader_parameter(&"fade", minf(_age / fade_time, 1.0))
	if _age >= fade_time:
		stop()


func _stretch() -> void:
	# Quái được nội suy giữa hai nhịp vật lý: lấy đúng chỗ đang vẽ để đầu vệt không giật khỏi thân
	var at := _source.get_global_transform_interpolated().origin
	var back := _origin - at
	var length := back.length()
	visible = length > MIN_LENGTH
	if not visible:
		return
	# Trục Z của tấm chỉ về điểm xuất phát (kể cả khi lướt trên dốc)
	var side := Vector3.UP.cross(back / length).normalized()
	if side.is_zero_approx():
		visible = false
		return
	var up := (back / length).cross(side)
	global_transform = Transform3D(Basis(side * width, up, back), at + back * 0.5 + Vector3.UP * height)
