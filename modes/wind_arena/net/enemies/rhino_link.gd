class_name RhinoLink
extends EnemyLink
## Tê Giác: chủ phòng báo ngay lúc húc, choáng, gầm và hướng húc đã chốt; các máy khác tự diễn đòn từ đó cho mượt.

enum Op { ENTER, AIM }

const CHARGE := &"RhinoGaleCharge"
const ROAR := &"RhinoPhaseRoar"
const STUNNED := &"RhinoStunned"
## Những state phải kèm dữ liệu mới diễn đúng, nên đi bằng tin riêng chứ không theo gói vị trí
const LED: Array[StringName] = [CHARGE, ROAR, STUNNED]
## ENTER: [op, state, pha, số lần đã húc, cột vỡ (mỗi cột một bit), vị trí, vận tốc x z, góc]
const ENTER_SIZE := 23
## AIM: [op, hướng x, hướng z]
const AIM_SIZE := 5
## Chậm hơn mức này thì coi như đứng yên (m/s)
const WALK_SPEED := 0.4
## Boss ở máy này tự choáng trong khoảng này quanh chỗ chủ phòng báo thì để nó bật lùi nốt (m)
const STUN_DRIFT := 3.0

var _rhino: ArenaRhino
var _session: NetSession


static func fits(p_enemy: Enemy) -> bool:
	return p_enemy is ArenaRhino


func setup(p_id: int, p_enemy: Enemy, foxes: Array[ArenaFox], is_host: bool) -> void:
	super(p_id, p_enemy, foxes, is_host)
	_rhino = enemy as ArenaRhino
	_rhino.is_follower = not is_host
	if is_host:
		_rhino.charge_aimed.connect(_on_charge_aimed)


## EnemySync gọi: lớp nối nào cần biết mạng nhanh chậm thì khai báo hàm này
func bind_session(session: NetSession) -> void:
	_session = session


## Boss ở máy này có thể đã gầm (bất tử) trong khi máy của người chém thì chưa:
## vẫn trừ, không thì máu các máy lệch nhau
func take_remote_hit(info: DamageInfo) -> void:
	var guarded := _rhino.hurtbox.invulnerable
	_rhino.hurtbox.invulnerable = false
	super(info)
	_rhino.hurtbox.invulnerable = guarded


func receive(payload: PackedByteArray) -> void:
	if _is_host or _rhino.is_dead():
		return
	if payload.size() == ENTER_SIZE and payload[0] == Op.ENTER and payload[1] < _states.size():
		_enter(payload)
	elif payload.size() == AIM_SIZE and payload[0] == Op.AIM and _rhino.state_machine.current_state.name == CHARGE:
		var direction := Vector3(payload.decode_half(1), 0.0, payload.decode_half(3))
		if direction.is_finite() and not direction.is_zero_approx():
			_rhino.state_machine.current_state.call(&"lock_aim", direction.normalized())


func advance(now: float, delta: float, turn_weight: float) -> void:
	if enemy.is_physics_processing():
		return
	super(now, delta, turn_weight)
	# Thân và vùng trúng đòn dài, phải xoay theo model
	_rhino.face_instantly(_rhino.forward_flat())
	var is_walking := Vector2(_rhino.velocity.x, _rhino.velocity.z).length() > WALK_SPEED
	_rhino.play_anim(EnemyState.ANIM_WALK if is_walking else EnemyState.ANIM_IDLE)


func _apply_state(state: StringName, velocity: Vector3, now: float, ping: float) -> void:
	if state not in LED:
		super(state, velocity, now, ping)


func _on_state_changed(from: StringName, to: StringName) -> void:
	super(from, to)
	if not _is_host or to not in LED:
		return
	message_ready.emit(_write_enter(to))
	if to == CHARGE and _session:
		# Tin đi một chiều mất nửa ping: chờ từng ấy thì các máy lao cùng lúc
		_rhino.wait_for_followers(_session.ping_ms * 0.0005)


func _on_charge_aimed(direction: Vector3) -> void:
	var payload := PackedByteArray([Op.AIM])
	payload.resize(AIM_SIZE)
	payload.encode_half(1, direction.x)
	payload.encode_half(3, direction.z)
	message_ready.emit(payload)


func _write_enter(state: StringName) -> PackedByteArray:
	var broken := 0
	var pillars := _rhino.pillars.get_pillars()
	for i in pillars.size():
		broken |= int(pillars[i].is_broken()) << i
	var payload := PackedByteArray([Op.ENTER, _states.find(state), _rhino.current_phase_index, mini(_rhino.charge_count, 255), broken & 0xff])
	payload.resize(ENTER_SIZE)
	for axis in 3:
		payload.encode_float(5 + axis * 4, _rhino.global_position[axis])
	payload.encode_half(17, _rhino.velocity.x)
	payload.encode_half(19, _rhino.velocity.z)
	payload.encode_half(21, _rhino.model.rotation.y)
	return payload


func _enter(payload: PackedByteArray) -> void:
	var state := _states[payload[1]]
	var position := Vector3(payload.decode_float(5), payload.decode_float(9), payload.decode_float(13))
	var yaw := payload.decode_half(21)
	if state not in LED or not position.is_finite() or not is_finite(yaw):
		return
	_rhino.current_phase_index = clampi(payload[2], 0, _rhino.phases.size() - 1)
	_rhino.charge_count = payload[3]
	# Gầm có tua cột: chủ phòng đã bắt đầu tua lúc gửi tin, để máy này tự tua cho thấy
	if state != ROAR or not _rhino.get_active_phase().rewind_pillars_on_enter:
		_match_pillars(payload[4])
	# Tự đâm tường và đang choáng rồi thì khỏi choáng lại từ đầu, cũng không kéo về chỗ đâm tường giữa lúc bật lùi
	var is_stunned := state == STUNNED and _rhino.state_machine.current_state.name == STUNNED
	if is_stunned and _rhino.global_position.distance_to(position) <= STUN_DRIFT:
		return
	_rhino.global_position = position
	_motion.forget()
	if is_stunned:
		return
	_rhino.velocity = Vector3(payload.decode_half(17), 0.0, payload.decode_half(19))
	_rhino.face_instantly(Vector3(sin(yaw), 0.0, cos(yaw)))
	if state == CHARGE:
		_rhino.begin_skill(_rhino.find_skill(&"gale_charge"))
		return
	if state == STUNNED:
		_rhino.pending_stun_extra_wait = _rhino.get_wall_hit_extra_wait(_rhino.find_skill(&"gale_charge"))
	_rhino.state_machine.transition_to(state)


## Cột vỡ ở chủ phòng mà còn nguyên ở đây thì vỡ nốt, và ngược lại
func _match_pillars(broken: int) -> void:
	var colors := _rhino.get_charge_colors(_rhino.find_skill(&"gale_charge"))
	var pillars := _rhino.pillars.get_pillars()
	for i in pillars.size():
		var should_break := broken >> i & 1 == 1
		if should_break and pillars[i].is_intact():
			pillars[i].shatter(_rhino.forward_flat(), pillars[i].get_center() + Vector3.UP, colors[2], colors[3])
		elif not should_break and pillars[i].is_broken():
			pillars[i].reset_immediate()
