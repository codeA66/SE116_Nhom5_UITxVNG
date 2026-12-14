class_name IceUsurper
extends PreviewFireBoss
## Boss đầu Map Băng — Rồng Băng 2 Phase (Krymvar, Băng Giáp Vương -> Cực Quang Thức Tỉnh).
## Kế thừa hệ FSM chuẩn (WildChase / Watch / FireBossMelee) để dùng được ngay trong tier map và tự chuyển Phase 2 ở <= 50% HP.

signal phase_changed(is_phase_two: bool)
signal preview_finished

const MOVE_FORM_P1 := &"ice_usurper_phase1"
const MOVE_FORM_P2 := &"ice_usurper_phase2"

@export_group("Phase 2")
## Ngưỡng phần trăm máu kích hoạt tự động biến hình Cực Quang Thức Tỉnh.
@export_range(0.1, 0.9, 0.05) var phase2_hp_ratio: float = 0.5

var _phase_two_active: bool = false
var _preview_skill_active: bool = false

@onready var vfx: IceUsurperVfx = $IceUsurperVfx
@onready var damage_cracks: BossDamageCracksComponent = get_node_or_null(^"BossDamageCracks") as BossDamageCracksComponent


func _ready() -> void:
	super()
	if vfx != null:
		vfx.setup(_rig)
	if health != null and not health.damaged.is_connected(_on_usurper_damaged):
		health.damaged.connect(_on_usurper_damaged)
	call_deferred(&"_sync_damage_cracks_range", _phase_two_active)
	if not skill_finished.is_connected(_on_usurper_skill_finished):
		skill_finished.connect(_on_usurper_skill_finished)
	if animation_player() != null and not animation_player().animation_finished.is_connected(_on_clip_finished):
		animation_player().animation_finished.connect(_on_clip_finished)


func is_phase_two() -> bool:
	return _phase_two_active


## Chuyển đổi ngoại hình Phase 1 / Phase 2 và đồng bộ khí quyển Đấu Trường Băng nếu có.
func set_phase_two(enabled: bool, sync_arena: bool = true) -> void:
	if _phase_two_active == enabled and vfx != null:
		return
	_phase_two_active = enabled
	if vfx != null:
		vfx.set_phase_two(enabled)
	if sync_arena:
		_sync_arena_ambience(enabled)
	_sync_damage_cracks_range(enabled)
	phase_changed.emit(enabled)


func _sync_damage_cracks_range(phase_two: bool) -> void:
	if damage_cracks == null or health == null:
		return
	var ratio: float = clampf(phase2_hp_ratio, 0.05, 0.95)
	var threshold: int = maxi(1, int(ceil(float(health.max_health) * ratio)))
	if phase_two:
		damage_cracks.set_phase_range(1, maxi(1, health.current_health), 0)
	else:
		damage_cracks.set_phase_range(0, maxi(health.max_health, threshold + 1), threshold)


static func apply_preview_materials(visual_root: Node3D) -> void:
	IceUsurperVfx.apply_preview_materials(visual_root)


func get_lab_moves() -> Array[Dictionary]:
	var moves: Array[Dictionary] = [
		{&"id": MOVE_FORM_P1, &"title": "Form: Phase 1 (Băng Giáp Vương)"},
		{&"id": MOVE_FORM_P2, &"title": "Form: Phase 2 (Cực Quang Thức Tỉnh)"},
	]
	if wildlife != null:
		for skill: EnemySkillData in wildlife.skills:
			moves.append({&"id": skill.skill_id, &"title": "Đòn: " + String(skill.skill_id)})
	return moves


func play_lab_move(move_id: StringName, actor_target: Node3D) -> bool:
	if move_id == MOVE_FORM_P1:
		_preview_skill_active = false
		set_phase_two(false, true)
		play_anim(&"Idle")
		preview_finished.emit()
		return true
	if move_id == MOVE_FORM_P2:
		_preview_skill_active = true
		set_phase_two(true, true)
		if is_instance_valid(actor_target):
			face_instantly((actor_target.global_position - global_position).slide(Vector3.UP).normalized())
		play_action(&"Scream", 1.0, 0.08)
		return true
	if wildlife != null:
		for skill: EnemySkillData in wildlife.skills:
			if skill.skill_id == move_id:
				_preview_skill_active = true
				target = actor_target
				set_physics_process(true)
				begin_skill(skill)
				return true
	return false


func stop_lab_move() -> void:
	_preview_skill_active = false
	target = null
	if hitbox != null and hitbox.is_active():
		hitbox.cancel()
	if state_machine != null and state_machine.current_state != null and state_machine.current_state.name != &"Idle":
		state_machine.transition_to(&"Idle")
	set_physics_process(false)
	play_anim(&"Idle")


func is_previewing_move() -> bool:
	return _preview_skill_active


func _on_usurper_damaged(_amount: int) -> void:
	if _phase_two_active or is_dead() or health == null:
		return
	var threshold: int = maxi(1, int(ceil(float(health.max_health) * phase2_hp_ratio)))
	if health.current_health <= threshold:
		set_phase_two(true, true)


func _on_usurper_skill_finished(_skill: EnemySkillData, _completed: bool) -> void:
	if not _preview_skill_active:
		return
	_preview_skill_active = false
	target = null
	set_physics_process(false)
	preview_finished.emit()


func _on_clip_finished(clip_name: StringName) -> void:
	if _preview_skill_active and clip_name == &"Scream":
		_preview_skill_active = false
		play_anim(&"Idle")
		preview_finished.emit()


func _sync_arena_ambience(p2: bool) -> void:
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(IceSanctuaryAmbience.GROUP_NAME):
		var amb := node as IceSanctuaryAmbience
		if amb == null:
			continue
		if p2:
			amb.play_floor_freeze_wave(global_position, 24.0, 0.8)
			amb.set_frost_tier(1, 1.1)
		else:
			amb.reset_to_calm(0.9)
