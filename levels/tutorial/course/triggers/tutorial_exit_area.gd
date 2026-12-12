class_name TutorialExitArea
extends CourseTriggerArea
## Cuối khu tutorial: bước vào là học xong (tặng vũ khí, lưu, sang Hub).


func _on_player_entered(_player: Player) -> void:
	TutorialExit.finish(false)
