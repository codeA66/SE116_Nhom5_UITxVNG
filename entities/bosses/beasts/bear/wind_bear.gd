class_name WindBear
extends WindBeastBoss
## Tier 2 Mini-Boss Map Gió — VÂN HÙNG LINH THỦ (Kazekuma).
## Phong cách Thần Thú Đạo Phong / Đền Mây (0% giáp sắt): mở màn ngồi thiền thức tỉnh,
## chưởng gió móng vuốt, gầm bão trống gió Fujin đồng tâm, nhảy giáng mây tỏa lưỡi gió.

const MOVE_WAKE_INTRO := &"wake_intro"
const MOVE_STUN_PREVIEW := &"stun_preview"

var pending_stun_duration: float = 2.0

@onready var vfx: WindBearVfx = $WindBearVfx


func _ready() -> void:
	super()
	for clip: StringName in [&"Bear_Idle", &"Bear_IdleCombat", &"Bear_WalkForward", &"Bear_RunForward",
			&"Bear_Sit", &"Bear_Sleep", &"Bear_StunnedLoop"]:
		if _anim.has_animation(clip):
			_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	for clip: StringName in [&"Bear_Attack1", &"Bear_Attack2", &"Bear_Attack3", &"Bear_Attack5",
			&"Bear_Buff", &"Bear_Jump", &"Bear_Jump_Notransform", &"Bear_GetHitFromFront", &"Bear_Death"]:
		if _anim.has_animation(clip):
			_anim.get_animation(clip).loop_mode = Animation.LOOP_NONE
	vfx.setup(_rig, model)


func get_lab_moves() -> Array[Dictionary]:
	var moves: Array[Dictionary] = [{&"id": MOVE_WAKE_INTRO, &"title": "Ngồi thiền · Thức tỉnh"}]
	moves.append_array(super())
	moves.append({&"id": MOVE_STUN_PREVIEW, &"title": "Choáng suy yếu"})
	return moves


func play_lab_move(move_id: StringName, viewer: Node3D) -> bool:
	if move_id == MOVE_WAKE_INTRO:
		stop_lab_move()
		_preview_active = true
		_preview_saved_ai_target = target
		target = viewer
		if is_instance_valid(viewer):
			var d := (viewer.global_position - global_position).slide(Vector3.UP)
			if d.length_squared() > 0.001:
				face_instantly(d.normalized())
		set_physics_process(true)
		state_machine.transition_to(&"BearWakeIntro")
		return true
	if move_id == MOVE_STUN_PREVIEW:
		stop_lab_move()
		_preview_active = true
		_preview_saved_ai_target = target
		target = viewer
		pending_stun_duration = 2.2
		set_physics_process(true)
		state_machine.transition_to(&"BearStunned")
		return true
	return super(move_id, viewer)


func enter_stun(duration: float) -> void:
	pending_stun_duration = maxf(duration, 0.5)
	state_machine.transition_to(&"BearStunned")


func finish_special_state() -> void:
	if _preview_active:
		complete_skill(null, true, true)
		return
	state_machine.transition_to(chase_state if has_target() else &"Idle")


func _on_reset_visuals() -> void:
	if vfx != null:
		vfx.reset_visuals()


func apply_preview_materials(visual_root: Node3D) -> void:
	var preview_vfx := WindBearVfx.new()
	preview_vfx._prepare_rig_materials(visual_root)
	preview_vfx.free()
