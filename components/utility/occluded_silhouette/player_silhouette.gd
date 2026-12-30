class_name PlayerSilhouette
extends OccludedSilhouette
## Bóng xuyên tường của player: hiện mọi lúc bị che, trừ khi đã chết (cảnh chết tự lo phần hình).

@export var health: HealthComponent


func _ready() -> void:
	# Cảnh nhận kỹ năng dừng cả game rồi thay vật liệu của Foxy: vẫn phải chạy để kịp tắt bóng
	process_mode = Node.PROCESS_MODE_ALWAYS
	super()


func _is_wanted() -> bool:
	return health == null or not health.is_dead()
