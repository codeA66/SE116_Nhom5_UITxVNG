class_name CourseShrine
extends CourseTriggerArea
## Miếu của chặng cuối khu tutorial: chạm vào thì hồi đầy máu, giải thích checkpoint, thành nơi hồi sinh và
## tắt sàn máu (từ đây ngã là hồi sinh ở miếu). Không đặt checkpoint thật để chết ở Hub không quay về đây.

const TUT_CHECKPOINT: StringName = &"checkpoint"

@export var course: TutorialCourse
@export var respawn_point: Marker3D
## Hình miếu (WindShrineVisual hoặc ShrineVisual)
@export var visual: Node3D


func _on_player_entered(player: Player) -> void:
	player.health.heal_full()
	GameState.unlock_tutorial(TUT_CHECKPOINT)
	if course:
		course.set_respawn_point(respawn_point)
		course.set_health_floor(false)
	if visual and visual.has_method(&"set_active"):
		visual.call(&"set_active", true)
	if visual and visual.has_method(&"play_revive"):
		visual.call(&"play_revive")
