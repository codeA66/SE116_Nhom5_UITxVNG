class_name DownloadOverlay
extends CanvasLayer
## Bản web: tiến độ tải gói dữ liệu khu, nằm trên màn mờ đen và màn loading trong lúc SceneManager chờ.
## Chỉ cập nhật khi WebPackLoader báo tiến độ, không chạy mỗi frame.

const MB := 1048576.0

@export var loading_text: String = "Đang tải dữ liệu khu vực"
@export var failed_text: String = "Tải dữ liệu thất bại. Kiểm tra mạng rồi vào lại."
## Giữ thông báo lỗi trên màn hình chừng này giây
@export var failed_hold_time: float = 3.0

@onready var _title: Label = %Title
@onready var _bar: ProgressBar = %Bar
@onready var _detail: Label = %Detail


func _ready() -> void:
	hide()


func show_progress(loaded: float, total: float) -> void:
	_title.text = loading_text
	_bar.show()
	set_progress(loaded, total)
	show()


func set_progress(loaded: float, total: float) -> void:
	_bar.value = loaded / total if total > 0.0 else 0.0
	if total > 0.0:
		_detail.text = "%d / %d MB" % [roundi(loaded / MB), roundi(total / MB)]
	else:
		_detail.text = "%d MB" % roundi(loaded / MB)


func close() -> void:
	hide()


func show_failed() -> void:
	_title.text = failed_text
	_bar.hide()
	_detail.text = ""
	show()
	await get_tree().create_timer(failed_hold_time).timeout
	# Trong lúc chờ có thể đã bắt đầu tải lại: chỉ ẩn nếu vẫn đang hiện lỗi
	if _title.text == failed_text:
		hide()
