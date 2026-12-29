class_name ApronRow
extends MultiMeshInstance3D
## Một dãy tạp dề treo trên tường: đồ của những người đi làm rồi không về. Dãy chạy theo trục X của node, mặt trước là +Z.
## Hiệu năng: cả dãy một lượt vẽ, đung đưa bằng shader; tween chỉ chạy một lúc sau mỗi nhịp búa.

const KICK: StringName = &"kick"

@export var apron: Mesh
@export_range(1, 40) var count: int = 3
@export_range(0.2, 6.0, 0.05, "suffix:m") var spacing: float = 1.5
## Bỏ chỗ này trong dãy (đuốc, cửa): số thứ tự tính từ 0
@export var skipped: PackedInt32Array = []
@export_range(0.05, 5.0, 0.05, "suffix:s") var settle_time: float = 2.6
@export_group("Lệch cho tự nhiên")
@export_range(0.0, 0.5, 0.01, "suffix:m") var drop: float = 0.12
@export_range(0.0, 0.3, 0.01) var size_jitter: float = 0.1

var _tween: Tween


func _ready() -> void:
	var places: Array[Transform3D] = []
	for i: int in count:
		if skipped.has(i):
			continue
		# Lệch cố định theo số thứ tự: lần nào vào phòng dãy tạp dề cũng y như cũ
		var wobble: float = fposmod(sin(float(i) * 12.99 + position.x + position.z) * 437.58, 1.0) - 0.5
		var at: Vector3 = Vector3((float(i) - float(count - 1) * 0.5) * spacing + wobble * 0.2, wobble * 2.0 * drop, 0.0)
		places.append(Transform3D(Basis.from_scale(Vector3.ONE * (1.0 + wobble * 2.0 * size_jitter)), at))
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	row.mesh = apron
	row.instance_count = places.size()
	for i: int in places.size():
		row.set_instance_transform(i, places[i])
	multimesh = row


func sway(strength: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_kick, strength, 0.0, settle_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_kick(value: float) -> void:
	set_instance_shader_parameter(KICK, value)
