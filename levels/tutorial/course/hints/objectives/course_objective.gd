class_name CourseObjective
extends Node
## Một mục tiêu của dòng mục tiêu (con của ObjectiveTrack, theo thứ tự). Xong khi done_source phát done_signal,
## hoặc khi done_source đã mất (chỗ nhặt tự xoá vì đã nhặt từ trước) / là CourseStep đã xong.

signal completed

## Chữ hiện trên màn; có progress_step thì {count} và {required} được thay bằng tiến độ
@export var text: String = ""
## Nguồn báo xong. Chỗ nhặt đồ: dùng tree_exited (nhặt xong thì nó tự xoá). Để trống = mục cuối, không tự xong
@export var done_source: Node
@export var done_signal: StringName = &"activated"
@export var progress_step: CourseStep
## Mũi tên chỉ vào vật này khi mục tiêu đang hiện (để trống = không có mũi tên)
@export var marker_target: Node3D
## Độ cao mũi tên trên gốc vật
@export var marker_height: float = 1.8

var _done: bool = false


func _ready() -> void:
	if done_source != null and not done_signal.is_empty() and done_source.has_signal(done_signal):
		var handler := _mark_done
		var argc := _signal_arg_count(done_source, done_signal)
		if argc > 0:
			handler = handler.unbind(argc)
		done_source.connect(done_signal, handler, CONNECT_ONE_SHOT)


func is_done() -> bool:
	if _done:
		return true
	if done_source == null:
		return false
	if not is_instance_valid(done_source) or done_source.is_queued_for_deletion():
		return true
	var step := done_source as CourseStep
	return step != null and step.is_active()


## Câu đã dịch theo ngôn ngữ hiện tại; dịch câu gốc trước rồi mới điền số (msgid giữ nguyên {count} / {required})
func get_display_text() -> String:
	if progress_step == null:
		return tr(text)
	return tr(text).format({"count": progress_step.count, "required": progress_step.required})


func get_marker_position() -> Vector3:
	# Lúc rời khu, mục tiêu có thể đã ra khỏi cây trước khi bị giải phóng: đọc global_position lúc đó báo lỗi engine
	if marker_target == null or not is_instance_valid(marker_target) or marker_target.is_queued_for_deletion() \
			or not marker_target.is_inside_tree():
		return Vector3.INF
	return marker_target.global_position + Vector3.UP * marker_height


func _mark_done() -> void:
	if _done:
		return
	_done = true
	completed.emit()


func _signal_arg_count(source: Object, signal_name: StringName) -> int:
	for info: Dictionary in source.get_signal_list():
		if info["name"] == signal_name:
			return (info["args"] as Array).size()
	return 0
