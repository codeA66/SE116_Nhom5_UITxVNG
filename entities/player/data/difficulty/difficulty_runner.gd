class_name DifficultyRunner
extends Node
## Gắn luật của độ khó đang chơi. GameState giữ một node này và gọi apply mỗi lần nạp hoặc tạo hồ sơ.

var _active: DifficultyData


## Gỡ luật cũ rồi gắn luật mới, kể cả khi cùng độ khó: việc đang chờ (ghi file...) của hồ sơ trước phải huỷ
func apply(difficulty: DifficultyData) -> void:
	_set_rules_active(false)
	_active = difficulty
	_set_rules_active(true)


func get_active() -> DifficultyData:
	return _active


func _set_rules_active(on: bool) -> void:
	if _active == null:
		return
	for rule: DifficultyRule in _active.rules:
		if rule == null:
			continue
		if on:
			rule.activate(self)
		else:
			rule.deactivate(self)
