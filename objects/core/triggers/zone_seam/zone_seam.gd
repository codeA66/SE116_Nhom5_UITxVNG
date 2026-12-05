class_name ZoneSeam
extends Area3D
## Ranh giới giữa hai scene của cùng một map (tier trước / tier sau): player bước vào thì chuyển sang scene kia và
## xuất hiện ở điểm tương ứng. Không có hình, khác Portal (cổng có hiệu ứng bước vào). Đặt ở chỗ camera không thấy
## phòng nào chỉ có ở một phía, để lúc đổi scene hình ảnh không khác. Đi hai chiều = mỗi scene một ZoneSeam trỏ về nhau;
## điểm xuất hiện phải nằm ngoài ZoneSeam của scene đích, không thì vừa tới đã bị đẩy về.
## Chạy theo signal vào vùng, không kiểm tra mỗi frame.

## Scene đích
@export_file("*.tscn") var target_zone: String
## SpawnPoint trong scene đích
@export var target_spawn_id: StringName


func _ready() -> void:
	monitorable = false
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	var player := body as Player
	if player == null or SceneManager.is_busy():
		return
	if not ResourceLoader.exists(target_zone) and not WebPackLoader.is_pending(target_zone):
		push_error("%s: không có scene đích '%s'" % [get_path(), target_zone])
		return
	# Khoá điều khiển suốt lúc màn tối: còn giữ phím thì player đi tiếp trong lúc chờ. Khu mới tạo player mới nên không cần trả
	player.set_controls_enabled(false)
	SceneManager.change_zone(target_zone, target_spawn_id)
