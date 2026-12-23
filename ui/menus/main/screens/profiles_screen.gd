class_name ProfilesScreen
extends MenuScreen
## Chọn hồ sơ: SaveManager.SLOT_COUNT ô (tạo một lần, mỗi lần hiện chỉ đổ lại dữ liệu) + "Quay lại".

signal slot_chosen(slot: int)
signal delete_requested(slot: int)
signal back_pressed

const SLOT_SCENE := preload("res://ui/menus/main/widgets/profile_slot.tscn")

var _slots: Array[ProfileSlot] = []

@onready var _list: VBoxContainer = $List
@onready var _back: MenuItem = $Back
@onready var _rest_top: float = _list.offset_top
@onready var _paper: InkPanel = $InkPanel
@onready var _rule: InkPanel = $Divider


func _ready() -> void:
	super._ready()
	_paper.skin = _paper.skin.quiet()
	_header.add_theme_color_override(&"font_color", _paper.skin.pen_color(_paper.skin.use_dark_modal))
	_dim.color = Color(_paper.skin.night, _paper.skin.dim_amount)
	for i in SaveManager.SLOT_COUNT:
		var slot := SLOT_SCENE.instantiate() as ProfileSlot
		_list.add_child(slot)
		slot.chosen.connect(slot_chosen.emit)
		slot.delete_requested.connect(delete_requested.emit)
		_slots.append(slot)
	_back.pressed.connect(back_pressed.emit)
	default_focus = _slots[0].get_main_button()


## Đọc lại mọi ô từ file (sau khi xóa / khi mở màn)
func refresh(data: MainMenuData, registry: ZoneRegistry) -> void:
	for i in _slots.size():
		var progress := SaveManager.peek_slot(i + 1)
		var corrupt := progress == null and SaveManager.slot_has_save(i + 1)
		_slots[i].setup(i + 1, progress, data, registry, corrupt)


func get_slot_button(slot: int) -> Control:
	return _slots[clampi(slot, 1, _slots.size()) - 1].get_main_button()


## Bật / tắt nhận thao tác (hộp xác nhận đang mở thì phím mũi tên không được lạc xuống các ô phía sau)
func set_interactive(enabled: bool) -> void:
	for slot in _slots:
		slot.get_main_button().focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
		var delete := slot.get_delete_button()
		delete.focus_mode = Control.FOCUS_ALL if enabled and not delete.disabled else Control.FOCUS_NONE
	_back.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE


func _present_content(amount: float, travel: float) -> void:
	_paper.modulate.a = smoothstep(0.0, 0.38, amount)
	_rule.reveal = smoothstep(0.15, 0.78, amount)
	_list.position.y = _rest_top + travel * (1.0 - smoothstep(0.23, 0.92, amount))
	for i: int in _slots.size():
		var delay: float = 0.23 + 0.3 * float(i) / maxi(1, _slots.size() - 1)
		_slots[i].modulate.a = smoothstep(delay, delay + 0.47, amount)
