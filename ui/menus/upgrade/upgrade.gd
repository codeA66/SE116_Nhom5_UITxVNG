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
const MENU_THEME: Theme = preload("res://ui/theme/menu_theme.tres")
const PREVIEW_INK: Color = Color("#acc8ae")
const JADE_INK: Color = Color("#d1ead4")
const PRICE_READY: Color = Color("#9fd1b2")
const PRICE_SHORT: Color = Color("#8a8a80")
const RING_SOCKET: Color = Color("#2a332c")
const RING_JADE: Color = Color("#9fd1b2")
const RING_WIDTH: float = 3.0
const RING_POINTS: int = 40
## Ô phím ở chân màn: cùng kiểu với chân màn túi đồ
const FOOTER_FONT: int = 15
const FOOTER_KEY_GAP: int = 8
const FOOTER_INK: Color = Color(0.94, 0.91, 0.85)
const FOOTER_DIM: Color = Color(0.69, 0.69, 0.64)
const FOOTER_KEY_FILL: Color = Color(0.0, 0.0, 0.0, 0.45)
const FOOTER_KEY_BORDER: Color = Color(0.69, 0.69, 0.64, 0.7)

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

@onready var _frame: Control = $Frame
@onready var _rows_box: VBoxContainer = %Rows
@onready var _jade_delta: Label = %JadeDelta
@onready var _footer: HBoxContainer = %Footer
@onready var _status: Label = %Status
@onready var _close: Button = %Close
@onready var _buy: Button = %Buy
@onready var _hold_ring: Control = %HoldRing
@onready var _hold_key: Label = %HoldKey
@onready var _detail_title: Label = %DetailTitle
@onready var _detail_icon: TextureRect = %DetailIcon
@onready var _effect: Label = %Effect
@onready var _flavor: Label = %Flavor
@onready var _numbers: HBoxContainer = %Numbers
@onready var _preview_value: Label = %PreviewValue
@onready var _preview_arrow: Label = %PreviewArrow
@onready var _next_value: Label = %NextValue
@onready var _preview_unit: Label = %PreviewUnit
@onready var _preview_level: Label = %PreviewLevel
@onready var _price: Label = %Price
@onready var _purchase_sound: AudioStreamPlayer = %PurchaseSound


func _ready() -> void:
	# Giữ style nút của màn nhưng lấy đúng font và bộ fallback của túi đồ.
	_frame.theme.default_font = MENU_THEME.default_font
	for data: UpgradeData in GameState.get_upgrades():
		var row: UpgradeRow = ROW.instantiate() as UpgradeRow
		_rows_box.add_child(row)
		row.setup(data)
		row.selected.connect(_select)
		_rows.append(row)
	_close.pressed.connect(close)
	_buy.button_down.connect(_begin_hold)
	_buy.button_up.connect(_end_hold)
	_hold_ring.draw.connect(_draw_hold_ring)
	GameState.currency_changed.connect(_on_currency_changed)
	GameState.upgrade_changed.connect(_on_upgrade_changed)
	GameState.progress_replaced.connect(_refresh)
	Settings.bindings_changed.connect(_refresh_hints)
	# Chạm màn / dùng lại bàn phím lúc đang mở: đổi gợi ý phím sang gợi ý chạm và ngược lại
	TouchControls.mode_changed.connect(_refresh_hints.unbind(1))
	set_process_input(false)
	# Chỉ chạy _process khi vòng ngọc đang đầy hoặc đang rút về
	set_process(false)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")):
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
	if not _holding and _hold_progress <= 0.0:
		set_process(false)


func _exit_tree() -> void:
	_release_controls()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and visible:
		_refresh_hints()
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
	if _selected == null and not _rows.is_empty():
		_selected = _rows[0].data
	_refresh_hints()
	_refresh()
	_focus_selected()
	return true


func close() -> void:
	if not visible:
		return
	hide()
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
	if not GameState.can_buy_upgrade(data):
		_show_refusal(data)
		return false
	var cost: int = GameState.get_next_cost(data)
	var level: int = GameState.get_upgrade_level(data)
	var before: String = _get_preview(level, level)[0]
	if not GameState.buy_upgrade(data):
		_status.text = failed_line
		_status.show()
		return false
	var new_level: int = GameState.get_upgrade_level(data)
	var after: String = _get_preview(new_level, new_level)[0]
	_status.hide()
	# Cập nhật hàng trước để hàng biết cấp mới, rồi mới chạy hiệu ứng hạt ngọc và hiện kết quả
	_refresh()
	_play_purchase_feedback(cost, PackedStringArray([before, after]))
	_refresh_detail()
	if _purchase_sound.stream:
		_purchase_sound.play()
	purchased.emit(data, new_level)
	return true


func _begin_hold() -> void:
	if not visible or _selected == null or _holding:
		return
	if not GameState.can_buy_upgrade(_selected):
		_show_refusal(_selected)
		return
	_status.hide()
	_holding = true
	set_process(true)


func _end_hold() -> void:
	# Nhả sớm: vòng ngọc tự rút về trong _process
	_holding = false


func _cancel_hold() -> void:
	_holding = false
	_hold_progress = 0.0
	set_process(false)
	_hold_ring.queue_redraw()


func _show_refusal(data: UpgradeData) -> void:
	var cost: int = GameState.get_next_cost(data)
	if cost < 0:
		_status.text = data.maxed_flavor if not data.maxed_flavor.is_empty() else maxed_line
	else:
		var missing: int = cost - GameState.get_currency(GameState.UPGRADE_CURRENCY)
		# Đủ tiền mà vẫn bị từ chối = GameState đang khoá một giao dịch khác
		_status.text = tr(shortage_line).format({"missing": missing}) if missing > 0 else failed_line
	_status.show()


func _draw_hold_ring() -> void:
	var center: Vector2 = _hold_ring.size * 0.5
	var radius: float = minf(center.x, center.y) - RING_WIDTH
	_hold_ring.draw_arc(center, radius, 0.0, TAU, RING_POINTS, RING_SOCKET, RING_WIDTH, true)
	if _hold_progress > 0.0:
		_hold_ring.draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * _hold_progress,
			RING_POINTS, RING_JADE, RING_WIDTH, true)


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
	_jade_delta.modulate.a = 1.0
	_jade_delta.visible = cost > 0
	for row: UpgradeRow in _rows:
		if row.data == _selected:
			_feedback_row = row
			row.play_purchase_feedback(purchase_fx_time)
			break
	_numbers.pivot_offset = _numbers.size * 0.5
	_numbers.scale = Vector2.ONE * result_pop_scale
	_pop_tween = create_tween()
	_pop_tween.tween_property(_numbers, ^"scale", Vector2.ONE, purchase_fx_time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_purchase_tween = create_tween()
	_purchase_tween.tween_interval(purchase_fx_time * 0.24)
	_purchase_tween.tween_method(_set_result_accent, 0.0, 1.0, purchase_fx_time * 0.76).set_trans(Tween.TRANS_SINE)
	_purchase_tween.tween_interval(result_hold_time)
	_purchase_tween.tween_property(_jade_delta, ^"modulate:a", 0.0, purchase_fx_time * 0.25)
	_purchase_tween.tween_callback(_finish_purchase_feedback)


func _set_result_accent(amount: float) -> void:
	_next_value.self_modulate = PREVIEW_INK.lerp(JADE_INK, amount)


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
	return [
		PackedStringArray(["", "%s / %s" % [_key_label(&"move_forward"), _key_label(&"move_back")], tr("Chọn")]),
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
	group.add_theme_constant_override(&"separation", FOOTER_KEY_GAP)
	var prefix: Label = _footer_label()
	var key: KeyGlyph = KeyGlyph.new()
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	key.font_size = FOOTER_FONT
	key.text_color = FOOTER_INK
	key.fill_color = FOOTER_KEY_FILL
	key.border_color = FOOTER_KEY_BORDER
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
	label.add_theme_font_size_override(&"font_size", FOOTER_FONT)
	label.add_theme_color_override(&"font_color", FOOTER_DIM)
	return label


func _key_label(action: StringName) -> String:
	if not InputMap.has_action(action):
		return "?"
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey or event is InputEventMouseButton:
			return Settings.describe_event(event)
	return "?"


func _select(data: UpgradeData) -> void:
	if data == _selected:
		return
	_cancel_hold()
	_clear_purchase_feedback()
	_selected = data
	_status.hide()
	_refresh()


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
	_flavor.text = "“%s”" % tr(line)
	_flavor.visible = not line.is_empty()
	_preview_unit.text = preview[2]
	var showing_result: bool = not _purchase_result.is_empty()
	var has_comparison: bool = showing_result or next != level
	_preview_value.text = _purchase_result[0] if showing_result else preview[0]
	_preview_arrow.visible = has_comparison
	_next_value.visible = has_comparison
	_next_value.text = _purchase_result[1] if showing_result else preview[1]
	_preview_value.modulate = Color(0.67, 0.66, 0.62) if has_comparison else Color.WHITE
	if showing_result:
		_preview_level.text = tr("Đã luyện · Cấp %d / %d") % [level, _selected.get_max_level()]
	elif has_comparison:
		_preview_level.text = tr("Cấp %d → %d") % [level, next]
	else:
		_preview_level.text = tr("Cấp %d / %d") % [level, _selected.get_max_level()]
	_price.text = "Đã luyện tối đa" if maxed else tr("%d Ngọc Hồn") % cost
	var affordable: bool = not maxed and GameState.can_afford(GameState.UPGRADE_CURRENCY, cost)
	_price.add_theme_color_override(&"font_color", PRICE_READY if affordable else PRICE_SHORT)
	# Thiếu tiền vẫn bấm được để người bán nói còn thiếu bao nhiêu; chỉ khoá khi đã đầy cấp
	_buy.disabled = maxed
	_hold_ring.visible = not maxed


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
