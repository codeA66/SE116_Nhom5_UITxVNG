class_name TwoFox
extends Character
## Cáo của chế độ hai người: gọn, không dính tiến trình, túi đồ hay HUD của Player.
## Hai con dùng chung lớp này, khác nhau ở nguồn điều khiển, màu lông và tên state kỹ năng.

signal stunned_by_hit
@warning_ignore("unused_signal")
signal swing_started
@warning_ignore("unused_signal")
signal swing_landed
@warning_ignore("unused_signal")
signal hang_started
@warning_ignore("unused_signal")
signal climbed_up
@warning_ignore("unused_signal")
signal plunged

## Thấp hơn mức này chắc chắn đang ở dưới mây, không phải trên đảo
const NET_DEPTH := -4.0

@export var display_name: String = "Cáo"
@export var input: FoxInput
@export var tuning: TwoFoxTuning
## State chạy khi bấm nút kỹ năng. Kỹ năng mới = thêm state, đổi tên ở đây
@export var skill_state: StringName = &"Strike"
@export var accent: Color = Color(1.0, 0.6, 0.25)

## RopeLink gán lúc vào màn
var link: RopeLink
## Vận tốc dây kéo trong khung này (RopeLink tính), cộng tạm như gió chứ không tích luỹ
var rope_pull: Vector3 = Vector3.ZERO
## Vận tốc lúc bị húc, state Stunned đọc
var knockback: Vector3 = Vector3.ZERO
## Tắt khi cáo do máy khác lái: trúng đòn, bị quăng hay bẹp là máy đó quyết định, máy này chỉ hiện lại
var is_local: bool = true

var _roll_cooldown_left: float = 0.0
var _stun_grace_left: float = 0.0
var _controls_enabled: bool = true

@onready var visual: FoxVisual = $Model/Visual as FoxVisual
@onready var hurtbox: HurtboxComponent = $HurtboxComponent
@onready var hitbox: HitboxComponent = $Model/Hitbox
@onready var wind_blast: WindBlastArea = get_node_or_null(^"Model/WindBlastArea") as WindBlastArea
@onready var sfx: FoxSfx = $Sfx


func _ready() -> void:
	super()
	assert(input != null and tuning != null, "%s chưa gán input / tuning" % name)
	hitbox.set_reach(tuning.strike_reach)


func _physics_process(delta: float) -> void:
	if _controls_enabled:
		input.tick(delta)
	_roll_cooldown_left = maxf(_roll_cooldown_left - delta, 0.0)
	_stun_grace_left = maxf(_stun_grace_left - delta, 0.0)
	if state_machine.current_state == null:
		return
	state_machine.physics_update(delta)
	_move_with_rope(delta)
	visual.update_motion(delta, Vector2(velocity.x, velocity.z).length())


func state() -> TwoFoxState:
	return state_machine.current_state as TwoFoxState


func set_controls_enabled(enabled: bool) -> void:
	_controls_enabled = enabled
	if not enabled:
		input.clear()


func get_move_direction() -> Vector3:
	if not _controls_enabled:
		return Vector3.ZERO
	var move := input.get_move()
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return Vector3(move.x, 0.0, move.y)
	var view := camera.global_basis
	var forward := Vector3(-view.z.x, 0.0, -view.z.z).normalized()
	var right := Vector3(view.x.x, 0.0, view.x.z).normalized()
	return right * move.x - forward * move.y


func is_held(button: FoxInput.Command) -> bool:
	return _controls_enabled and input.is_held(button)


## Đang bám chắc: bạn đu quanh được và kéo lên được
func is_anchored() -> bool:
	return state() != null and state().anchors_rope()


## Không còn chân trên đất (đu, treo, rơi)
func is_off_ground() -> bool:
	return state() != null and state().is_off_ground()


func can_roll() -> bool:
	return _roll_cooldown_left <= 0.0


func start_roll_cooldown() -> void:
	_roll_cooldown_left = tuning.roll_time + tuning.roll_cooldown


## Còn đất đỡ dưới chân. Vừa hồi sinh hoặc nảy nhẹ qua gờ thì chưa tính là hụt chân
func has_ground() -> bool:
	return is_on_floor() or (link != null and link.find_ground(global_position, global_position.y).is_finite())


## Hết đất dưới chân: hỏi dây xem đu, treo hay rơi
func leave_ground() -> void:
	state_machine.transition_to(link.fall_state_for(self) if link else &"Plunge")


## Bị húc: văng và choáng. Trả false nếu đang né hoặc vừa bị húc
func stun(push: Vector3) -> bool:
	if not is_local or hurtbox.is_invincible() or _stun_grace_left > 0.0 or is_off_ground():
		return false
	_stun_grace_left = tuning.stun_time + tuning.stun_grace
	knockback = push
	state_machine.transition_to(&"Stunned")
	stunned_by_hit.emit()
	return true


## Vận tốc đi được thật; cáo của máy khác không tự va chạm nên chỉ có số được gửi sang
func get_actual_velocity() -> Vector3:
	return get_real_velocity() if is_local else velocity


## Đứng dậy ở chỗ mới, bỏ mọi trạng thái cũ
func respawn(target_position: Vector3, facing: Vector3) -> void:
	teleport(target_position, facing)
	wind_receiver.clear_push()
	rope_pull = Vector3.ZERO
	state_machine.transition_to(&"Idle")
	visual.reset_pose()


## Lưới an toàn dưới mây: lọt qua mọi trường hợp khác thì vẫn tính là rơi
func on_kill_zone_entered() -> void:
	# Tín hiệu của vùng tới trễ một khung: có thể cáo đã được đưa về trên đảo rồi
	if global_position.y < NET_DEPTH and state_machine.current_state.name != &"Plunge":
		state_machine.transition_to(&"Plunge")


## Điểm buộc dây (thắt lưng) theo vị trí hiển thị, để dây không giật khi nội suy
func get_rope_anchor() -> Vector3:
	return get_global_transform_interpolated().origin + Vector3.UP * 0.75


func _move_with_rope(delta: float) -> void:
	var pull := rope_pull if state().takes_rope_pull() else Vector3.ZERO
	var own := Vector3(velocity.x, 0.0, velocity.z)
	velocity += pull
	if external_forces_enabled:
		wind_receiver.move_with_wind(self, delta, dash_wind_only)
	else:
		move_and_slide()
	if pull.is_zero_approx():
		return
	# Trả lại vận tốc riêng như WindReceiver làm với gió, nhưng bỏ phần đâm vào tường
	for i in get_slide_collision_count():
		var normal := get_slide_collision(i).get_normal()
		if absf(normal.y) < WindReceiverComponent.WALL_NORMAL_MAX_Y:
			var into_wall := own.dot(normal)
			if into_wall < 0.0:
				own -= normal * into_wall
	velocity.x = own.x
	velocity.z = own.z
