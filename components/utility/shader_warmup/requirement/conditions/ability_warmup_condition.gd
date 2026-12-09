class_name AbilityWarmupCondition
extends ShaderWarmupCondition
## Chỉ biên dịch khi người chơi đã có kỹ năng ability_id (VFX kỹ năng chưa nhặt không cần dịch sẵn).

@export var ability_id: StringName


func is_met(_data: ShaderWarmupData) -> bool:
	return GameState.has_ability(ability_id)
