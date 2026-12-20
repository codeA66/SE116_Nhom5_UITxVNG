class_name LootDropComponent
extends Node
## Quái chết thì rơi đồ theo drop_table tại chỗ gục. Nghe health.died (không quét mỗi frame).
## Tìm PickupCollector (gắn trên người chơi) một lần lúc chết; không có người nhặt trong khu thì không rơi gì.

@export var health: HealthComponent
## Thân quái: lấy vị trí chỗ gục
@export var body: Node3D
@export var drop_table: DropTable
## Đặt id thì cả game chỉ rơi một lần (boss): chết rồi đánh lại không rơi nữa. Trống = rơi mỗi lần chết
@export var once_id: StringName

## Tắt thì chết không rơi gì (vd. lồng sinh quái chỉ cho con đầu rơi tiền)
var enabled: bool = true


func _ready() -> void:
	if health == null or body == null:
		push_error("%s cần health và body" % get_path())
		return
	health.died.connect(_on_died)


func _on_died() -> void:
	if drop_table == null or not enabled:
		return
	var collector := get_tree().get_first_node_in_group(PickupCollector.GROUP) as PickupCollector
	if collector == null or not GameState.claim_once(once_id):
		return
	for entry: DropEntry in drop_table.entries:
		if entry and entry.currency and entry.amount > 0:
			collector.spawn(body.global_position, entry.currency, entry.amount)
