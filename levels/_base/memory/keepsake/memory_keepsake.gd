class_name MemoryKeepsake
extends Node3D
## Thứ còn lại ở hiện tại sau một ký ức: ẩn cho tới khi xem xong (hoặc bỏ qua) thì hiện ra, vào lại khu vẫn còn.
## Kỷ vật là các node con; pickup (tuỳ chọn) là món quà nằm cạnh, phải để starts_hidden.

@export var portal: MemoryPortal
@export var pickup: CharmPickup
## Đợi mực rách hết rồi mới hiện
@export_range(0.0, 10.0, 0.1, "suffix:s") var reveal_delay: float = 0.6


func _ready() -> void:
	hide()
	if portal == null:
		push_error("%s chưa gán portal" % get_path())
		return
	if not portal.is_node_ready():
		await portal.ready
	if portal.is_finished():
		_reveal()
	else:
		portal.left.connect(_on_left, CONNECT_ONE_SHOT)


func _on_left() -> void:
	var tween: Tween = create_tween()
	tween.tween_interval(maxf(reveal_delay, 0.01))
	tween.tween_callback(_reveal)


func _reveal() -> void:
	show()
	if is_instance_valid(pickup):
		pickup.reveal()
