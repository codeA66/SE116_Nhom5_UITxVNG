class_name ShaderWarmupCondition
extends Resource
## Điều kiện để một nhóm hình ảnh được biên dịch shader lúc vào khu (gắn trong ShaderWarmupRequirement).
## Thêm loại điều kiện mới = thêm script kế thừa, không sửa ShaderWarmup.


## data: thông số warmup của khu đang nạp (điều kiện theo khu đọc excluded_tags từ đây)
func is_met(_data: ShaderWarmupData) -> bool:
	return true
