class_name SnowStoat
extends AvalancheYeti
## Chồn tuyết kiếm sĩ: lấy đà, lướt tới chém; chém hụt thì vung thêm một lưỡi sóng bay vòng cung tới chỗ player.
## Dùng lại phần dựng clip / locomotion của yeti (cùng kiểu rig empty xuất từ Blender).
## Đòn nối (follow_up) chỉ ra sau cú lướt hụt, không bao giờ được chọn độc lập.

var _follow_ups: Array[EnemySkillData] = []


func _ready() -> void:
	for skill: EnemySkillData in (data as WildEnemyData).skills:
		var dash: DashSlashSkillData = skill as DashSlashSkillData
		if dash != null and dash.follow_up != null:
			_follow_ups.append(dash.follow_up)
	super()
	_mark_attack_clips()


func skill_ready(skill: EnemySkillData) -> bool:
	if skill in _follow_ups:
		return false
	return super(skill)


## Thân nhẹ: bị đẩy lùi như quái thường (yeti thì kháng)
func resists_knockback() -> bool:
	return false


## glTF không mang marker của Blender: gắn marker từ dữ liệu đòn để xem trong editor và để clip / state dùng chung mốc
func _mark_attack_clips() -> void:
	for skill: EnemySkillData in wildlife.skills:
		var dash: DashSlashSkillData = skill as DashSlashSkillData
		if dash == null or not _anim.has_animation(dash.animation):
			continue
		var clip: Animation = _anim.get_animation(dash.animation)
		var marks: Dictionary[StringName, float] = {
			&"DashStart": dash.windup_end, &"HitStart": dash.active_start,
			&"HitEnd": dash.active_end, &"RecoveryEnd": dash.duration,
		}
		for mark: StringName in marks:
			if clip.has_marker(mark):
				clip.remove_marker(mark)
			clip.add_marker(mark, marks[mark])
