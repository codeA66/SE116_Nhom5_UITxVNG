class_name EnemyLink
extends RefCounted
## Nối một con quái ở máy này với chính nó ở các máy khác. Chủ phòng tính, người vào phòng hiện lại.
## Đi lại thì theo vị trí nhận được; ra đòn, choáng, chết thì máy này tự chạy tiếp cho mượt và đánh đúng nhịp.
## Quái có hành vi riêng: kế thừa lớp này, ghi đè fits() và setup(), rồi thêm vào EnemySync.LINKS.

## Gửi một sự kiện riêng của loại quái này (chủ phòng → người vào phòng)
@warning_ignore("unused_signal")
signal message_ready(payload: PackedByteArray)

const RECORD_SIZE := 24
const NO_TARGET := 255
## Đòn của máy này đã làm quái choáng rồi, tin choáng của chủ phòng về sau chừng này nữa thì bỏ (ms)
const HURT_ECHO_MS := 300.0

var id: int = 0
var enemy: Enemy

var _is_host: bool = false
var _foxes: Array[ArenaFox] = []
var _states: Array[StringName] = []
## Những state chỉ có đi lại, máy người vào phòng không tự quyết
var _followed: Array[StringName] = []
var _serial: int = 0
var _motion: PredictedMotion = PredictedMotion.new()
var _yaw: float = 0.0
var _own_hurt_at: float = -INF


## Lớp này dùng cho mọi con chưa có lớp riêng
static func fits(_enemy: Enemy) -> bool:
	return true


func setup(p_id: int, p_enemy: Enemy, foxes: Array[ArenaFox], is_host: bool) -> void:
	id = p_id
	enemy = p_enemy
	_foxes = foxes
	_is_host = is_host
	for state: Node in enemy.state_machine.get_children():
		_states.append(state.name)
	_followed = [EnemyState.IDLE, EnemyState.PATROL, enemy.chase_state]
	enemy.state_machine.state_changed.connect(_on_state_changed)
	if not is_host:
		_serial = -1
		enemy.set_physics_process(false)


## payload: đúng những gì message_ready đã gửi ở máy kia
func receive(_payload: PackedByteArray) -> void:
	pass


## Đòn đã trúng ở máy của người chém
func take_remote_hit(info: DamageInfo) -> void:
	enemy.hurtbox.receive_hit(info)


# ---------- Chủ phòng ----------

func write(packet: PackedByteArray, head: int) -> void:
	packet[head] = id
	packet[head + 1] = _serial & 0xff
	packet[head + 2] = _states.find(enemy.state_machine.current_state.name)
	var target := _foxes.find(enemy.target as ArenaFox)
	packet[head + 3] = NO_TARGET if target < 0 else target
	for axis in 3:
		packet.encode_float(head + 4 + axis * 4, enemy.global_position[axis])
		packet.encode_half(head + 16 + axis * 2, enemy.velocity[axis])
	packet.encode_half(head + 22, enemy.model.rotation.y)


# ---------- Người vào phòng ----------

func read(packet: PackedByteArray, head: int, time: float, now: float, ping: float) -> void:
	# Máu hai máy cộng cùng những đòn như nhau: máy này thấy chết trước thì chắc chắn chết
	if enemy.is_dead() or enemy.state_machine.current_state == null:
		return
	var position := Vector3(packet.decode_float(head + 4), packet.decode_float(head + 8), packet.decode_float(head + 12))
	var velocity := Vector3(packet.decode_half(head + 16), packet.decode_half(head + 18), packet.decode_half(head + 20))
	if not (position.is_finite() and velocity.is_finite()):
		return
	_yaw = packet.decode_half(head + 22)
	_motion.push(time, position, velocity, now, enemy.global_position)
	var target := packet[head + 3]
	enemy.target = _foxes[target] if target < _foxes.size() else null
	if packet[head + 1] != _serial and packet[head + 2] < _states.size():
		_serial = packet[head + 1]
		_apply_state(_states[packet[head + 2]], velocity, now, ping)


func advance(now: float, delta: float, turn_weight: float) -> void:
	if enemy.is_physics_processing() or not _motion.has_data():
		return
	enemy.global_position = _motion.advance(now, delta)
	enemy.velocity = _motion.velocity
	enemy.model.rotation.y = lerp_angle(enemy.model.rotation.y, _yaw, turn_weight)


func note_own_hit(now: float) -> void:
	_own_hurt_at = now


func _apply_state(state: StringName, velocity: Vector3, now: float, ping: float) -> void:
	if state == EnemyState.HURT and now - _own_hurt_at < ping + HURT_ECHO_MS:
		return
	if state in _followed and state == enemy.state_machine.current_state.name:
		return
	enemy.velocity = velocity
	enemy.state_machine.transition_to(state)


func _on_state_changed(_from: StringName, to: StringName) -> void:
	if _is_host:
		_serial = (_serial + 1) & 0xff
	else:
		enemy.set_physics_process(to not in _followed)
