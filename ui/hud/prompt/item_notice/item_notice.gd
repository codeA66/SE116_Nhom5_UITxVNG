class_name ItemNotice
extends Control
## Banner "Nhận được" ở trên màn hình khi người chơi nhặt / nhận một vật (bùa, sau này vật phẩm khác).
## Nghe GameState.item_received, nên vật mới chỉ cần gọi GameState.announce_item(), không sửa file này.
## Banner cần dòng tiêu đề khác (trang Sổ Quái Vật mới...) gọi GameState.announce_notice().
## Hiệu ứng mực: một vệt bút quét từ trái sang làm nền, chữ hiện sau, con dấu son đóng xuống cuối dòng;
## lúc ẩn vệt bút rút về phía đầu bút như nhấc bút lên.
## Nhận vật mới lúc banner đang hiện thì thay ngay (hoặc xếp hàng nếu tắt replace_current). Hiệu năng: không có _process, chỉ chạy tween khi đang hiện.

## Banner vừa hiện / vừa ẩn hẳn (âm thanh, hiệu ứng nối vào đây)
signal shown(display_name: String)
signal hidden_done

@export var header_text: String = "NHẬN ĐƯỢC"
## Thời gian banner đứng yên trên màn hình (s)
@export_range(0.2, 10.0, 0.1) var hold_time: float = 2.6
## Chữ hiện dần (s), bắt đầu khi vệt bút đã quét được text_delay phần
@export_range(0.05, 2.0, 0.05) var fade_in_time: float = 0.25
@export_range(0.05, 2.0, 0.05) var fade_out_time: float = 0.45
## Banner trượt từ trên xuống bấy nhiêu pixel lúc hiện
@export var slide_distance: float = 12.0
## Nhận vật mới khi banner đang hiện: bật = thay ngay bằng vật mới (nhặt liền nhiều bùa không phải chờ);
## tắt = xếp hàng hiện lần lượt
@export var replace_current: bool = true

@export_group("Giấy mực")
@export var skin: UiSkin = preload("res://resources/ui/skins/ink_night.tres")
## Vệt bút làm nền (để trống = vệt đen của skin)
@export var stroke_texture: Texture2D
## Màu vệt bút (nhân với màu ảnh)
@export var stroke_tint: Color = Color(0.24, 0.23, 0.22, 0.97)
@export var header_color: Color = Color("bdb7aa")
@export var name_color: Color = Color("ece6d6")
## Thời gian vệt bút quét vào / rút đi (s)
@export_range(0.05, 2.0, 0.01) var stroke_in_time: float = 0.32
@export_range(0.05, 2.0, 0.01) var stroke_out_time: float = 0.4
@export_range(0.0, 1.0, 0.05) var text_delay: float = 0.45
## Con dấu son: bắt đầu to gấp bấy nhiêu lần rồi đập xuống
@export var seal_lift: float = 1.9
@export_range(0.01, 1.0, 0.01) var seal_time: float = 0.14

var _queue: Array[Dictionary] = []
var _busy: bool = false
var _holding: bool = false
var _rest_y: float = 0.0
## Vị trí đứng yên chỉ đúng sau khi khung đã xếp chỗ: đọc ở lần hiện đầu tiên
var _rest_known: bool = false
var _tween: Tween

@onready var _panel: Control = %Panel
@onready var _stroke: InkStroke = %Stroke
@onready var _box: Control = %Box
@onready var _header: Label = %Header
@onready var _icon: TextureRect = %Icon
@onready var _name: Label = %Name
@onready var _seal: Control = %Seal


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = skin.panel_theme(true)
	_header.text = header_text
	_header.add_theme_color_override(&"font_color", header_color)
	_name.add_theme_color_override(&"font_color", name_color)
	_stroke.texture = stroke_texture if stroke_texture else skin.hover_swipe
	_stroke.tint = stroke_tint
	_seal.resized.connect(func() -> void: _seal.pivot_offset = _seal.size * 0.5)
	_panel.modulate.a = 0.0
	_panel.visible = false
	GameState.item_received.connect(_on_item_received)
	GameState.notice_announced.connect(_enqueue)


func is_showing() -> bool:
	return _busy


## Tên vật đang hiện (rỗng khi không hiện)
func get_current_name() -> String:
	return _name.text if _busy else ""


func _on_item_received(display_name: String, icon: Texture2D) -> void:
	_enqueue(header_text, display_name, icon)


func _enqueue(header: String, display_name: String, icon: Texture2D) -> void:
	var entry: Dictionary = {"header": header, "name": display_name, "icon": icon}
	# Boss vừa chết: banner nằm đúng chỗ mưa tiền bay, để mưa diễn xong rồi hiện lần lượt
	if LootShower.running(get_tree()) != null:
		_queue.append(entry)
		_release_after_shower()
		return
	if _busy and replace_current:
		_queue.clear()
		_play(entry)
		return
	_queue.append(entry)
	if not _busy:
		_show_next()


func _release_after_shower() -> void:
	if _holding:
		return
	_holding = true
	await LootShower.when_done(get_tree())
	_holding = false
	if not _busy:
		_show_next()


func _show_next() -> void:
	if _queue.is_empty():
		_busy = false
		_panel.visible = false
		hidden_done.emit()
		return
	_play(_queue.pop_front())


## Hiện một vật từ đầu (vệt bút quét vào, chữ hiện, đóng dấu, đứng yên, bút rút đi); đang hiện vật khác thì cắt ngang
func _play(entry: Dictionary) -> void:
	_busy = true
	_header.text = entry.header
	_name.text = entry.name
	_icon.texture = entry.icon
	_icon.visible = entry.icon != null
	_panel.visible = true
	_panel.modulate.a = 1.0
	if not _rest_known:
		_rest_y = _panel.position.y
		_rest_known = true
	_panel.position.y = _rest_y - slide_distance
	_stroke.head = 0.0
	_stroke.tail = 0.0
	_box.modulate.a = 0.0
	_seal.modulate.a = 0.0
	_seal.scale = Vector2.ONE * seal_lift
	if _tween:
		_tween.kill()
	var text_at: float = stroke_in_time * text_delay
	var stamp_at: float = maxf(stroke_in_time, text_at + fade_in_time * 0.5)
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_stroke, ^"head", 1.0, stroke_in_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_panel, ^"position:y", _rest_y, stroke_in_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_box, ^"modulate:a", 1.0, fade_in_time).set_delay(text_at)
	_tween.tween_property(_seal, ^"modulate:a", 1.0, seal_time * 0.5).set_delay(stamp_at)
	_tween.tween_property(_seal, ^"scale", Vector2.ONE, seal_time).set_delay(stamp_at) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var leave_at: float = stamp_at + seal_time + hold_time
	_tween.tween_property(_box, ^"modulate:a", 0.0, fade_out_time * 0.6).set_delay(leave_at)
	_tween.tween_property(_seal, ^"modulate:a", 0.0, fade_out_time * 0.6).set_delay(leave_at)
	_tween.tween_property(_stroke, ^"tail", 1.0, stroke_out_time).set_delay(leave_at) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_property(_panel, ^"modulate:a", 0.0, fade_out_time).set_delay(leave_at)
	_tween.chain().tween_callback(_show_next)
	shown.emit(entry.name)
