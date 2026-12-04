class_name HitFlashComponent
extends Node
## Phủ một lớp màu lên model ngay lúc bị đánh, để đọc được "vừa trúng đòn" trước khi nhấp nháy bất tử.
## Nghe hurtbox.hurt nên không chạy mỗi frame. Dùng material_overlay: không đụng material gốc của model.
## Gắn cho entity nào cũng được, chỉ cần trỏ hurtbox và gốc phần hình.

@export var hurtbox: HurtboxComponent
## Gốc phần hình; mọi GeometryInstance3D bên dưới (kể cả kiếm gắn trong rig) được phủ màu
@export var model: Node3D
## Alpha = độ đậm lớp phủ
@export var flash_color: Color = Color(1.0, 0.52, 0.14, 0.75)
@export var flash_time: float = 0.1

var _material: StandardMaterial3D
var _meshes: Array[GeometryInstance3D] = []
var _tween: Tween


func _ready() -> void:
	if hurtbox == null or model == null:
		push_error("%s cần hurtbox và model" % get_path())
		return
	# Một material dùng chung cho mọi mesh, tạo một lần
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = flash_color
	hurtbox.hurt.connect(_on_hurt)
	# Material tạo lúc chạy, không gắn vào mesh nào tới lần bị đánh đầu tiên: phải tự khai cho ShaderWarmup biên dịch
	# sẵn lúc vào khu, không thì trên web lần đầu bị đánh sẽ đứng hình vì biên dịch shader giữa trận
	add_to_group(ShaderWarmup.SOURCE_GROUP)


func _exit_tree() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()


## ShaderWarmup gọi lúc vào khu (group SOURCE_GROUP)
func get_shader_warmup_sources() -> Array:
	return [_material] if _material != null else []


func flash() -> void:
	if _material == null:
		return
	# Gom mesh lúc loé lần đầu (model đã dựng xong), không quét cây node mỗi lần bị đánh
	if _meshes.is_empty():
		for node: Node in model.find_children("*", "GeometryInstance3D", true, false):
			_meshes.append(node as GeometryInstance3D)
	_material.albedo_color = flash_color
	_set_overlay(_material)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(maxf(flash_time, 0.001))
	_tween.tween_callback(_set_overlay.bind(null))


## Đòn kết liễu để hiệu ứng chết (nháy đỏ) dùng lớp phủ, không loé chồng lên
func _on_hurt(_info: DamageInfo, _damage_taken: int) -> void:
	if hurtbox.health != null and hurtbox.health.is_dead():
		return
	flash()


func _set_overlay(material: Material) -> void:
	for mesh: GeometryInstance3D in _meshes:
		if is_instance_valid(mesh):
			mesh.material_overlay = material
