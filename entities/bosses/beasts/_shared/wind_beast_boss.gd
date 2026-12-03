class_name WindBeastBoss
extends PreviewFireBoss
## Lớp cơ sở dùng chung cho các Mini-Boss thú nguyên tố Gió (Phong Tê Cổ Đại, Vân Hùng Linh Thủ...):
## - Giao diện chuẩn cho phòng test AnimationLab (Menu I & O) để thêm boss mới không cần sửa AnimationLab
## - Chọn chiêu công bằng cho đầu game (tránh lặp đòn liên tiếp, cường hóa nhẹ dưới ngưỡng máu)
## - Quản lý chung WindBeastFx và căn chỉnh yaw thân/hurtbox đồng bộ với model

signal preview_finished

var beast_data: WindBeastData
var fx: WindBeastFx
var last_skill_id: StringName = &""
var _preview_active: bool = false
var _preview_saved_ai_target: Node3D

@onready var _body_collision: CollisionShape3D = $CollisionShape3D
@onready var _hurt_collision: CollisionShape3D = $HurtboxComponent/CollisionShape3D


func _ready() -> void:
	if data != null:
		data = data.duplicate(true)
	beast_data = data as WindBeastData
	super()
	fx = WindBeastFx.new()
	fx.name = &"WindBeastFx"
	add_child(fx)
	fx.setup(self)
	died.connect(_on_wind_beast_died)


func is_enraged() -> bool:
	if beast_data == null or beast_data.enrage_hp_ratio <= 0.0 or health == null:
		return false
	return float(health.current_health) <= float(health.max_health) * beast_data.enrage_hp_ratio


func pace_scale() -> float:
	if is_enraged() and beast_data != null:
		return beast_data.enrage_pace_scale
	return 1.0


func face_direction(direction: Vector3, delta: float) -> void:
	super(direction, delta)
	_sync_collider_yaw()


func face_instantly(direction: Vector3) -> void:
	super(direction)
	_sync_collider_yaw()


func forward_flat() -> Vector3:
	return Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y)).normalized()


func choose_skill() -> EnemySkillData:
	# Ưu tiên chọn chiêu hợp tầm chưa vừa dùng ngay trước đó để nhịp đánh đa dạng và dễ đọc.
	var candidates: Array[EnemySkillData] = []
	var fallback: EnemySkillData = null
	for entry: EnemySkillData in wildlife.skills:
		if not skill_ready(entry):
			continue
		if entry.skill_id == last_skill_id:
			fallback = entry
		else:
			candidates.append(entry)
	if not candidates.is_empty():
		return candidates[_rng.randi_range(0, candidates.size() - 1)]
	return fallback


func start_skill_cooldown(skill: EnemySkillData) -> void:
	super(skill)
	if is_enraged() and beast_data != null:
		_cooldowns[skill.skill_id] = _cooldowns.get(skill.skill_id, 0.0) * beast_data.enrage_cooldown_scale


func complete_skill(skill: EnemySkillData, completed: bool, cooldown_started: bool = false) -> void:
	if completed and skill != null:
		last_skill_id = skill.skill_id
	if _preview_active:
		_preview_active = false
		pending_skill = null
		target = _preview_saved_ai_target
		_preview_saved_ai_target = null
		set_physics_process(false)
		state_machine.transition_to(&"Idle")
		preview_finished.emit()
		return
	super(skill, completed, cooldown_started)
	if beast_data != null and beast_data.post_skill_pause > 0.0:
		_attack_cooldown_left = maxf(_attack_cooldown_left, beast_data.post_skill_pause / pace_scale())


## Trả về danh sách chiêu hiển thị trong dropdown "Chiêu thức" của Menu O.
func get_lab_moves() -> Array[Dictionary]:
	var moves: Array[Dictionary] = []
	for entry: EnemySkillData in wildlife.skills:
		var wind_skill := entry as WindBeastSkill
		var label := wind_skill.title if wind_skill != null and not wind_skill.title.is_empty() else String(entry.skill_id)
		moves.append({&"id": entry.skill_id, &"title": label})
	return moves


func is_previewing_move() -> bool:
	return _preview_active


func play_lab_move(move_id: StringName, viewer: Node3D) -> bool:
	var skill := find_skill(move_id)
	if skill == null:
		return false
	stop_lab_move()
	_preview_active = true
	_preview_saved_ai_target = target
	target = viewer
	if is_instance_valid(viewer):
		var toward := (viewer.global_position - global_position).slide(Vector3.UP)
		if toward.length_squared() > 0.001:
			face_instantly(toward.normalized())
	set_physics_process(true)
	begin_skill(skill)
	return true


func stop_lab_move() -> void:
	if fx != null:
		fx.clear_all()
	if hitbox != null and hitbox.is_active():
		hitbox.cancel()
	if _preview_active:
		_preview_active = false
		pending_skill = null
		target = _preview_saved_ai_target
		_preview_saved_ai_target = null
		set_physics_process(false)
		state_machine.transition_to(&"Idle")
	_on_reset_visuals()


func reset_combat() -> void:
	stop_lab_move()
	velocity = Vector3.ZERO
	last_skill_id = &""
	for entry: EnemySkillData in wildlife.skills:
		_cooldowns[entry.skill_id] = 0.0
	_attack_cooldown_left = 0.0
	_on_reset_visuals()


func find_skill(skill_id: StringName) -> WindBeastSkill:
	for entry: EnemySkillData in wildlife.skills:
		if entry.skill_id == skill_id:
			return entry as WindBeastSkill
	return null


func _on_reset_visuals() -> void:
	pass


## Cho phép Menu I hiển thị đúng shader/vật liệu (lông mây Gấu, da đa giác Tê Giác) ngay trên ảnh thumbnail.
func apply_preview_materials(_visual_root: Node3D) -> void:
	pass


func _sync_collider_yaw() -> void:
	if _body_collision != null:
		_body_collision.rotation.y = model.rotation.y
	if _hurt_collision != null:
		_hurt_collision.rotation.y = model.rotation.y


func _on_wind_beast_died(_enemy: Enemy) -> void:
	if fx != null:
		fx.clear_all()
	_on_reset_visuals()
