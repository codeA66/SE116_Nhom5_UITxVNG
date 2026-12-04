class_name Character
extends CharacterBody3D
## Lớp cơ sở cho mọi nhân vật (player, quái, boss).
## Lo vật lý, xoay model, animation và chạy FSM. Lớp con chỉ quyết định "muốn đi hướng nào".
## Scene của lớp con phải có các node: Model, AnimationPlayer, StateMachine.

const ANIM_BLEND := 0.15

@export var movement: MovementStats

var gravity: float
var jump_velocity: float
## Tắt để bỏ qua mọi lực ngoài.
var external_forces_enabled: bool = true
## Lúc lăn chỉ nhận những vùng gió được cấu hình tác động lên dash.
var dash_wind_only: bool = false
## Nhân tốc độ chạy tối đa (buff, cheat dev). Làm chậm bằng cách thay MovementStats vẫn chạy song song
var move_speed_scale: float = 1.0

## OffscreenSleep đang cho ngủ: bỏ qua FSM và di chuyển. Dùng cờ riêng thay vì set_physics_process để không đụng
## lớp con tự bật / tắt xử lý của mình (quái ngủ chờ trận)
var _offscreen_asleep: bool = false

@onready var model: Node3D = $Model
@onready var state_machine: StateMachine = $StateMachine
## Không bắt buộc: nhân vật không có node này thì không chịu gió
@onready var wind_receiver: WindReceiverComponent = get_node_or_null(^"WindReceiverComponent")
@onready var _anim: AnimationPlayer = $AnimationPlayer
@onready var banana_slip: BananaSlip = get_node_or_null(^"BananaSlip") as BananaSlip


func _ready() -> void:
	assert(movement != null, "%s chưa gán MovementStats" % name)
	# Tính từ chiều cao và thời gian lên đỉnh, chỉnh 2 số này thay vì đoán lực nhảy
	# g = 2h / t * t , v = gt
	gravity = 2.0 * movement.jump_height / (movement.time_to_apex * movement.time_to_apex)
	jump_velocity = gravity * movement.time_to_apex
	_transfer_root_yaw()


## Hướng nhìn chỉ xoay node Model và coi gốc là không xoay. Đặt nhân vật xoay sẵn trong level (cho quay mặt về
## player...) thì chuyển góc xoay ngang của gốc sang Model, gốc về thẳng; giữ nguyên tỉ lệ (miniboss phóng to ở gốc).
## Không xoay thì không làm gì. Bỏ nghiêng (X / Z) của gốc: nhân vật luôn đứng thẳng.
func _transfer_root_yaw() -> void:
	var root_scale := basis.get_scale()
	if basis.orthonormalized().is_equal_approx(Basis.IDENTITY):
		return
	var yaw := basis.orthonormalized().get_euler().y
	basis = Basis.from_scale(root_scale)
	if model:
		model.rotation.y = wrapf(model.rotation.y + yaw, -PI, PI)
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if _offscreen_asleep:
		return
	# Thứ tự cố định: chuẩn bị (lớp con) -> state quyết định -> áp dụng vật lý
	_pre_state_update(delta)
	state_machine.physics_update(delta)
	if wind_receiver and external_forces_enabled:
		wind_receiver.move_with_wind(self, delta, dash_wind_only)
	else:
		move_and_slide()
	if banana_slip != null and banana_slip.active:
		banana_slip.after_movement()


## OffscreenSleep hỏi: được ngủ khi ra khỏi màn hình không. Mặc định không (player); lớp con (quái) tự quyết
func can_sleep_offscreen() -> bool:
	return false


## OffscreenSleep gọi khi cho ngủ / đánh thức
func set_offscreen_asleep(asleep: bool) -> void:
	_offscreen_asleep = asleep


func is_offscreen_asleep() -> bool:
	return _offscreen_asleep


func apply_gravity(delta: float) -> void:
	if is_on_floor():
		return
	var g := gravity
	if velocity.y < 0.0:
		g *= movement.fall_gravity_mult
	elif absf(velocity.y) < movement.apex_threshold and _is_holding_jump():
		g *= movement.apex_gravity_mult
	velocity.y = maxf(velocity.y - g * delta, -movement.max_fall_speed)


## Tăng/giảm tốc về phía direction (đã chuẩn hóa, độ dài <= 1) và xoay model theo hướng đó
## Di chuyển có quán tính chia thành 4 lớp trên không, dừng lại, quay đầu, chạy
func move_toward_direction(direction: Vector3, delta: float) -> void:
	var target := direction * movement.max_speed * move_speed_scale
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)

	var accel: float
	if not is_on_floor():
		accel = movement.air_accel
	elif direction.is_zero_approx():
		accel = movement.ground_decel
	elif horizontal.dot(target) < 0.0:
		accel = movement.turn_accel
	else:
		accel = movement.ground_accel

	horizontal = horizontal.move_toward(target, accel * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	face_direction(direction, delta)


func face_direction(direction: Vector3, delta: float) -> void:
	if direction.is_zero_approx():
		return
	var target_angle := atan2(direction.x, direction.z)
	model.rotation.y = lerp_angle(model.rotation.y, target_angle, 1.0 - exp(-movement.rotation_speed * delta))


## Dịch chuyển tức thời (cổng, hồi sinh, rơi vực): xóa vận tốc và không nội suy từ vị trí cũ
func teleport(target_position: Vector3, facing: Vector3 = Vector3.ZERO) -> void:
	if banana_slip != null and banana_slip.active:
		banana_slip.stop()
		if state_machine.current_state.name == &"Slip":
			state_machine.transition_to(banana_slip.recovery_state())
	global_position = target_position
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	face_instantly(facing)


## Quay ngay lập tức, dùng khi ra đòn để đòn đánh đúng hướng
func face_instantly(direction: Vector3) -> void:
	if direction.is_zero_approx():
		return
	model.rotation.y = atan2(direction.x, direction.z)


## Hướng model đang nhìn (mặt phẳng ngang)
func get_facing_direction() -> Vector3:
	return Vector3(sin(model.rotation.y), 0.0, cos(model.rotation.y))


func jump() -> void:
	velocity.y = jump_velocity


func cut_jump() -> void:
	if velocity.y > 0.0:
		velocity.y *= movement.jump_cut_mult


func play_anim(anim_name: StringName) -> void:
	if _anim.current_animation != anim_name:
		_anim.play(anim_name, ANIM_BLEND)


## Chạy animation hành động từ đầu (kể cả khi đang chạy chính nó), dùng cho đòn đánh, nhặt đồ.
## blend < 0 dùng ANIM_BLEND; đòn đánh nên dùng 0 để khung hình ra đòn hiện đúng lúc bấm
func play_action(anim_name: StringName, speed: float = 1.0, blend: float = -1.0) -> void:
	_anim.play(anim_name, ANIM_BLEND if blend < 0.0 else blend, speed)
	_anim.seek(0.0, true)


## Chạy ngược animation hành động từ khung cuối (đứng dậy = clip ngã chạy ngược). speed 0 = giữ ở khung cuối
func play_action_reversed(anim_name: StringName, speed: float = 1.0, blend: float = 0.0) -> void:
	var clip := _action_clip(anim_name)
	# Cùng clip đang phát (giữ khung cuối) thì play() không chạy lại từ cuối: dừng hẳn rồi mới phát ngược
	if _anim.current_animation == clip:
		_anim.stop()
	_anim.play(clip, blend, -speed, true)


## Tên clip thật của một animation hành động; model đổi tên clip (Foxy) thì ghi đè
func _action_clip(anim_name: StringName) -> StringName:
	return anim_name


## Thời điểm (giây trong clip, chưa chia tốc độ) của marker trong animation; -1 nếu không có
func get_action_marker_time(anim_name: StringName, marker: StringName) -> float:
	if marker.is_empty() or not _anim.has_animation(anim_name):
		return -1.0
	var animation := _anim.get_animation(anim_name)
	return animation.get_marker_time(marker) if animation.has_marker(marker) else -1.0


## Lớp con ghi đè để cập nhật timer, cảm biến AI... trước khi state chạy
func _pre_state_update(_delta: float) -> void:
	pass


## Lớp con ghi đè nếu có "giữ nút nhảy" (player).
func _is_holding_jump() -> bool:
	return false


## Giao diện trượt dùng chung; lớp con cung cấp input/AI và state hồi phục phù hợp.
func get_slip_steering() -> Vector3:
	return Vector3.ZERO


func get_slip_recovery_state() -> StringName:
	return &"Idle"


func play_slip_animation() -> void:
	if _anim.has_animation(&"Idle"): play_anim(&"Idle")
