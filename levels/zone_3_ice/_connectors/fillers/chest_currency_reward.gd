class_name ChestCurrencyReward
extends Node
## Gắn làm node con của AbilityChest (treasure_chest.tscn) để rương rơi tiền (như Ngọc Linh Hồn) khi mở.
## Không dùng _process; chỉ nghe signal opened một lần.

@export var currency: CurrencyData = preload("res://resources/player/currency/soul_jade.tres")
@export_range(1, 500) var amount: int = 30
@export var spawn_height: float = 0.5


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.has_signal(&"opened"):
		parent_node.connect(&"opened", _on_chest_opened, CONNECT_ONE_SHOT)


func _on_chest_opened() -> void:
	var collector: PickupCollector = get_tree().get_first_node_in_group(PickupCollector.GROUP) as PickupCollector
	var parent_3d: Node3D = get_parent() as Node3D
	if collector == null or parent_3d == null or currency == null or amount <= 0:
		return
	# Chết thì rương quay về chưa mở nhưng Ngọc Hồn vẫn giữ: mở lại không được cộng thêm
	var chest_id: Variant = get_parent().get(&"persistent_id")
	if chest_id is StringName and not GameState.claim_once(chest_id):
		return
	collector.spawn(parent_3d.global_position + Vector3(0.0, spawn_height, 0.0), currency, amount)
