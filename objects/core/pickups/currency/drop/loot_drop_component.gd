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
## Bật cho boss nhiều giai đoạn: rơi khi body phát died (chết hẳn), không rơi mỗi lần thanh máu của một giai đoạn cạn
@export var wait_for_body_died: bool = false

## Tắt thì chết không rơi gì (vd. lồng sinh quái chỉ cho con đầu rơi tiền)
var enabled: bool = true

## Mưa tiền dựng sẵn cùng boss: ShaderWarmup quét thấy nên không giật lúc boss chết. Đã nhận thưởng rồi thì không dựng
var _shower: LootShower


func _ready() -> void:
	if health == null or body == null:
		push_error("%s cần health và body" % get_path())
		return
	if drop_table != null and drop_table.shower != null and not GameState.is_claimed(once_id):
		_shower = drop_table.shower.scene.instantiate() as LootShower
		add_child(_shower)
	if wait_for_body_died and body.has_signal(&"died"):
		body.connect(&"died", _on_died.unbind(1))
		return
	health.died.connect(_on_died)


func _on_died() -> void:
	if drop_table == null or not enabled:
		return
	var collector := get_tree().get_first_node_in_group(PickupCollector.GROUP) as PickupCollector
	if collector == null or not GameState.claim_once(once_id):
		return
	for entry: DropEntry in drop_table.entries:
		if entry == null or entry.currency == null or entry.amount <= 0:
			continue
		if drop_table.shower != null:
			collector.play_shower(_take_shower(), drop_table.shower, body, entry.currency, entry.amount)
		else:
			collector.spawn(body.global_position, entry.currency, entry.amount)


## Tách khỏi boss trước khi giao: boss tan xác thì mưa vẫn diễn tiếp
func _take_shower() -> LootShower:
	var shower: LootShower = _shower
	_shower = null
	if shower == null:
		return drop_table.shower.scene.instantiate() as LootShower
	remove_child(shower)
	return shower
