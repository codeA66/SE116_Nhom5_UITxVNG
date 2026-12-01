class_name UpgradeMenu
extends CanvasLayer
## Trạm giữ quyền tạm dừng và trả lại điều khiển khi giao diện đóng.

const ROW: PackedScene = preload("res://ui/menus/upgrade/upgrade_row.tscn")
const MENU_THEME: Theme = preload("res://ui/theme/menu_theme.tres")
const PREVIEW_INK: Color = Color("#acc8ae")
const JADE_INK: Color = Color("#d1ead4")

@export_range(0.0, 1.0, 0.01) var purchase_fx_time: float = 0.30
@export_range(0.0, 2.0, 0.01) var result_hold_time: float = 0.65

var _player: Player
var _mouse_mode: Input.MouseMode
var _pending: UpgradeData
var _quoted_cost: int
var _quoted_level: int
var _rows: Array[UpgradeRow] = []
var _selected: UpgradeData
var _purchase_result: PackedStringArray
var _purchase_tween: Tween
var _feedback_row: UpgradeRow

@onready var _layout: CenterContainer = $Backdrop/Center
@onready var _rows_box: VBoxContainer = %Rows
@onready var _balance: Label = %Balance
@onready var _jade_delta: Label = %JadeDelta
@onready var _status: Label = %Status
@onready var _close: Button = %Close
@onready var _buy: Button = %Buy
@onready var _detail_title: Label = %DetailTitle
@onready var _detail_icon: TextureRect = %DetailIcon
@onready var _preview_value: Label = %PreviewValue
@onready var _preview_arrow: Label = %PreviewArrow
@onready var _next_value: Label = %NextValue
@onready var _preview_unit: Label = %PreviewUnit
@onready var _preview_level: Label = %PreviewLevel
@onready var _price: Label = %Price
@onready var _confirmation_layer: ColorRect = %ConfirmationLayer
@onready var _confirmation: PanelContainer = %Confirmation
@onready var _question: Label = %Question
@onready var _remaining: Label = %Remaining
@onready var _cancel: Button = %Cancel
@onready var _confirm: Button = %Confirm


func _ready() -> void:
	# Giữ style nút của trạm nhưng lấy đúng font và bộ fallback của túi đồ.
	_layout.theme.default_font = MENU_THEME.default_font
	for data: UpgradeData in GameState.get_upgrades():
		var row: UpgradeRow = ROW.instantiate() as UpgradeRow
		_rows_box.add_child(row)
		row.setup(data)
		row.selected.connect(_select)
		_rows.append(row)
	_close.pressed.connect(close)
	_buy.pressed.connect(_request_selected)
	_cancel.pressed.connect(cancel_confirmation)
	_confirm.pressed.connect(confirm_purchase)
	_confirmation_layer.resized.connect(_position_confirmation)
	_price.item_rect_changed.connect(_position_confirmation)
	_confirmation.minimum_size_changed.connect(_position_confirmation)
	GameState.currency_changed.connect(_on_currency_changed)
	GameState.upgrade_changed.connect(_on_upgrade_changed)
	GameState.progress_replaced.connect(_refresh)
	set_process_input(false)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and (event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")):
		get_viewport().set_input_as_handled()
		if _pending:
			cancel_confirmation()
		else:
			close()
	elif event is InputEventKey and event.is_action_pressed(&"ui_accept") and get_viewport().gui_get_focus_owner() is UpgradeRow:
		get_viewport().set_input_as_handled()
		_request_selected()


func _exit_tree() -> void:
	_release_controls()


func open(player: Player) -> bool:
	if visible or player == null or not player.controls_enabled or get_tree().paused or SceneManager.is_busy():
		return false
	_player = player
	_mouse_mode = Input.mouse_mode
	player.set_controls_enabled(false)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	set_process_input(true)
	_status.hide()
	if _selected == null and not _rows.is_empty():
		_selected = _rows[0].data
	_refresh()
	_focus_selected()
	return true


func close() -> void:
	if not visible:
		return
	hide()
	set_process_input(false)
	_pending = null
	_confirmation_layer.hide()
	_clear_purchase_feedback()
	_release_controls()


func request_purchase(data: UpgradeData) -> void:
	if not visible or _pending or not GameState.can_buy_upgrade(data):
		return
	_select(data)
	_clear_purchase_feedback()
	_pending = data
	_quoted_cost = GameState.get_next_cost(data)
	_quoted_level = GameState.get_upgrade_level(data)
	_question.text = "Dùng %d ngọc hồn để nâng %s lên cấp %d?" % [
		_quoted_cost, data.display_name.to_lower(), _quoted_level + 1]
	_remaining.text = "Còn lại %d Ngọc Hồn" % (GameState.get_currency(GameState.UPGRADE_CURRENCY) - _quoted_cost)
	_status.hide()
	_refresh_detail()
	_confirmation_layer.show()
	_position_confirmation()
	_cancel.grab_focus()


func cancel_confirmation() -> void:
	if _pending:
		_return_to_catalog(_pending)


func confirm_purchase() -> void:
	if _pending == null:
		return
	var data: UpgradeData = _pending
	var cost: int = _quoted_cost
	var level: int = GameState.get_upgrade_level(data)
	var same_offer: bool = cost == GameState.get_next_cost(data) and _quoted_level == level
	var before: String = _get_preview(level, level)[0]
	_pending = null
	var purchased: bool = same_offer and GameState.buy_upgrade(data)
	if purchased:
		var new_level: int = GameState.get_upgrade_level(data)
		var after: String = _get_preview(new_level, new_level)[0]
		_purchase_result = PackedStringArray([before, after])
	_return_to_catalog(data)
	if purchased:
		_play_purchase_feedback(cost)
	else:
		_status.text = "Giao dịch chưa hoàn tất. Kiểm tra số ngọc và thử lại."
		_status.show()


func _release_controls() -> void:
	if _player == null:
		return
	get_tree().paused = false
	Input.mouse_mode = _mouse_mode
	if is_instance_valid(_player) and _player.is_inside_tree():
		_player.set_controls_enabled(true)
	_player = null


func _return_to_catalog(data: UpgradeData) -> void:
	_pending = null
	_confirmation_layer.hide()
	_selected = data
	_refresh()
	_focus_selected()


func _position_confirmation() -> void:
	if not _confirmation_layer.visible:
		return
	_confirmation.reset_size()
	var price_rect: Rect2 = _price.get_global_rect()
	var buy_rect: Rect2 = _buy.get_global_rect()
	# Giữ cột chọn và giá bên dưới hộp thoại trong tầm nhìn.
	_confirmation.global_position = Vector2(buy_rect.end.x - _confirmation.size.x,
		maxf(0.0, price_rect.position.y - _confirmation.size.y - 12.0))


func _play_purchase_feedback(cost: int) -> void:
	_jade_delta.text = "−%d" % cost
	_jade_delta.modulate.a = 1.0
	_jade_delta.visible = cost > 0
	for row: UpgradeRow in _rows:
		if row.data == _selected:
			_feedback_row = row
			row.play_purchase_feedback(purchase_fx_time)
			break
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
	_close.grab_focus()


func _refresh() -> void:
	if not visible:
		return
	_balance.text = "%d Ngọc Hồn" % GameState.get_currency(GameState.UPGRADE_CURRENCY)
	for row: UpgradeRow in _rows:
		row.refresh(row.data == _selected)
	_refresh_detail()


func _select(data: UpgradeData) -> void:
	if _pending or data == _selected:
		return
	_clear_purchase_feedback()
	_selected = data
	_status.hide()
	_refresh()


func _request_selected() -> void:
	request_purchase(_selected)


func _refresh_detail() -> void:
	if _selected == null:
		_buy.disabled = true
		return
	var level: int = GameState.get_upgrade_level(_selected)
	var cost: int = GameState.get_next_cost(_selected)
	var next: int = level if cost < 0 else level + 1
	var preview: PackedStringArray = _get_preview(level, next)
	_detail_title.text = _selected.display_name
	_detail_icon.texture = _selected.icon
	_preview_unit.text = preview[2]
	var showing_result: bool = not _purchase_result.is_empty()
	var has_comparison: bool = showing_result or next != level
	_preview_value.text = _purchase_result[0] if showing_result else preview[0]
	_preview_arrow.visible = has_comparison
	_next_value.visible = has_comparison
	_next_value.text = _purchase_result[1] if showing_result else preview[1]
	_preview_value.modulate = Color(0.67, 0.66, 0.62) if has_comparison else Color.WHITE
	if showing_result:
		_preview_level.text = "Đã nâng · Cấp %d / %d" % [level, _selected.get_max_level()]
	elif has_comparison:
		_preview_level.text = "Cấp %d → %d" % [level, next]
	else:
		_preview_level.text = "Cấp %d / %d" % [level, _selected.get_max_level()]
	var shortage: int = cost - GameState.get_currency(GameState.UPGRADE_CURRENCY)
	_price.text = "" if cost < 0 else "%d Ngọc Hồn" % cost
	_buy.text = "Tối đa" if cost < 0 else ("Thiếu %d ngọc" % shortage if shortage > 0 else "Nâng cấp")
	_buy.disabled = not GameState.can_buy_upgrade(_selected)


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
