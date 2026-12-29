class_name MemoryAnvil
extends Node3D
## Chiếc đe còn nóng ở đỉnh tháp: gõ vào thì ký ức "Đêm gọi voi" mở ra từ chính chiếc đe. Không bắt buộc, không chắn lối tới
## cổng. Xem xong (hoặc bỏ qua) thì đe nguội hẳn.

@export var portal: MemoryPortal
@export var anvil: CallAnvil
## Nghe trọn tiếng gõ rồi mực mới loang
@export_range(0.0, 3.0, 0.05, "suffix:s") var open_delay: float = 0.25


func _ready() -> void:
	if not portal.is_node_ready():
		await portal.ready
	if not portal.can_open():
		return
	anvil.struck.connect(_on_struck)
	anvil.invite(true)


func _on_struck() -> void:
	anvil.ring(CallAnvil.Ring.WORK)
	await create_tween().tween_interval(maxf(open_delay, 0.01)).finished
	var collector: Node = get_tree().get_first_node_in_group(PickupCollector.GROUP)
	var player := collector.owner as Player if collector != null else null
	if player != null and not player.health.is_dead():
		portal.open(player, anvil)
	if portal.can_open():
		anvil.invite(true)
