class_name ShaderWarmupRequirement
extends Node
## Gắn điều kiện cho một nhóm hình ảnh: ShaderWarmup chỉ biên dịch targets (cả cây con) và scenes khi mọi điều kiện
## đúng. Chưa đúng lúc vào khu thì ShaderWarmup hoãn lại, điều kiện thành đúng giữa chừng (nhặt kỹ năng, nhận bùa)
## thì biên dịch ngầm lúc đó. Không cần sửa node đích: nhiều nhóm đặt chung dưới một node gom.

const GROUP := &"shader_warmup_requirement"

## Node đích (bỏ qua cả cây con khi điều kiện sai). Để trống = node cha
@export var targets: Array[Node] = []
## Scene chỉ tạo lúc chạy (hiệu ứng của bùa...) cần dịch sẵn khi điều kiện đúng
@export var scenes: Array[PackedScene] = []
## Tất cả phải đúng. Để trống = luôn đúng
@export var conditions: Array[ShaderWarmupCondition] = []


func _enter_tree() -> void:
	add_to_group(GROUP)


func is_met(data: ShaderWarmupData) -> bool:
	for condition in conditions:
		if condition and not condition.is_met(data):
			return false
	return true


func get_targets() -> Array[Node]:
	if targets.is_empty():
		var parent := get_parent()
		return [parent] if parent else []
	var valid: Array[Node] = []
	for target in targets:
		if is_instance_valid(target):
			valid.append(target)
	return valid
