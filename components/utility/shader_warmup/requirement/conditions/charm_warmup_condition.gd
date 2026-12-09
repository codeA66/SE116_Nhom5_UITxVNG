class_name CharmWarmupCondition
extends ShaderWarmupCondition
## Chỉ biên dịch khi người chơi đã sở hữu bùa charm_id (đeo hay chưa đều tính: đổi bùa ở trạm không qua màn tải).

@export var charm_id: StringName


func is_met(_data: ShaderWarmupData) -> bool:
	return GameState.owns_charm(charm_id)
