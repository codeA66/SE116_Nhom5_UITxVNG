class_name ZoneGate
extends Node3D
## Cổng sang một khu ở khu trung tâm. Mở khi khu đã có scene và mọi điều kiện thỏa (chìa, phá khu trước...).
## Chưa mở: cổng dịch chuyển tắt, vách chặn bật, bảng chữ ghi lý do. Nghe GameState đổi tiến trình để tự mở,
## không kiểm tra mỗi frame.
## Hai mức: "mở" (điều kiện thường thỏa -> phát opened, khu thức dậy) và "vào được" (thêm điều kiện check_on_entry như
## mật khẩu -> mới tắt vách chặn, bật dịch chuyển).

## Phát khi cổng chuyển từ khóa sang mở (hiệu ứng / âm thanh mở cổng nối vào đây)
signal opened

@export var zone: ZoneData
@export var conditions: Array[UnlockCondition] = []
## Chữ khi khu đích chưa có scene
@export var not_ready_hint: String = "Chưa mở"

var _open: bool = false
var _enterable: bool = false
var _player_near: bool = false

@onready var _portal: Portal = $Portal
@onready var _blocker: CollisionShape3D = $Blocker/CollisionShape3D
@onready var _label: Label3D = $Label
@onready var _watcher: ProgressWatcher = $ProgressWatcher
## Vùng tới gần cổng: player bước vào thì tải ngầm khu bên kia. Cổng nào không có node này thì không tải ngầm
@onready var _prefetch_area: Area3D = get_node_or_null(^"PrefetchArea") as Area3D


func _ready() -> void:
	if zone == null:
		push_error("%s: chưa gán ZoneData" % get_path())
		return
	_watcher.changed.connect(_refresh)
	_portal.target_zone = zone.scene_path
	_portal.target_portal_id = zone.arrival_id
	_portal.apply_visual_style(zone.gate_style)
	_portal.entry_open_changed.connect(_on_portal_entry_changed)
	if _prefetch_area:
		_prefetch_area.body_entered.connect(_on_player_near_changed.bind(true))
		_prefetch_area.body_exited.connect(_on_player_near_changed.bind(false))
	_apply(_compute_open(), true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and zone != null:
		_refresh_label()


func is_open() -> bool:
	return _open


## Đã mở và đủ cả điều kiện lúc vào (mật khẩu...): vách chặn tắt, dịch chuyển bật
func is_enterable() -> bool:
	return _enterable


## Tính lại điều kiện ngay (điều kiện không nằm trong tiến trình save, ví dụ mật khẩu nhớ theo máy, gọi sau khi đổi)
func refresh() -> void:
	_refresh()


func _refresh() -> void:
	if zone:
		_apply(_compute_open(), false)


func _compute_open() -> bool:
	return zone.has_scene() and UnlockCondition.all_met_of(conditions, false)


func _apply(open: bool, initial: bool) -> void:
	var was_open := _open
	_open = open
	_enterable = open and UnlockCondition.all_met_of(conditions, true)
	_portal.set_active(_enterable)
	# Vách chặn theo cổng chứ không theo _enterable: cổng còn diễn cảnh mở thì vẫn chặn, kẻo player lọt qua rơi xuống hố
	_on_portal_entry_changed(_portal.is_entry_open())
	_refresh_label()
	_label.modulate = zone.color
	if open and not was_open and not initial:
		opened.emit()
	_prefetch_if_near()


func _refresh_label() -> void:
	var hint := ""
	if not _enterable:
		hint = not_ready_hint if not zone.has_scene() else UnlockCondition.first_hint(conditions)
	var zone_name: String = tr(zone.display_name)
	_label.text = zone_name if hint.is_empty() else "%s\n%s" % [zone_name, tr(hint)]


func _on_portal_entry_changed(open: bool) -> void:
	_blocker.set_deferred(&"disabled", open)


func _on_player_near_changed(_body: Node3D, near: bool) -> void:
	_player_near = near
	_prefetch_if_near()


func _prefetch_if_near() -> void:
	if _player_near and _enterable:
		SceneManager.prefetch_only(zone.scene_path)
