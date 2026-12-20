class_name CharmStationArea
extends Area3D
## Vùng đổi bùa quanh miếu Bãi Tập: miếu ở đây không phải Checkpoint thật (không đặt checkpoint) nên tự báo
## GameState vào / ra khu đổi bùa, để chọn "Mang bùa" ở Thỏ Ngọc thì đeo được.
## Hiệu năng: chỉ nghe body_entered / body_exited.

var _player_inside: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _exit_tree() -> void:
	# Rời khu khi đang đứng trong vùng: trả lại bộ đếm, không để trang Bùa đổi được ở khu sau
	_leave()


func _on_body_entered(body: Node3D) -> void:
	if body is Player and not _player_inside:
		_player_inside = true
		GameState.enter_charm_station()


func _on_body_exited(body: Node3D) -> void:
	if body is Player:
		_leave()


func _leave() -> void:
	if _player_inside:
		_player_inside = false
		GameState.exit_charm_station()
