class_name TwoFoxesOnline
extends CoopOnline
## Hai cáo một sợi dây qua mạng: nhớ phòng đang chơi dở, đồng bộ món đồ của từng phòng, xong màn thì sang màn kế.

@export var course_sync: CourseSync
@export var piece_sync: PieceSync

## Màn và phòng đang chơi dở, còn nhớ tới khi tắt game: rớt mạng thì tạo phòng lại là chơi tiếp
static var _resume_course: int = 0
static var _resume_section: int = 0

var _course: TwoFoxesCourse


func _ready() -> void:
	super()
	course_sync.restarted.connect(_on_restarted)


func _get_first_stage() -> int:
	return _resume_course


func _get_first_option() -> int:
	return _resume_section


func _get_place_text() -> String:
	return "%s   %s" % [tr("Màn %d") % (_stage_index + 1), super()]


func _get_switch_text() -> String:
	return tr("Đổi sang Màn %d") % (_get_next_course() + 1)


func _on_switch_pressed() -> void:
	_host_open(_get_next_course(), 0)


## section: vào thẳng phòng này
func _attach_stage(section: int) -> void:
	_course = _stage as TwoFoxesCourse
	_resume_course = _stage_index
	_resume_section = section
	if section > 0:
		_course.go_to_section(section)
	piece_sync.epoch = epoch
	piece_sync.setup(_course, session)
	course_sync.epoch = epoch
	course_sync.setup(_course, session)
	_course.section_changed.connect(_on_section_changed)
	_course.controls_swapped.connect(_assign_foxes.bind(true))
	_course.finished.connect(_on_course_finished)
	# Góc phím của người kia chỉ gây rối: họ ngồi ở máy khác
	(_course.hud.get_node(^"%KeysB" if session.is_host() else ^"%KeysA") as CanvasItem).visible = false


func _detach_stage() -> void:
	course_sync.release()
	piece_sync.release()
	_course = null


func _get_piece_sync() -> PieceSync:
	return piece_sync


func _open_next() -> void:
	# Lúc về đích đã ghi sẵn màn kế
	_host_open(_resume_course, 0)


func _get_next_course() -> int:
	return (_stage_index + 1) % stage_scenes.size()


func _on_section_changed(section: CourseSection) -> void:
	_resume_section = _course.sections.find(section)


## Xong màn thì lần tạo phòng sau mở màn kế
func _on_course_finished() -> void:
	var next := _get_next_course()
	_course.hud.set_again(tr("Sang Màn %d") % (next + 1), _on_next_pressed)
	_resume_course = next
	_resume_section = 0
	_preload_stage(next)


func _on_restarted(new_epoch: int) -> void:
	epoch = new_epoch
	broadcaster.epoch = new_epoch
	driver.restart(new_epoch)
	piece_sync.restart(new_epoch)
