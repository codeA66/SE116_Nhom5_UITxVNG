class_name ElementWarmupCondition
extends ShaderWarmupCondition
## Chỉ biên dịch khi người chơi dùng được nguyên tố element_id: đã có kỹ năng gốc, hoặc có vũ khí mang sẵn nguyên tố đó.

@export var element_id: StringName


func is_met(_data: ShaderWarmupData) -> bool:
	return GameState.has_element_access(element_id)
