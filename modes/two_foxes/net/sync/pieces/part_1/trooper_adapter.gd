extends PieceAdapter
## Lính khiên: chủ phòng tính đường đi và lúc húc. Ngã, chết và húc trúng ai thì máy nào thấy trước máy đó báo,
## để quét dây và né đòn đúng như trên màn hình của mình.

enum Event { FLIP, KILL }

const FELL_FLAG := 0x80
## Những state chạy theo nhịp riêng nên tự diễn được; rượt đuổi thì chỉ đi theo đường chủ phòng gửi
const SIMULATED: Array[StringName] = [&"Windup", &"Charge", &"Flipped", &"Dead"]
const TURN_RATE := 16.0
## Đã báo lính chết mà chủ phòng vẫn gửi lính sống bấy nhiêu lần thì báo lại (gói cũ rơi đúng lúc hồi sinh)
const KILL_RETRY := 20

var _trooper: ShieldTrooper
var _states: Array[StringName] = []
var _serial: int = 0
var _known_serial: int = -1
var _motion: PredictedMotion = PredictedMotion.new()
var _yaw: float = 0.0
var _is_applying: bool = false
var _alive_count: int = 0


func fits(candidate: Node3D) -> bool:
	return candidate is ShieldTrooper


func _on_attached() -> void:
	_trooper = node as ShieldTrooper
	for state: Node in _trooper.state_machine.get_children():
		_states.append(state.name)
	_trooper.flipped.connect(_on_flipped)
	if session.is_host():
		_trooper.state_machine.state_changed.connect(_on_state_changed)
	else:
		_trooper.set_physics_process(false)
		_trooper.defeated.connect(_on_defeated.unbind(1))


func has_state() -> bool:
	return true


func write_state(out: StreamPeerBuffer) -> void:
	out.put_u8(_serial)
	out.put_u8(_states.find(_trooper.state_machine.current_state.name) | (FELL_FLAG if _trooper.fell else 0))
	put_vector(out, _trooper.global_position)
	for axis in 3:
		out.put_half(_trooper.velocity[axis])
	out.put_half(_trooper.model.rotation.y)


func read_state(from: StreamPeerBuffer, time: float) -> void:
	var serial := from.get_u8()
	var index := from.get_u8()
	var position := get_vector(from)
	var velocity := Vector3(from.get_half(), from.get_half(), from.get_half())
	_yaw = from.get_half()
	_motion.push(time, position, velocity, session.host_time(), _trooper.global_position)
	var next := _states[mini(index & ~FELL_FLAG, _states.size() - 1)]
	if _trooper.is_dead():
		_check_kill_arrived(next)
		return
	if serial == _known_serial:
		return
	_known_serial = serial
	if next == _trooper.state_machine.current_state.name:
		return
	_trooper.fell = index & FELL_FLAG != 0
	# Lúc bắt đầu húc, lính lấy hướng đang nhìn làm hướng lao
	_trooper.model.rotation.y = _yaw
	_is_applying = true
	_trooper.state_machine.transition_to(next)
	_is_applying = false


func follow(delta: float) -> void:
	if not _motion.has_data() or not _trooper.visible:
		return
	_trooper.velocity = _motion.velocity
	if _trooper.state_machine.current_state.name in SIMULATED:
		_trooper.state_machine.physics_update(delta)
	_trooper.velocity = _motion.velocity
	_trooper.global_position = _motion.advance(session.host_time(), delta)
	_trooper.model.rotation.y = lerp_angle(_trooper.model.rotation.y, _yaw, 1.0 - exp(-TURN_RATE * delta))


func receive(data: PackedByteArray) -> void:
	_is_applying = true
	if data[0] == Event.KILL:
		_trooper.die()
	elif data.size() >= 5:
		_trooper.flip(Vector3(data.decode_half(1), 0.0, data.decode_half(3)))
	_is_applying = false


func _check_kill_arrived(host_state: StringName) -> void:
	_alive_count = 0 if host_state == &"Dead" else _alive_count + 1
	if _alive_count >= KILL_RETRY:
		_alive_count = 0
		_on_defeated()


func _on_state_changed(_from: StringName, _to: StringName) -> void:
	_serial = (_serial + 1) & 0xff


## Chủ phòng thấy ngã thì gói trạng thái đã đủ báo rồi
func _on_flipped() -> void:
	if _is_applying or session.is_host():
		return
	var data := PackedByteArray([Event.FLIP, 0, 0, 0, 0])
	data.encode_half(1, _trooper.slide.x)
	data.encode_half(3, _trooper.slide.z)
	event_raised.emit(data)


func _on_defeated() -> void:
	if not _is_applying:
		event_raised.emit(PackedByteArray([Event.KILL]))
