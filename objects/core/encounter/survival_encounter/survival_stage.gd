class_name SurvivalStage
extends Resource
## Một giai đoạn của trận sinh tồn: từ giây start_time trở đi, quái mới được chọn ngẫu nhiên trong enemies.
## Thêm giai đoạn / đổi quái chỉ cần thêm Resource trong Inspector, không sửa code.

## Giây (tính từ lúc trận bắt đầu) giai đoạn này có hiệu lực
@export_range(0.0, 600.0, 0.5) var start_time: float = 0.0
## Các loại quái có thể ra trong giai đoạn này (lặp một scene nhiều lần để nó ra nhiều hơn)
@export var enemies: Array[PackedScene] = []
