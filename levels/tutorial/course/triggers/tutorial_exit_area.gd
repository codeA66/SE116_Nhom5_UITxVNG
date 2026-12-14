class_name TutorialExitArea
extends CourseTriggerArea
## Cuối khu tutorial: bước vào cổng là học xong (tặng vũ khí, lưu, sang Hub).
## Có hình cổng thì khoá điều khiển, diễn cảnh chui vào rồi mới sang Hub, để không có cảnh nhảy khu đột ngột.

## Hình cổng (vết nứt, cổng xoáy...); để trống thì sang Hub ngay
@export var visual: PortalVisual


func _on_player_entered(player: Player) -> void:
	if visual == null:
		TutorialExit.finish(false)
		return
	player.set_controls_enabled(false)
	visual.play_entry()
	await visual.entry_finished
	TutorialExit.finish(false)
