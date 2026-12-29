class_name CorridorCalls
extends Node
## Hành lang vào đấu trường Voi: mỗi hàng chậu lửa bừng lên kèm một nhát búa gõ gọn, tất cả bốn nhát, đúng như trong ký ức
## "Đêm gọi voi". Người đánh thức con voi lần này là chính người chơi.
## Hiệu năng: chỉ nghe body_entered có sẵn của từng hàng, mỗi hàng một lần.

@export var fight: BossFight
## Vùng thắp từng hàng chậu lửa
@export var rows: Array[Area3D] = []
@export var strike: AudioStreamPlayer
## Càng vào gần càng to
@export var volumes: Vector2 = Vector2(-15.0, -5.0)
@export_range(0.0, 1.0, 0.01) var trauma: float = 0.16


func _ready() -> void:
	if fight.is_defeated:
		return
	for i: int in rows.size():
		rows[i].body_entered.connect(_on_row_entered.bind(i), CONNECT_ONE_SHOT)


func _on_row_entered(_body: Node3D, index: int) -> void:
	strike.volume_db = lerpf(volumes.x, volumes.y, float(index) / maxf(rows.size() - 1, 1.0))
	strike.play()
	ScreenShake.add_trauma(trauma)
