class_name DifficultyRule
extends Resource
## Lớp gốc của một luật độ khó (tự lưu, quái mạnh hơn...). DifficultyRunner gọi activate khi hồ sơ có độ khó này
## bắt đầu chơi, deactivate khi đổi sang hồ sơ khác. Luật mới = file mới kế thừa lớp này, gắn vào DifficultyData.rules.
## Luật giữ trạng thái chạy trong chính nó (mỗi lúc chỉ một độ khó chạy), activate phải đặt lại trạng thái từ đầu.


func activate(_runner: DifficultyRunner) -> void:
	pass


## Gỡ mọi kết nối và huỷ việc đang chờ: hồ sơ khác đã nạp, làm tiếp là ghi nhầm hồ sơ
func deactivate(_runner: DifficultyRunner) -> void:
	pass
