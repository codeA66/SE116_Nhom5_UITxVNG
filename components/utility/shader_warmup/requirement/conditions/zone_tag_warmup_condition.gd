class_name ZoneTagWarmupCondition
extends ShaderWarmupCondition
## Bỏ qua khi khu đang nạp liệt tag trong ShaderWarmupData.excluded_tags (vd. Hub không có quái thì bỏ &"enemy_combat").

## Hình ảnh chỉ có khi đánh trúng quái / quái chết (tia trúng, máu, nổ chết)
const ENEMY_COMBAT := &"enemy_combat"

@export var tag: StringName


func is_met(data: ShaderWarmupData) -> bool:
	return data == null or not data.excluded_tags.has(tag)
