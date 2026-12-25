class_name CoopStage
extends Node3D
## Một màn chơi chung. Phần online chỉ biết lớp này, nên màn kiểu mới không phải sửa phòng chờ hay đường truyền.

@warning_ignore("unused_signal")
signal finished

## Mỗi chỗ trong phòng một con, theo đúng thứ tự
@export var foxes: Array[TwoFox] = []

## Tắt ở máy của người vào phòng: mọi mốc của màn chờ lệnh của chủ phòng
var decides_progress: bool = true


## Phòng chờ dừng màn lại cho tới khi mọi người sẵn sàng
func set_running(on: bool) -> void:
	set_process(on)
	get_hud().visible = on


## Có người giữ con cáo này không. Màn nhận số người thay đổi thì ghi đè
func set_fox_present(_index: int, _on: bool) -> void:
	pass


func get_hud() -> CanvasLayer:
	return null


func is_finished() -> bool:
	return false


## Đang ở đâu, hiện trong phòng chờ
func get_place_text() -> String:
	return ""
