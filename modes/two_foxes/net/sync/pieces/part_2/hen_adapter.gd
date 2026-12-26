extends PieceAdapter
## Gà mẹ và quả trứng: chủ phòng quyết định rượt ai, mổ chỗ nào, ai đang ôm trứng.
## Mổ trúng hay không thì mỗi máy tự xét con cáo của mình, nên né được trên màn hình là né được thật.

enum Event { HOLD, THROW, REST }

var _hen: MomHen
var _egg: RunawayEgg
var _states: Array[StringName] = []
var _serial: int = 0
var _known_serial: int = -1
var _motion: PredictedMotion = PredictedMotion.new()


func fits(candidate: Node3D) -> bool:
	return candidate is MomHen


func _on_attached() -> void:
	_hen = node as MomHen
	_egg = _hen.egg
	_hen.is_follower = not session.is_host()
	_egg.is_follower = _hen.is_follower
	for state: Node in _hen.state_machine.get_children():
		_states.append(state.name)
	if not session.is_host():
		return
	_hen.state_machine.state_changed.connect(_on_state_changed)
	_egg.held.connect(_on_held)
	_egg.thrown.connect(_on_thrown)
	_egg.rested.connect(_on_rested)


func has_state() -> bool:
	return true


func write_state(out: StreamPeerBuffer) -> void:
	out.put_u8(_serial)
	out.put_u8(_states.find(_hen.state_machine.current_state.name))
	put_vector(out, _hen.global_position)
	put_vector(out, _hen.velocity)
	put_vector(out, _hen.peck_point)


func read_state(from: StreamPeerBuffer, time: float) -> void:
	var serial := from.get_u8()
	var next := _states[mini(from.get_u8(), _states.size() - 1)]
	var position := get_vector(from)
	_motion.push(time, position, get_vector(from), session.host_time(), _hen.global_position)
	var peck_point := get_vector(from)
	if serial == _known_serial:
		return
	_known_serial = serial
	var current := _hen.state_machine.current_state.name
	# Đang mổ dở thì để mổ cho xong: cắt ngang là mất luôn cú mổ ở máy này
	if next == current or (current == &"Peck" and next == &"Rest"):
		return
	_hen.peck_point = peck_point
	_hen.state_machine.transition_to(next)


func follow(delta: float) -> void:
	if not _motion.has_data():
		return
	_hen.global_position = _motion.advance(session.host_time(), delta)
	_hen.velocity = _motion.velocity


func restart() -> void:
	_motion.forget()


func receive(data: PackedByteArray) -> void:
	if data.is_empty():
		return
	match data[0]:
		Event.HOLD:
			if data.size() >= 2 and data[1] < course.foxes.size():
				_egg.hold(course.foxes[data[1]])
		Event.THROW:
			_egg.throw()
		Event.REST:
			if data.size() >= 13:
				_egg.rest_at(Vector3(data.decode_float(1), data.decode_float(5), data.decode_float(9)))


func _on_state_changed(_from: StringName, _to: StringName) -> void:
	_serial = (_serial + 1) & 0xff


func _on_held(fox: TwoFox) -> void:
	event_raised.emit(PackedByteArray([Event.HOLD, course.foxes.find(fox)]))


func _on_thrown() -> void:
	event_raised.emit(PackedByteArray([Event.THROW]))


func _on_rested(spot: Vector3) -> void:
	var data := PackedByteArray([Event.REST])
	data.resize(13)
	for axis in 3:
		data.encode_float(1 + axis * 4, spot[axis])
	event_raised.emit(data)
