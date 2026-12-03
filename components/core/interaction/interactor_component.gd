class_name InteractorComponent
extends Area3D
## Gắn vào nhân vật. Luôn chọn InteractableComponent gần nhất trong tầm làm mục tiêu hiện tại.

signal focus_changed(target: InteractableComponent)

var current: InteractableComponent
var _current_is_actionable: bool = false


func _ready() -> void:
	monitorable = false


func _physics_process(_delta: float) -> void:
	_update_focus()


## Tương tác với mục tiêu hiện tại. Trả về false nếu không có gì để tương tác
func try_interact() -> bool:
	if not is_instance_valid(current) or not current.can_interact(owner as Node3D):
		return false
	current.interact(owner as Node3D)
	return true


## Chọn lại mục tiêu ngay (vật vừa tắt tương tác lúc thế giới đang dừng: _physics_process không chạy để tự cập nhật)
func refresh_focus() -> void:
	_update_focus()


func _update_focus() -> void:
	var nearest: InteractableComponent = null
	var nearest_is_actionable := false
	var best_distance := INF
	for area in get_overlapping_areas():
		var interactable := area as InteractableComponent
		if interactable == null or not interactable.enabled:
			continue
		var actionable := interactable.can_interact(owner as Node3D)
		if not actionable and (interactable.unavailable_prompt_text.is_empty() or nearest_is_actionable):
			continue
		var distance := global_position.distance_squared_to(interactable.global_position)
		if nearest == null or (actionable and not nearest_is_actionable) \
				or interactable.interaction_priority > nearest.interaction_priority \
				or (interactable.interaction_priority == nearest.interaction_priority and distance < best_distance):
			best_distance = distance
			nearest = interactable
			nearest_is_actionable = actionable

	# Mục tiêu cũ có thể đã bị xóa (ví dụ vật phẩm vừa được nhặt)
	if not is_instance_valid(current):
		current = null
	if nearest == current and nearest_is_actionable == _current_is_actionable:
		return
	current = nearest
	_current_is_actionable = nearest_is_actionable
	focus_changed.emit(current)
