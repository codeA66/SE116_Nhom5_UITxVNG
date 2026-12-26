class_name FoxUpgrades
extends Node
## Những nâng cấp một con cáo đang có và phần trạng thái chúng cần. Không biết nâng cấp nào làm gì.

signal changed

@export var fox: ArenaFox
## Lăn xong mà chém trong khoảng này vẫn tính là chém ngay sau khi lăn (s)
@export_range(0.0, 2.0, 0.05, "suffix:s") var after_roll_window: float = 0.35

var list: Array[ArenaUpgrade] = []
## Tốc độ cứu bạn, và số máu bạn được thêm lúc dậy
var revive_speed: float = 1.0
var revive_health_bonus: int = 0
## Nhát đang chém đi liền sau một cú lăn
var is_after_roll: bool = false

var _roll_ended_at: int = -100000


func _ready() -> void:
	# Cáo gọi _ready sau các node con
	await fox.ready
	fox.hitbox.damage_prepared.connect(_on_damage_prepared)
	fox.state_machine.state_changed.connect(_on_state_changed)


func add(upgrade: ArenaUpgrade) -> void:
	list.append(upgrade)
	upgrade.on_added(fox)
	changed.emit()


func has(upgrade: ArenaUpgrade) -> bool:
	return upgrade in list


func notify_wave_cleared() -> void:
	for upgrade: ArenaUpgrade in list:
		upgrade.on_wave_cleared(fox)


func _on_damage_prepared(_target: HurtboxComponent, info: DamageInfo) -> void:
	var bonus := 0.0
	for upgrade: ArenaUpgrade in list:
		bonus += upgrade.get_damage_bonus(fox, info)
		info.knockback *= upgrade.get_knockback_scale(fox, info)
	info.amount = maxi(roundi(info.amount * (1.0 + bonus)), 0)


func _on_state_changed(from: StringName, to: StringName) -> void:
	if from == &"Roll":
		_roll_ended_at = Time.get_ticks_msec()
	if to == &"Strike":
		is_after_roll = from != &"Strike" and Time.get_ticks_msec() - _roll_ended_at <= after_roll_window * 1000.0
