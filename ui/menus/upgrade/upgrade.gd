class_name UpgradeMenu
extends CanvasLayer
## Lò Luyện: danh sách nâng cấp bên trái, thẻ chi tiết bên phải, chừa giữa màn cho NPC bán hàng (không che).
## Mua bằng cách giữ phím hold_action (hoặc giữ chuột lên nút Luyện) đủ hold_time; nhả sớm thì huỷ, không cần hộp xác nhận.
## Màn giữ quyền tạm dừng và trả lại điều khiển khi đóng.

## Màn vừa đóng (NPC mở màn này dùng để nói lời tạm biệt)
signal closed
## Vừa luyện xong một cấp (NPC, âm thanh, hiệu ứng thế giới có thể bắt)
signal purchased(data: UpgradeData, new_level: int)

const ROW: PackedScene = preload("res://ui/menus/upgrade/upgrade_row.tscn")
const Style = preload("res://ui/menus/upgrade/upgrade_style.gd")
const RING_POINTS: int = 48

@export_group("Giấy mực")
@export var style: Style = preload("res://resources/ui/skins/upgrade.tres")

@export_group("Kết quả luyện")
@export_range(0.0, 1.0, 0.01) var purchase_fx_time: float = 0.30
@export_range(0.0, 2.0, 0.01) var result_hold_time: float = 0.65
## Con số mới phóng to bao nhiêu lúc vừa luyện xong
@export_range(1.0, 1.6, 0.01) var result_pop_scale: float = 1.18

@export_group("Giữ để luyện")
## Phím giữ để mua (tên action trong Input Map)
@export var hold_action: StringName = &"interact"
## Thời gian giữ đủ để mua (giây)
@export_range(0.1, 2.0, 0.05) var hold_time: float = 0.6
## Nhả sớm: vòng ngọc rút về nhanh gấp bao nhiêu lần lúc đầy
@export_range(1.0, 8.0, 0.5) var hold_release_speed: float = 3.0

@export_group("Lời người bán")
## Thiếu tiền; {missing} = số Ngọc Hồn còn thiếu
@export_multiline var shortage_line: String = "Ngọc Hồn chưa đủ. Mang thêm {missing} viên rồi quay lại."
## Đầy cấp, dùng khi UpgradeData không có maxed_flavor riêng
@export_multiline var maxed_line: String = "Thứ này ta đã luyện đến tận cùng rồi."
## Giao dịch bị GameState từ chối giữa chừng (số dư đổi, đang lưu...)
@export_multiline var failed_line: String = "Lò chưa nhận. Thử lại một lần nữa."
## Chọn món khác khi đang phải luyện required_upgrade; {upgrade} = tên món phải luyện
@export_multiline var required_line: String = "Luyện {upgrade} trước đã."

## Món phải luyện trước (bài học ở Bãi Tập): được chọn sẵn, viền sáng, các món khác tạm khoá tới khi có cấp 1.
## null = chọn tự do. Đặt trước khi gọi open()
var required_upgrade: UpgradeData

@export_group("Âm thanh")
@export var sound_open: AudioStream = preload("res://assets/audio/sfx/system/ui_overlay/ui_inventory_open.ogg")
@export var sound_close: AudioStream = preload("res://assets/audio/sfx/system/ui_overlay/ui_inventory_close.ogg")
@export var sound_hover: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_hover.ogg")
@export var sound_select: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_tab_switch.ogg")
@export var sound_hold_start: AudioStream = preload("res://assets/audio/sfx/system/ui_settings/ui_choose_option.ogg")
@export var sound_refusal: AudioStream = preload("res://assets/audio/sfx/system/ui_core/ui_error_locked.ogg")

var _skin: UiSkin
var _left_origin: float
var _right_origin: float
var _entrance: Tween
var _turn: Tween
var _refusal: Tween
var _guide: Tween
var _guide_pulse: float = -1.0
var _player: Player
var _mouse_mode: Input.MouseMode
var _controls_were_enabled: bool = true
var _rows: Array[UpgradeRow] = []
var _selected: UpgradeData
var _purchase_result: PackedStringArray
var _purchase_tween: Tween
var _pop_tween: Tween
var _feedback_row: UpgradeRow
var _holding: bool = false
var _hold_progress: float = 0.0
# Mỗi mục chân màn: [chữ trước phím, ô phím, chữ sau phím]; dựng một lần, chỉ đổi chữ khi đổi phím / ngôn ngữ
var _footer_prefixes: Array[Label] = []
var _footer_keys: Array[KeyGlyph] = []
var _footer_labels: Array[Label] = []
var _ui_sfx: AudioStreamPlayer
var _suppress_select_sfx: bool = false

@onready var _frame: Control = $Frame
@onready var _list: InkPanel = $Frame/List
@onready var _detail: InkPanel = $Frame/Detail
@onready var _content: VBoxContainer = $Frame/Detail/Content
@onready var _stamp: InkPanel = $Frame/Detail/Content/Disc/DetailIcon/Stamp
@onready var _heading: Control = $Frame/Heading
@onready var _landscape: Control = $Frame/Landscape
@onready var _title_rule: InkPanel = $Frame/TitleRule
@onready var _rows_box: VBoxContainer = %Rows
@onready var _jade_delta: Label = %JadeDelta
@onready var _footer: HBoxContainer = %Footer
@onready var _status: Label = %Status
@onready var _close: InkButton = %Close
@onready var _buy: InkButton = %Buy
@onready var _hold_ring: Control = %HoldRing
@onready var _hold_key: Label = %HoldKey
@onready var _detail_title: Label = %DetailTitle
@onready var _detail_icon: TextureRect = %DetailIcon
@onready var _effect: Label = %Effect
@onready var _flavor: Label = %Flavor
@onready var _numbers: HBoxContainer = %Numbers
@onready var _preview_value: Label = %PreviewValue
@onready var _preview_arrow: Control = %PreviewArrow
@onready var _next_value: Label = %NextValue
@onready var _preview_unit: Label = %PreviewUnit
@onready var _preview_level: Label = %PreviewLevel
@onready var _price: Label = %Price
@onready var _purchase_sound: AudioStreamPlayer = %PurchaseSound


func _ready() -> void:
	_apply_style()
	_ui_sfx = AudioStreamPlayer.new()
	_ui_sfx.name = "UiSfx"
	_ui_sfx.bus = &"SFX"
	_ui_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_ui_sfx)
	for data: UpgradeData in GameState.get_upgrades():
		var row: UpgradeRow = ROW.instantiate() as UpgradeRow
		_rows_box.add_child(row)
		row.setup(data, style)
		row.selected.connect(_select)
		row.mouse_entered.connect(_on_row_hover.bind(row))
		_rows.append(row)
	_close.pressed.connect(close)
	_close.mouse_entered.connect(_on_button_hover)
	_buy.button_down.connect(_begin_hold)
	_buy.button_up.connect(_end_hold)
	_buy.mouse_entered.connect(func() -> void:
		if visible and not _buy.disabled:
			_play_ui_sfx(sound_hover))
	_hold_ring.draw.connect(_draw_hold_ring)
	GameState.currency_changed.connect(_on_currency_changed)
	GameState.upgrade_changed.connect(_on_upgrade_changed)
	GameState.progress_replaced.connect(_refresh)
	Settings.bindings_changed.connect(_refresh_hints)
	# Chạm màn / tay cầm / bàn phím lúc đang mở: đổi gợi ý phím tương ứng
	TouchControls.mode_changed.connect(_refresh_hints.unbind(1))
	GamepadControls.mode_changed.connect(_refresh_hints.unbind(1))
	set_process_input(false)
	# Chỉ chạy _process khi vòng ngọc đang đầy hoặc đang rút về
	set_process(false)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action(hold_action) and not event.is_echo():
		get_viewport().set_input_as_handled()
		if event.is_pressed():
			_begin_hold()
		else:
			_end_hold()
	elif event.is_action_pressed(&"move_forward"):
		get_viewport().set_input_as_handled()
		_step_selection(-1)
	elif event.is_action_pressed(&"move_back"):
		get_viewport().set_input_as_handled()
		_step_selection(1)
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _holding:
		_hold_progress = minf(1.0, _hold_progress + delta / hold_time)
		if _hold_progress >= 1.0:
			_holding = false
			_hold_progress = 0.0
			purchase_selected()
	else:
		_hold_progress = maxf(0.0, _hold_progress - delta * hold_release_speed / hold_time)
	_hold_ring.queue_redraw()
	_content.queue_redraw()
	if not _holding and _hold_progress <= 0.0:
		set_process(false)


func _exit_tree() -> void:
	_release_controls()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and visible:
		_refresh_hints()
		_status.hide()
		_refresh()


## allow_locked_controls: NPC đã khoá điều khiển cáo lúc nói chuyện thì vẫn cho mở
func open(player: Player, allow_locked_controls: bool = false) -> bool:
	if visible or player == null or get_tree().paused or SceneManager.is_busy():
		return false
	if not allow_locked_controls and not player.controls_enabled:
		return false
	_player = player
	_controls_were_enabled = player.controls_enabled
	_mouse_mode = Input.mouse_mode
	player.set_controls_enabled(false)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	set_process_input(true)
	_status.hide()
	if _is_guiding():
		_selected = required_upgrade
	elif _selected == null and not _rows.is_empty():
		_selected = _rows[0].data
	_refresh_hints()
	_refresh()
	_suppress_select_sfx = true
	_focus_selected()
	_suppress_select_sfx = false
	_open_paper()
	_play_ui_sfx(sound_open)
	_update_guide()
	return true


func close() -> void:
	if not visible:
		return
	_play_ui_sfx(sound_close)
	hide()
	_stop_motion()
	_stop_guide()
	set_process_input(false)
	_cancel_hold()
	_status.hide()
	_clear_purchase_feedback()
	_release_controls()
	closed.emit()


## Luyện cấp kế của món đang chọn ngay (giữ phím / chuột đủ lâu sẽ gọi hàm này). Trả true nếu đã mua.
func purchase_selected() -> bool:
	var data: UpgradeData = _selected
	if not visible or data == null:
		return false
	if _is_locked(data) or not GameState.can_buy_upgrade(data):
		_show_refusal(data)
		return false
	var cost: int = GameState.get_next_cost(data)
	var level: int = GameState.get_upgrade_level(data)
	var before: String = _get_preview(level, level)[0]
	if not GameState.buy_upgrade(data):
		_status.text = failed_line
		_play_refusal()
		return false
	var new_level: int = GameState.get_upgrade_level(data)
	var after: String = _get_preview(new_level, new_level)[0]
	_status.hide()
	# Cập nhật hàng trước để hàng biết cấp mới, rồi mới chạy hiệu ứng hạt ngọc và hiện kết quả
	_refresh()
	_play_purchase_feedback(cost, PackedStringArray([before, after]))
	_refresh_detail()
	_update_guide()
	if _purchase_sound.stream:
		_purchase_sound.play()
	purchased.emit(data, new_level)
	return true


func _apply_style() -> void:
	_skin = style.dark_skin()
	_left_origin = _list.offset_left
	_right_origin = _detail.offset_left
	_frame.theme = _skin.base_theme
	$Frame/Shade.color = Color(_skin.night, style.shade)
	$Frame/Currency.theme = _skin.base_theme
	for panel: InkPanel in [_list, _detail, _title_rule, _stamp, $Frame/Detail/Content/DetailRule]:
		panel.skin = _skin
	for button: InkButton in [_close, _buy]:
		button.skin = _skin
		button.theme = _skin.panel_theme(true)
		button.focus_mode = Control.FOCUS_NONE
	for label: Label in [_status, _jade_delta]:
		label.add_theme_color_override(&"font_color", style.warning)
	_preview_level.add_theme_color_override(&"font_color", style.secondary)
	_preview_arrow.draw.connect(_draw_arrow)
	_next_value.add_theme_color_override(&"font_color", Color.WHITE)
	_set_result_accent(0.0)
	_landscape.draw.connect(_draw_band.bind(_landscape, 0.0))
	_heading.draw.connect(_draw_band.bind(_heading, 1.0))
	_content.draw.connect(_draw_charge)
	_content.draw.connect(_draw_buy_guide)
	# Cùng một vệt son cho cả phím và chuột, giữ đường viền từ theme.
	_buy.add_theme_stylebox_override(&"pressed", _buy.get_theme_stylebox(&"normal"))


func _draw_arrow() -> void:
	# Lora không có U+2192, vẽ nét chuyển cấp để Web không cần font hệ thống.
	var mid: Vector2 = _preview_arrow.size * 0.5
	var tip: Vector2 = Vector2(_preview_arrow.size.x, mid.y)
	_preview_arrow.draw_texture_rect(_skin.edge, Rect2(0, mid.y - _skin.edge_height * 0.5,
		tip.x, _skin.edge_height), false, style.jade)
	_preview_arrow.draw_line(tip, tip + Vector2(-mid.y, mid.y), style.jade, _skin.outline_width, true)
	_preview_arrow.draw_line(tip, tip - Vector2.ONE * mid.y, style.jade, _skin.outline_width, true)


func _draw_band(band: Control, edge: float) -> void:
	# Phủ phần thoại còn nằm dưới màn tạm dừng, giữ vùng nhìn vào NPC.
	var bounds: Rect2 = Rect2(Vector2.ZERO, band.size)
	band.draw_style_box(_skin.paper_box(true), bounds)
	if _skin.landscape:
		var image: Vector2 = _skin.landscape.get_size()
		var extent: Vector2 = bounds.size / maxf(bounds.size.x / image.x, bounds.size.y / image.y)
		band.draw_texture_rect_region(_skin.landscape, bounds,
			Rect2((image - extent) * Vector2(0.5, 0.5 * (1.0 - edge)), extent), Color(Color.WHITE, _skin.landscape_opacity))
	var y: float = (bounds.size.y - _skin.edge_height) * edge
	band.draw_texture_rect(_skin.edge, Rect2(0, y, bounds.size.x, _skin.edge_height),
		false, Color(_skin.light, style.border))


func _open_paper() -> void:
	_entrance = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_entrance.tween_property(_frame, ^"modulate:a", 1.0, style.open_time).from(0.0)
	_entrance.tween_property(_title_rule, ^"reveal", 1.0, style.open_time).from(0.0)
	_entrance.tween_method(_set_drift, _skin.exit_distance, 0.0, style.open_time)


func _set_drift(distance: float) -> void:
	_list.position.x = _left_origin - distance
	_detail.position.x = _frame.size.x + _right_origin + distance


func _play_refusal() -> void:
	_play_ui_sfx(sound_refusal)
	_flavor.hide()
	_status.show()
	if _refusal:
		_refusal.kill()
	_refusal = create_tween()
	_refusal.tween_property(_price, ^"position:x", -style.recoil, _skin.press_time).from(style.recoil)
	_refusal.tween_property(_price, ^"position:x", 0.0, _skin.return_time).set_trans(Tween.TRANS_BACK)


func _stop_motion() -> void:
	for motion: Tween in [_entrance, _turn, _refusal]:
		if motion:
			motion.kill()
	_set_drift(0.0)
	_content.modulate.a = 1.0
	_flavor.modulate.a = 1.0
	_detail_icon.scale = Vector2.ONE
	_price.position.x = 0.0


func _begin_hold() -> void:
	if not visible or _selected == null or _holding:
		return
	if _is_locked(_selected) or not GameState.can_buy_upgrade(_selected):
		_show_refusal(_selected)
		return
	_status.hide()
	_flavor.visible = not _flavor.text.is_empty()
	_holding = true
	_play_ui_sfx(sound_hold_start)
	set_process(true)


func _end_hold() -> void:
	# Nhả sớm: vòng ngọc tự rút về trong _process
	_holding = false


func _cancel_hold() -> void:
	_holding = false
	_hold_progress = 0.0
	set_process(false)
	_hold_ring.queue_redraw()
	_content.queue_redraw()


func _show_refusal(data: UpgradeData) -> void:
	var cost: int = GameState.get_next_cost(data)
	if _is_locked(data):
		_status.text = tr(required_line).format({"upgrade": tr(required_upgrade.display_name)})
	elif cost < 0:
		_status.text = data.maxed_flavor if not data.maxed_flavor.is_empty() else maxed_line
	else:
		var missing: int = cost - GameState.get_currency(GameState.UPGRADE_CURRENCY)
		# Đủ tiền mà vẫn bị từ chối = GameState đang khoá một giao dịch khác
		_status.text = tr(shortage_line).format({"missing": missing}) if missing > 0 else failed_line
	_play_refusal()


func _is_guiding() -> bool:
	return required_upgrade != null and GameState.get_upgrade_level(required_upgrade) == 0


func _is_locked(data: UpgradeData) -> bool:
	return _is_guiding() and data != required_upgrade


func _update_guide() -> void:
	_stop_guide()
	if not _is_guiding():
		return
	for row: UpgradeRow in _rows:
		row.set_locked(_is_locked(row.data))
	_guide = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_guide.tween_method(_set_guide_pulse, 0.0, 1.0, style.guide_period * 0.5)
	_guide.tween_method(_set_guide_pulse, 1.0, 0.0, style.guide_period * 0.5)


func _stop_guide() -> void:
	if _guide:
		_guide.kill()
		_guide = null
	_set_guide_pulse(-1.0)
	for row: UpgradeRow in _rows:
		row.set_locked(false)


func _set_guide_pulse(pulse: float) -> void:
	_guide_pulse = pulse
	for row: UpgradeRow in _rows:
		if row.data == required_upgrade:
			row.set_guide(pulse)
	_content.queue_redraw()


func _draw_buy_guide() -> void:
	if _guide_pulse >= 0.0 and _selected == required_upgrade:
		style.draw_guide(_content, Rect2(_buy.position, _buy.size), _guide_pulse)


func _draw_charge() -> void:
	if _hold_progress <= 0.0 or not _hold_ring.visible:
		return
	var fraction: Vector2 = Vector2(_hold_progress, 1.0)
	_content.draw_texture_rect_region(_skin.swipe, Rect2(_buy.position, _buy.size * fraction),
		Rect2(Vector2.ZERO, _skin.swipe.get_size() * fraction))


func _draw_hold_ring() -> void:
	var center: Vector2 = _hold_ring.size * 0.5
	var radius: float = minf(center.x, center.y) - style.ring_width
	_hold_ring.draw_arc(center, radius, 0.0, TAU, RING_POINTS,
		Color(_skin.light, style.track_alpha), style.ring_width, true)
	if _hold_progress <= 0.0:
		return
	var angle: float = -PI * 0.5 + TAU * _hold_progress
	_hold_ring.draw_arc(center, radius, -PI * 0.5, angle, RING_POINTS, style.jade, style.ring_width, true)
	_hold_ring.draw_circle(center + Vector2.from_angle(angle) * radius, style.ring_width, _skin.light, true, -1.0, true)
	# Dòng mực dưới chữ vẫn thấy rõ khi ngón tay che vòng giữ.
	var width: float = _buy.size.x * _hold_progress
	var at: Vector2 = Vector2(0, _buy.size.y - _skin.edge_height) - _hold_ring.position
	var src: Vector2 = _skin.underline.get_size() * Vector2(_hold_progress, 1.0)
	_hold_ring.draw_texture_rect_region(_skin.underline, Rect2(at, Vector2(width, _skin.edge_height)),
		Rect2(Vector2.ZERO, src), style.jade)


func _release_controls() -> void:
	if _player == null:
		return
	get_tree().paused = false
	Input.mouse_mode = _mouse_mode
	if is_instance_valid(_player) and _player.is_inside_tree():
		# Trả đúng trạng thái lúc mở: mở từ NPC thì NPC tự trả điều khiển khi hết buổi nói chuyện
		_player.set_controls_enabled(_controls_were_enabled)
	_player = null


func _play_purchase_feedback(cost: int, result: PackedStringArray) -> void:
	_clear_purchase_feedback()
	_purchase_result = result
	_jade_delta.text = "−%d" % cost
	_jade_delta.offset_right = $Frame/Currency.offset_right - $Frame/Currency.get_combined_minimum_size().x - style.key_gap
	_jade_delta.modulate.a = 1.0
	_jade_delta.visible = cost > 0
	for row: UpgradeRow in _rows:
		if row.data == _selected:
			_feedback_row = row
			row.play_purchase_feedback(purchase_fx_time)
			break
	_numbers.pivot_offset = _numbers.size * 0.5
	_numbers.scale = Vector2.ONE * result_pop_scale
	_stamp.show()
	_stamp.pivot_offset = _stamp.size * 0.5
	_stamp.scale = Vector2.ONE * _skin.stamp_scale
	_stamp.modulate.a = 1.0
	_pop_tween = create_tween().set_parallel()
	_pop_tween.tween_property(_stamp, ^"scale", Vector2.ONE, purchase_fx_time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop_tween.tween_property(_numbers, ^"scale", Vector2.ONE, purchase_fx_time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_purchase_tween = create_tween()
	_purchase_tween.tween_interval(purchase_fx_time * 0.24)
	_purchase_tween.tween_method(_set_result_accent, 0.0, 1.0, purchase_fx_time * 0.76).set_trans(Tween.TRANS_SINE)
	_purchase_tween.tween_interval(result_hold_time)
	_purchase_tween.tween_property(_jade_delta, ^"modulate:a", 0.0, purchase_fx_time * 0.25)
	if GameState.get_next_cost(_selected) >= 0:
		_purchase_tween.parallel().tween_property(_stamp, ^"modulate:a", 0.0, purchase_fx_time * 0.25)
	_purchase_tween.tween_callback(_finish_purchase_feedback)


func _set_result_accent(amount: float) -> void:
	_next_value.self_modulate = style.jade.lerp(_skin.selected, amount)


func _finish_purchase_feedback() -> void:
	_clear_purchase_feedback()
	_refresh_detail()


func _clear_purchase_feedback() -> void:
	if _purchase_tween and _purchase_tween.is_valid():
		_purchase_tween.kill()
	if _pop_tween and _pop_tween.is_valid():
		_pop_tween.kill()
	_numbers.scale = Vector2.ONE
	if _feedback_row:
		_feedback_row.clear_purchase_feedback()
		_feedback_row = null
	_purchase_result.clear()
	_jade_delta.hide()
	_stamp.hide()
	_set_result_accent(0.0)


func _focus_selected() -> void:
	for row: UpgradeRow in _rows:
		if row.data == _selected:
			row.grab_focus()
			return


func _step_selection(direction: int) -> void:
	if _rows.is_empty():
		return
	var index: int = 0
	for i: int in _rows.size():
		if _rows[i].data == _selected:
			index = i
			break
	index = clampi(index + direction, 0, _rows.size() - 1)
	# Hàng nhận focus tự báo selected
	_rows[index].grab_focus()


func _refresh() -> void:
	if not visible:
		return
	for row: UpgradeRow in _rows:
		row.refresh(row.data == _selected)
	_refresh_detail()


func _refresh_hints() -> void:
	var hold_key: String = _key_label(hold_action)
	var touch: bool = TouchControls.is_touch_mode()
	# Cảm ứng: chính nút Luyện là chỗ giữ, chữ phím trong nút thành thừa
	_hold_key.text = "" if touch else hold_key
	var entries: Array[PackedStringArray] = _touch_hints() if touch else _key_hints(hold_key)
	while _footer_keys.size() < entries.size():
		_add_footer_entry()
	for i: int in _footer_keys.size():
		# Gợi ý chạm ít mục hơn gợi ý phím: ẩn mục dư
		_footer_keys[i].get_parent().visible = i < entries.size()
		if i >= entries.size():
			continue
		_footer_prefixes[i].text = entries[i][0]
		_footer_prefixes[i].visible = not entries[i][0].is_empty()
		_footer_keys[i].text = entries[i][1]
		_footer_keys[i].visible = not entries[i][1].is_empty()
		_footer_labels[i].text = entries[i][2]


func _key_hints(hold_key: String) -> Array[PackedStringArray]:
	var move_hint: String = "%s / %s" % [_key_label(&"move_forward"), _key_label(&"move_back")]
	if GamepadControls.is_gamepad_mode():
		move_hint = "LS / D-Pad" if GamepadControls.is_dpad_movement_enabled() else "LS"
	return [
		PackedStringArray(["", move_hint, tr("Chọn")]),
		PackedStringArray([tr("Giữ"), hold_key, tr("Luyện")]),
		PackedStringArray(["", _key_label(&"ui_cancel"), tr("Rời đi")]),
	]


## Gợi ý chạm: [chữ trước, ô phím (trống = ẩn), chữ sau]. Không cần gợi ý rời đi: nút "Rời đi" đã hiện sẵn ở góc
func _touch_hints() -> Array[PackedStringArray]:
	return [
		PackedStringArray(["", "", tr("Chạm món: Chọn")]),
		PackedStringArray(["", "", tr("Giữ nút Luyện: Luyện")]),
	]


func _add_footer_entry() -> void:
	var group: HBoxContainer = HBoxContainer.new()
	group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	group.add_theme_constant_override(&"separation", style.key_gap)
	var prefix: Label = _footer_label()
	var key: KeyGlyph = KeyGlyph.new()
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	key.font_size = style.key_size
	key.text_color = _skin.light
	key.fill_color = _skin.night
	key.border_color = Color(_skin.light, style.border)
	var label: Label = _footer_label()
	group.add_child(prefix)
	group.add_child(key)
	group.add_child(label)
	_footer.add_child(group)
	_footer_prefixes.append(prefix)
	_footer_keys.append(key)
	_footer_labels.append(label)


func _footer_label() -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override(&"font_size", style.key_size)
	label.add_theme_color_override(&"font_color", style.secondary)
	return label


func _key_label(action: StringName) -> String:
	if GamepadControls.is_gamepad_mode() and action == &"ui_cancel":
		return GamepadGlyphs.describe(_cancel_joy_event(), GamepadControls.get_controller_family())
	var display: InputEvent = Settings.get_display_event(action)
	if display != null:
		return Settings.describe_event(display)
	if not InputMap.has_action(action):
		return "?"
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey or event is InputEventMouseButton:
			return Settings.describe_event(event)
	return "?"


func _cancel_joy_event() -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = GamepadControls.config.cancel_button
	return ev


func _select(data: UpgradeData) -> void:
	if data == _selected:
		return
	if visible and not _suppress_select_sfx:
		_play_ui_sfx(sound_select)
	_cancel_hold()
	_clear_purchase_feedback()
	_selected = data
	_status.hide()
	if _refusal:
		_refusal.kill()
		_price.position.x = 0.0
	_refresh()
	if _turn:
		_turn.kill()
	_turn = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for item: Control in [_content, _flavor]:
		_turn.tween_property(item, ^"modulate:a", 1.0, style.turn_time).from(style.turn_opacity)
	_detail_icon.pivot_offset = _detail_icon.size * 0.5
	_turn.tween_property(_detail_icon, ^"scale", Vector2.ONE, style.turn_time).from(_skin.press_scale)
	if _is_locked(data):
		_show_refusal(data)


func _refresh_detail() -> void:
	if _selected == null:
		_buy.disabled = true
		return
	var level: int = GameState.get_upgrade_level(_selected)
	var cost: int = GameState.get_next_cost(_selected)
	var maxed: bool = cost < 0
	var next: int = level if maxed else level + 1
	var preview: PackedStringArray = _get_preview(level, next)
	_detail_title.text = _selected.display_name
	_detail_icon.texture = _selected.icon
	_effect.text = _selected.description
	var line: String = _selected.flavor
	if maxed:
		line = _selected.maxed_flavor if not _selected.maxed_flavor.is_empty() else maxed_line
	_flavor.text = "" if line.is_empty() else "“%s”" % tr(line)
	_flavor.visible = not line.is_empty() and not _status.visible
	_preview_unit.text = preview[2]
	var showing_result: bool = not _purchase_result.is_empty()
	var has_comparison: bool = showing_result or next != level
	_preview_value.text = _purchase_result[0] if showing_result else preview[0]
	_preview_arrow.visible = has_comparison
	_next_value.visible = has_comparison
	_next_value.text = _purchase_result[1] if showing_result else preview[1]
	_preview_value.modulate = style.secondary if has_comparison else Color.WHITE
	if showing_result:
		_preview_level.text = tr("Đã luyện · Cấp %d / %d") % [level, _selected.get_max_level()]
	else:
		_preview_level.text = tr("Cấp %d / %d") % [level, _selected.get_max_level()]
	_price.text = "Đã luyện tối đa" if maxed else tr("%d Ngọc Hồn") % cost
	var affordable: bool = not maxed and GameState.can_afford(GameState.UPGRADE_CURRENCY, cost)
	_price.add_theme_color_override(&"font_color", style.jade if affordable or maxed else style.warning)
	# Thiếu tiền vẫn bấm được để người bán nói còn thiếu bao nhiêu; chỉ khoá khi đã đầy cấp
	_buy.disabled = maxed
	_hold_ring.visible = not maxed
	if not showing_result:
		_stamp.visible = maxed
		_stamp.modulate.a = 1.0
		_stamp.scale = Vector2.ONE


func _get_preview(level: int, next: int) -> PackedStringArray:
	var effect: UpgradeEffect = _selected.effect
	if effect is NotchUpgradeEffect:
		var count: int = GameState.get_charm_notches()
		return [str(count), str(count + effect.get_notch_bonus(next) - effect.get_notch_bonus(level)), "Ô khắc bùa"]
	var stat_effect: StatUpgradeEffect = effect as StatUpgradeEffect
	if stat_effect and is_instance_valid(_player):
		var step: int = stat_effect.amount_per_level * (next - level)
		match stat_effect.stat:
			Player.MAX_HEALTH_STAT:
				var health: int = _player.health.max_health
				return [str(health), str(health + step), "Ô máu tối đa"]
			Player.SWORD_DAMAGE_BONUS_STAT:
				return _weapon_preview(WeaponData.Slot.SWORD, step, "Sát thương mỗi nhát", level, next)
			Player.BOW_DAMAGE_BONUS_STAT:
				return _weapon_preview(WeaponData.Slot.BOW, step, "Sát thương mỗi mũi", level, next)
	return [str(level), str(next), _selected.description]


func _weapon_preview(slot: WeaponData.Slot, step: int, unit: String, level: int, next: int) -> PackedStringArray:
	var weapon: WeaponData = GameState.get_weapon_in_slot(slot)
	if weapon == null:
		return [str(level), str(next), _selected.description]
	var bonus: int = _player.get_weapon_damage_stat_bonus(slot)
	return [str(weapon.get_stats(bonus)[0]["value"]), str(weapon.get_stats(bonus + step)[0]["value"]), unit]


func _on_currency_changed(id: StringName, _total: int) -> void:
	if id == GameState.UPGRADE_CURRENCY:
		_refresh()


func _on_upgrade_changed(_data: UpgradeData, _level: int) -> void:
	# Đợi GameState nhả khoá giao dịch trước khi cập nhật nút mua.
	_refresh.call_deferred()


func _on_row_hover(row: UpgradeRow) -> void:
	if visible and is_instance_valid(row) and row.data != _selected:
		_play_ui_sfx(sound_hover)


func _on_button_hover() -> void:
	if visible:
		_play_ui_sfx(sound_hover)


func _play_ui_sfx(stream: AudioStream) -> void:
	if _ui_sfx == null or stream == null:
		return
	_ui_sfx.stream = stream
	_ui_sfx.play()
