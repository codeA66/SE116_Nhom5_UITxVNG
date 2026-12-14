class_name CourseStep
extends Node
## Một chặng của khu tutorial: đếm tiến độ tới required rồi bật. Là nguồn của StoneGate (signal activated +
## is_active()), nên cổng của chặng tự chìm khi chặng xong.

signal activated
signal progressed(count: int, required: int)

@export var required: int = 1
## Mỗi lần một node ở đây phát progress_signal thì cộng 1 (vd. HurtboxComponent "hurt" của bù nhìn,
## Encounter "cleared"). Để trống thì chỉ cộng qua add_progress() / complete()
@export var progress_sources: Array[Node] = []
@export var progress_signal: StringName = &""

var count: int = 0


func _ready() -> void:
	if progress_signal.is_empty():
		return
	for source: Node in progress_sources:
		if source == null or not source.has_signal(progress_signal):
			push_warning("%s: nguồn %s không có signal %s" % [name, source, progress_signal])
			continue
		# Bỏ tham số của signal nguồn, chỉ cần biết nó đã phát
		var argc := _signal_arg_count(source, progress_signal)
		var callback := add_progress.bind(1)
		source.connect(progress_signal, callback.unbind(argc) if argc > 0 else callback)


func is_active() -> bool:
	return count >= required


func add_progress(amount: int = 1) -> void:
	if is_active() or amount <= 0:
		return
	count = mini(count + amount, required)
	progressed.emit(count, required)
	if is_active():
		activated.emit()


func complete() -> void:
	add_progress(required - count)


func _signal_arg_count(source: Node, signal_name: StringName) -> int:
	for info: Dictionary in source.get_signal_list():
		if info["name"] == signal_name:
			return (info["args"] as Array).size()
	return 0
