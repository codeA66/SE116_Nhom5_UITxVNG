extends KeyPickup
## Chuông xuất hiện khi thắng trận, kể cả khi quay lại nhặt sau.

@export var encounter: Encounter

func _ready() -> void:
	super()
	if Engine.is_editor_hint() or is_queued_for_deletion():
		return
	visible = GameState.has_flag(encounter.persistent_id)
	_interactable.enabled = visible
	encounter.cleared.connect(_reveal, CONNECT_ONE_SHOT)


func _reveal() -> void:
	show()
	_interactable.enabled = true
