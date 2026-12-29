class_name ShardEcho
extends Node3D
## Nhặt một mảnh đúc thì quá khứ của căn phòng hiện lên vài giây ngay quanh người chơi rồi tan. Không giữ điều khiển, không
## chặn đường, không có gì để bấm: muốn đi tiếp thì cứ đi.
## Ba mảnh nhặt theo thứ tự nào cũng được nên mỗi bóng phải tự kể trọn một ý. Bóng mới = script kế thừa lớp này + một scene.
## Mỗi bóng chỉ hiện một lần kể cả khi chết phải nhặt lại mảnh. Hiệu năng: nghe signal, ẩn khi chưa tới lượt, diễn xong thì gỡ.

signal finished

## Cờ của mảnh đúc
@export var shard_flag: StringName
## Cờ "đã thấy bóng này", giữ lại cả khi chết
@export var seen_flag: StringName
@export_range(0.0, 5.0, 0.05, "suffix:s") var delay: float = 0.35


func _ready() -> void:
	hide()
	# Mảnh đã nhặt từ lần chơi trước thì khoảnh khắc đã qua, không diễn bù lúc vừa vào khu
	if GameState.has_flag(seen_flag) or GameState.has_flag(shard_flag):
		queue_free()
		return
	GameState.progress_changed.connect(_on_progress_changed)


func _on_progress_changed() -> void:
	if not GameState.has_flag(shard_flag):
		return
	GameState.progress_changed.disconnect(_on_progress_changed)
	# Ghi cờ cũng phát progress_changed: đợi hết lượt phát này đã
	_start.call_deferred()


func _start() -> void:
	GameState.set_flag_permanent(seen_flag)
	await _pause(delay)
	show()
	await _play()
	finished.emit()
	queue_free()


## Lớp con diễn ở đây, trả về khi mọi bóng đã tan
func _play() -> void:
	pass


## Chờ bằng tween của chính node: phòng bị gỡ giữa chừng thì khỏi chạy tiếp
func _pause(time: float) -> void:
	await create_tween().tween_interval(maxf(time, 0.01)).finished
