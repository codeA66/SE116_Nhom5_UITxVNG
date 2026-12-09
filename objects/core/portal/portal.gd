@tool
class_name Portal
extends Node3D
## Cổng dịch chuyển: player bước vào là sang khu khác.
## Cổng hai chiều = đặt một Portal ở mỗi khu, trỏ về nhau qua target_portal_id.
## Mỗi cổng có điểm đến riêng (Arrival) đặt trước mặt cổng, để player tới nơi không đứng ngay
## trong cổng rồi bị dịch chuyển ngược lại.
## @tool chỉ để hiện cảnh báo cấu hình trong editor.

## Phát khi cổng bắt đầu / thôi nhận player (sau cảnh mở, khi khóa...). Vách chặn bám theo tín hiệu này
## để không có lúc vách đã tắt mà cổng chưa nhận, player lọt qua rơi xuống hố.
signal entry_open_changed(open: bool)

const FIRE_TINT: Color = Color(1.0, 0.34, 0.12)
const WIND_TINT: Color = Color(0.22, 0.89, 0.75)

## Tên cổng này, duy nhất trong khu; cổng ở khu kia trỏ tới tên này để player xuất hiện tại đây
@export var portal_id: StringName:
	set(value):
		portal_id = value
		update_configuration_warnings()
## Khu đích
@export_file("*.tscn") var target_zone: String:
	set(value):
		target_zone = value
		update_configuration_warnings()
## Tên cổng ở khu đích, player xuất hiện trước cổng đó
@export var target_portal_id: StringName:
	set(value):
		target_portal_id = value
		update_configuration_warnings()
## Alpha bằng 0 dùng màu mặc định của khu đích.
@export var rift_tint: Color = Color.TRANSPARENT
@export_range(0.0, 0.8, 0.01) var pull_distance: float = 0.36
## Hình cổng dùng; để trống = PortalVisual con đầu tiên (mặc định là vết nứt RiftVisual).
## Các PortalVisual con khác bị bỏ lúc chạy game, nên scene kế thừa thay hình chỉ cần thêm hình mới và trỏ vào đây.
@export var visual: PortalVisual

static var _transfer_owner: Portal

var _enabled: bool = true
var _open: bool = false
## Cổng sẵn sàng nhận player (đã mở xong, không khóa); khác _open ở chỗ không tắt lúc đang dịch chuyển
var _entry_ready: bool = false
var _player: Player
var _controls_were_enabled: bool = false
var _controls_locked: bool = false
var _pull: Tween
## Player vừa đổi khu hỏng, còn đứng trong cổng: bỏ qua tới khi bước ra, không thì cổng mở lại là bắt ngay, tải hỏng lặp mãi
var _blocked_body: Node3D

@onready var _trigger: Area3D = $Trigger
@onready var _arrival: SpawnPoint = $Arrival
@onready var _visual: PortalVisual = _resolve_visual()


func _ready() -> void:
	# Phải gán trước khi ZoneRoot tìm điểm xuất hiện; cổng là con của khu nên _ready chạy trước
	_arrival.spawn_id = portal_id
	if Engine.is_editor_hint():
		return
	_trigger.body_entered.connect(_on_body_entered)
	_trigger.body_exited.connect(_on_body_exited)
	_drop_unused_visuals()
	if _visual == null:
		# Cổng dàn cảnh riêng vẫn dùng script này với hình và trạng thái ban đầu của scene đó.
		_enabled = _trigger.monitoring
		_open = _enabled
		_set_entry_ready(_enabled)
		return
	_visual.opened.connect(_on_opened)
	_visual.entry_finished.connect(_finish_travel)
	tree_entered.connect(_on_reentered)
	_sync_availability()


func _exit_tree() -> void:
	if not Engine.is_editor_hint():
		_cancel_travel()
		_blocked_body = null


## Bật / tắt cổng (cổng khóa ở khu trung tâm). Tắt monitoring thay vì ngắt signal: bật lại không cần nối lại
func set_active(active: bool) -> void:
	if _enabled == active:
		return
	_enabled = active
	if not active:
		_blocked_body = null
	if not is_node_ready():
		return
	if _visual == null:
		_open = active
		_trigger.set_deferred(&"monitoring", active)
		_set_entry_ready(active)
		for child: Node in get_children():
			if child is MeshInstance3D:
				(child as MeshInstance3D).visible = active
		return
	if Engine.is_editor_hint():
		_visual.visible = active
		_trigger.set_deferred(&"monitoring", active)
		return
	_cancel_travel()
	_sync_availability()


## Cổng đang nhận player (đã mở xong, không khóa, không đang dịch chuyển)
func is_entry_open() -> bool:
	return _entry_ready


## Kiểu hình theo khu đích (ZoneGate truyền ZoneData.gate_style); hình không hỗ trợ thì bỏ qua
func apply_visual_style(style: Resource) -> void:
	if _visual != null and style != null:
		_visual.apply_style(style)


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = []
	if portal_id.is_empty():
		warnings.append("Chưa đặt Portal Id (tên cổng này).")
	if target_zone.is_empty():
		warnings.append("Chưa chọn Target Zone (scene khu đích).")
	if target_portal_id.is_empty():
		warnings.append("Chưa đặt Target Portal Id (tên cổng ở khu đích).")
	return warnings


func _on_body_entered(body: Node3D) -> void:
	if not _open or not body is Player or body == _blocked_body or SceneManager.is_busy() or is_instance_valid(_transfer_owner):
		return
	if not SceneManager.zone_exists(target_zone):
		return
	if _visual == null:
		SceneManager.change_zone(target_zone, target_portal_id)
		return
	_transfer_owner = self
	_player = body as Player
	_open = false
	_trigger.set_deferred(&"monitoring", false)
	_begin_travel.call_deferred()


func _on_body_exited(body: Node3D) -> void:
	if body == _blocked_body:
		_blocked_body = null


func _on_reentered() -> void:
	# FlagReveal gắn lại cùng node nên _ready không chạy lần hai.
	_open = false
	_trigger.set_deferred(&"monitoring", false)
	_set_entry_ready(false)
	_sync_availability.call_deferred()


func _sync_availability() -> void:
	if not is_inside_tree():
		return
	_visual.configure_tint(_destination_tint())
	if not _enabled:
		_open = false
		_trigger.set_deferred(&"monitoring", false)
		_set_entry_ready(false)
		_visual.set_available(false)
		return
	var zone: ZoneRoot = _get_zone()
	if zone != null and zone.is_combat_ready():
		_open = false
		_trigger.set_deferred(&"monitoring", false)
		_set_entry_ready(false)
		_visual.play_opening()
		return
	_visual.set_available(true)
	_on_opened()


func _destination_tint() -> Color:
	if rift_tint.a > 0.0:
		return rift_tint
	return FIRE_TINT if target_zone.contains("zone_2_fire") else WIND_TINT


func _get_zone() -> ZoneRoot:
	var ancestor: Node = get_parent()
	while ancestor != null:
		if ancestor is ZoneRoot:
			return ancestor as ZoneRoot
		ancestor = ancestor.get_parent()
	return null


func _on_opened() -> void:
	_open = _enabled
	_trigger.set_deferred(&"monitoring", _open)
	_set_entry_ready(_open)


func _set_entry_ready(value: bool) -> void:
	if _entry_ready == value:
		return
	_entry_ready = value
	entry_open_changed.emit(value)


func _resolve_visual() -> PortalVisual:
	if visual != null:
		return visual
	for child: Node in get_children():
		if child is PortalVisual:
			return child as PortalVisual
	return null


func _drop_unused_visuals() -> void:
	# Hình mặc định của portal.tscn (vết nứt) vẫn nằm trong scene kế thừa đã đổi hình; bỏ đi để khỏi chạy và hiện chồng
	for child: Node in get_children():
		if child is PortalVisual and child != _visual:
			remove_child(child)
			child.queue_free()


func _begin_travel() -> void:
	if not _enabled or _transfer_owner != self or not is_instance_valid(_player) or SceneManager.is_busy():
		_cancel_travel()
		if _enabled:
			_on_opened()
		return
	_controls_were_enabled = _player.controls_enabled
	_player.set_controls_enabled(false)
	_controls_locked = true
	# Bỏ quán tính ngang: vách chặn đã tắt, trượt tiếp là player lọt qua cổng rơi khỏi đảo
	_player.velocity = Vector3(0.0, _player.velocity.y, 0.0)
	var duration: float = _visual.play_entry()
	var offset: Vector3 = (global_position - _player.global_position).slide(Vector3.UP)
	var distance: float = minf(offset.length(), pull_distance)
	if distance <= 0.0 or duration <= 0.0:
		return
	var destination: Vector3 = _player.global_position + offset.normalized() * distance
	_pull = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_ignore_time_scale()
	_pull.tween_method(_pull_player, _player.global_position, destination, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _pull_player(pull_position: Vector3) -> void:
	if is_instance_valid(_player):
		_player.move_and_collide((pull_position - _player.global_position).slide(Vector3.UP))


func _finish_travel() -> void:
	var can_travel: bool = _enabled and is_instance_valid(_player) and not SceneManager.is_busy()
	if not can_travel:
		_cancel_travel()
		if _enabled:
			_on_opened()
		return
	# Giữ khoá điều khiển suốt lúc màn tối / màn chờ: trả sớm thì player giữ phím đi xuyên cổng rơi xuống hố.
	# Đổi khu được thì khu mới tạo player mới, cổng này bị giải phóng cùng khu cũ nên kết nối tự mất; hỏng thì
	# _on_travel_failed trả lại. Không await change_zone: khu cũ (gồm cổng này) bị giải phóng giữa chừng.
	if _pull:
		_pull.kill()
		_pull = null
	if not SceneManager.zone_change_failed.is_connected(_on_travel_failed):
		SceneManager.zone_change_failed.connect(_on_travel_failed, CONNECT_ONE_SHOT)
	SceneManager.change_zone(target_zone, target_portal_id)


## Đổi khu hỏng (bản export thiếu file...): khu này vẫn còn, trả điều khiển và mở lại cổng để thử lại
func _on_travel_failed(_zone_path: String) -> void:
	var stuck_player: Player = _player
	_cancel_travel()
	if not _enabled:
		return
	if is_instance_valid(stuck_player):
		_blocked_body = stuck_player
	_visual.set_available(true)
	_on_opened()


func _cancel_travel() -> void:
	if _pull:
		_pull.kill()
		_pull = null
	if _controls_locked and is_instance_valid(_player):
		_player.set_controls_enabled(_controls_were_enabled)
	_controls_locked = false
	_player = null
	if _transfer_owner == self:
		_transfer_owner = null
