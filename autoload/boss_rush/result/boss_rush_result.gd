class_name BossRushResult
extends CanvasLayer
## Màn kết quả khi hạ boss cuối của Boss Rush: số boss, tổng thời gian, số lần chết, nút về menu chính.
## Chỉ hiển thị; BossRush lo trả tiến trình và đổi scene khi nhận menu_requested.

signal menu_requested

@onready var _root: Control = $Root
@onready var _paper: InkPanel = $Root/Paper
@onready var _dim: ColorRect = $Root/Dim
@onready var _summary: Label = %Summary
@onready var _time: Label = %Time
@onready var _deaths: Label = %Deaths
@onready var _menu: Button = %ToMenu


func _ready() -> void:
	# Vẫn bấm được nếu game đang tạm dừng
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Màu chữ theo skin của giấy (như hộp xác nhận): theme menu mặc định là chữ sáng, đặt lên giấy sáng sẽ khó đọc
	var skin: UiSkin = _paper.skin
	_root.theme = skin.panel_theme(_paper.modal and skin.use_dark_modal)
	_dim.color = Color(skin.night, skin.overlay_dim)
	_menu.pressed.connect(_on_menu_pressed, CONNECT_ONE_SHOT)


func present(boss_count: int, elapsed: float, deaths: int) -> void:
	_summary.text = tr("Đã hạ %d boss") % boss_count
	var total := int(elapsed)
	@warning_ignore("integer_division")
	_time.text = tr("Thời gian: %02d:%02d") % [total / 60, total % 60]
	_deaths.text = tr("Số lần ngã xuống: %d") % deaths
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu.grab_focus()


func _on_menu_pressed() -> void:
	menu_requested.emit()
