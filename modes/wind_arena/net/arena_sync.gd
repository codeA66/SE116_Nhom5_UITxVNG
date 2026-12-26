class_name ArenaSync
extends Node
## Giữ sân ở các máy đi cùng nhịp: chủ phòng cho đợt mới ra và phán thắng thua kèm số liệu, mỗi máy tự báo máu cáo của mình.

## BREAK: sạch đợt, mở bảng chọn. RESUME: mọi người chọn xong
enum Op { WAVE, FINISH, HEALTH, BREAK, RESUME }

## Gói: [kind, epoch, op, value]; WAVE thêm số người, FINISH thêm số liệu phía sau
const HEADER_SIZE := 4

var epoch: int = 0

var _arena: WindArena
var _session: NetSession


func setup(arena: WindArena, session: NetSession) -> void:
	_arena = arena
	_session = session
	for fox: TwoFox in arena.foxes:
		if fox.is_local:
			(fox as ArenaFox).health.health_changed.connect(_on_my_health_changed)
	session.listen(NetSession.Kind.ARENA, _on_packet)
	if session.is_host():
		arena.director.wave_started.connect(_on_wave_started)
		arena.finished.connect(_on_finished)
		arena.break_started.connect(_send.bind(Op.BREAK))
		arena.break_ended.connect(_send.bind(Op.RESUME))


## Màn sắp đóng
func release() -> void:
	_arena = null


func _send(value: int, op: Op) -> void:
	_session.send(PackedByteArray([NetSession.Kind.ARENA, epoch, op, value]))


func _on_my_health_changed(current: int, _maximum: int) -> void:
	_send(current, Op.HEALTH)


## Kèm số người lúc ra đợt: có người vừa thoát thì các máy vẫn cho ra đúng bấy nhiêu quái
func _on_wave_started(index: int, team_size: int) -> void:
	_session.send(PackedByteArray([NetSession.Kind.ARENA, epoch, Op.WAVE, index, team_size]))


func _on_finished() -> void:
	var packet := PackedByteArray([NetSession.Kind.ARENA, epoch, Op.FINISH, _arena.outcome])
	packet.append_array(_arena.stats.encode(_arena.foxes))
	_session.send(packet)


func _on_packet(packet: PackedByteArray) -> void:
	if _arena == null or packet.size() < HEADER_SIZE or packet[1] != epoch or _session.sender >= _arena.foxes.size():
		return
	match packet[2]:
		Op.HEALTH:
			(_arena.foxes[_session.sender] as ArenaFox).health.set_current_health(packet[3])
		Op.WAVE when _is_from_host() and packet.size() == HEADER_SIZE + 1 and packet[3] < _arena.director.get_wave_count():
			_arena.director.start_wave(packet[3], packet[4])
		Op.BREAK when _is_from_host() and packet[3] < _arena.director.get_wave_count():
			_arena.begin_break(packet[3])
		Op.RESUME when _is_from_host() and packet[3] < _arena.director.get_wave_count():
			_arena.end_break(packet[3])
		Op.FINISH when _is_from_host():
			_arena.stats.decode(packet.slice(HEADER_SIZE), _arena.foxes)
			_arena.finish(packet[3] as WindArena.Outcome)


func _is_from_host() -> bool:
	return _session.sender == NetSession.HOST_SLOT
