class_name CourseSync
extends Node
## Giữ hai màn ở hai máy đi cùng nhịp. Chủ phòng quyết định qua phòng, hồi sinh và về đích.
## Bệ, ổ, đích: máy nào thấy xong trước thì báo máy kia, vì đã xong rồi thì không quay lại nữa.

## Cả hai vừa đứng lại ở đầu phòng: ảnh chụp của lần trước không dùng nữa
signal restarted(epoch: int)

enum Op { ENTER, FALL, RESTART, SOLVED, FINISH, TALLY }

const PACKET_SIZE := 4

var epoch: int = 0

var _course: TwoFoxesCourse
var _session: NetSession
## Hai máy mở cùng một scene nên thứ tự giống nhau, gửi số thứ tự là đủ
var _triggers: Array[CourseTrigger] = []


func setup(course: TwoFoxesCourse, session: NetSession) -> void:
	_triggers.clear()
	_course = course
	_session = session
	for node: Node in course.find_children("*", "Node3D", true, false):
		if node is CourseTrigger:
			var trigger := node as CourseTrigger
			trigger.solved.connect(_send.bind(Op.SOLVED, _triggers.size()))
			_triggers.append(trigger)
	course.stats.tallied.connect(_on_tallied)
	session.listen(NetSession.Kind.COURSE, _on_packet)
	if not session.is_host():
		return
	course.section_changed.connect(_on_section_changed)
	course.team_fell.connect(_send.bind(Op.FALL, 0))
	course.section_restarted.connect(_on_section_restarted)
	course.finished.connect(_send.bind(Op.FINISH, 0))


## Màn sắp đóng
func release() -> void:
	_course = null
	_triggers.clear()


func _on_section_changed(section: CourseSection) -> void:
	_send(Op.ENTER, _course.sections.find(section))


func _on_section_restarted(index: int) -> void:
	epoch = (epoch + 1) & 0xff
	_send(Op.RESTART, index)
	restarted.emit(epoch)


## Tên danh hiệu đi kèm sau phần đầu gói
func _on_tallied(award: String, fox: TwoFox) -> void:
	_send(Op.TALLY, _course.foxes.find(fox), award.to_utf8_buffer())


func _send(op: Op, value: int, extra: PackedByteArray = PackedByteArray()) -> void:
	_session.send(PackedByteArray([NetSession.Kind.COURSE, op, value, epoch]) + extra)


func _on_packet(packet: PackedByteArray) -> void:
	if _course == null or packet.size() < PACKET_SIZE:
		return
	var value := packet[2]
	if packet[1] == Op.SOLVED:
		if value < _triggers.size():
			_triggers[value].solve()
		return
	if packet[1] == Op.TALLY:
		if value < _course.foxes.size():
			_course.stats.record(packet.slice(PACKET_SIZE).get_string_from_utf8(), _course.foxes[value])
		return
	# Các lệnh còn lại chỉ chủ phòng được ra
	if _session.is_host() or value >= _course.sections.size():
		return
	match packet[1]:
		Op.ENTER:
			_course.enter_section(value)
		Op.FALL:
			_course.show_team_fall()
		Op.RESTART:
			epoch = packet[3]
			_course.go_to_section(value)
			restarted.emit(epoch)
		Op.FINISH:
			_course.finish_course()
