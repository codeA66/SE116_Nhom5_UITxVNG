@tool
class_name Checkpoint
extends Node3D
## Checkpoint: player đi qua là lưu. Chết sẽ hồi sinh tại điểm xuất hiện của checkpoint này.
## Đứng trong vùng chạm (Trigger) cũng là chỗ đổi bùa ở màn Tab, kể cả checkpoint chưa sáng.
## Chỉ một checkpoint sáng tại một thời điểm; hình ảnh do một ShrineVisual (miếu Gió, Lửa...) quản lý.
## @tool chỉ để hiện cảnh báo cấu hình trong editor.

signal summoned

## Tên checkpoint, duy nhất trong khu; cũng là tên điểm xuất hiện khi hồi sinh
@export var checkpoint_id: StringName:
	set(value):
		checkpoint_id = value
		update_configuration_warnings()
## Giữ tương thích với scene cũ; để trống dùng bảng màu WindShrineStyle.
@export var active_material: Material
## Tốc độ xoay của pha lê (độ/giây)
@export var crystal_spin_speed: float = 12.0
## Hình ảnh miếu. Để trống = node con WindShrineVisual (scene checkpoint cũ)
@export var visual: ShrineVisual
## Cờ cần có để miếu xuất hiện. Trống = luôn hiện sẵn
@export var required_flag: StringName
@export_group("Summon")
## Độ sâu miếu trồi lên từ dưới sàn (m)
@export var summon_rise_height: float = 2.2
## Thời gian trồi lên (giây); <= 0 = hiện ngay tại chỗ
@export var summon_duration: float = 0.7
## Bật = tự lưu checkpoint ngay khi gọi lên; tắt = chỉ trồi lên, lưu khi player chạm
@export var activate_on_summon: bool = false

## Player đang đứng trong vùng chạm: đã báo GameState là đang ở chỗ đổi bùa
var _player_inside: bool = false
var _rest_y: float = 0.0
var _summoned: bool = true
var _summon_tween: Tween

@onready var _trigger: Area3D = $Trigger
@onready var _spawn: SpawnPoint = $Spawn
@onready var _visual: ShrineVisual = visual if visual else get_node_or_null(^"WindShrineVisual") as ShrineVisual
@onready var _activate_sound: AudioStreamPlayer3D = get_node_or_null(^"ActivateSound") as AudioStreamPlayer3D


## Nghe GameState chỉ khi đang ở trong cây (vào lại cây thì nối lại)
func _enter_tree() -> void:
	if Engine.is_editor_hint():
		return
	if not GameState.checkpoint_changed.is_connected(_on_checkpoint_changed):
		GameState.checkpoint_changed.connect(_on_checkpoint_changed)
	if not GameState.progress_replaced.is_connected(_on_progress_replaced):
		GameState.progress_replaced.connect(_on_progress_replaced)


func _ready() -> void:
	_rest_y = position.y
	_spawn.spawn_id = checkpoint_id
	set_process(false)
	if Engine.is_editor_hint():
		return
	_trigger.body_entered.connect(_on_body_entered)
	_trigger.body_exited.connect(_on_body_exited)
	_sync_availability(true)
	_update_visual(true)


## Đổi khu / hồi sinh: scene cũ rời cây trước, cuối frame mới bị xoá. Không ngắt tín hiệu thì checkpoint cũ
## (đã ra khỏi cây) vẫn nhận checkpoint_changed khi player chạm checkpoint ở scene mới -> get_tree() = null
func _exit_tree() -> void:
	# @tool: trong editor GameState không chạy script game, không có signal để ngắt
	if Engine.is_editor_hint():
		return
	if GameState.checkpoint_changed.is_connected(_on_checkpoint_changed):
		GameState.checkpoint_changed.disconnect(_on_checkpoint_changed)
	if GameState.progress_replaced.is_connected(_on_progress_replaced):
		GameState.progress_replaced.disconnect(_on_progress_replaced)
	if GameState.progress_changed.is_connected(_on_progress_changed):
		GameState.progress_changed.disconnect(_on_progress_changed)
	if _summon_tween:
		_summon_tween.kill()
	# Đổi khu khi player còn đứng trong: trả lại bộ đếm để không kẹt quyền đổi bùa
	if _player_inside:
		_player_inside = false
		GameState.exit_charm_station()


func _get_configuration_warnings() -> PackedStringArray:
	if checkpoint_id.is_empty():
		return ["Chưa đặt Checkpoint Id (tên checkpoint, duy nhất trong khu)."]
	return []


func is_active() -> bool:
	return GameState.get_checkpoint_zone() == _zone_path() and GameState.get_checkpoint_spawn_id() == checkpoint_id


func is_summoned() -> bool:
	return _summoned


## Player vừa hồi sinh tại checkpoint này (ZoneRoot gọi qua điểm xuất hiện): miếu loé sáng
func play_revive() -> void:
	if _visual:
		_visual.play_revive()
	_play_activate_sound()


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		var was_active: bool = is_active()
		if not _player_inside:
			_player_inside = true
			GameState.enter_charm_station()
		GameState.set_checkpoint(_zone_path(), checkpoint_id)
		if not was_active:
			_play_activate_sound()
		_restore(body)


func _play_activate_sound() -> void:
	if _activate_sound != null and _activate_sound.stream != null:
		_activate_sound.pitch_scale = randf_range(0.97, 1.03)
		_activate_sound.play()


func _on_body_exited(body: Node3D) -> void:
	if body is Player and _player_inside:
		_player_inside = false
		GameState.exit_charm_station()


## Chạm checkpoint (mỗi lần bước vào) là hồi phục toàn bộ. Checkpoint không biết bên trong người chơi:
## chỉ gọi RestoreComponent; không có component thì không hồi
func _restore(body: Node3D) -> void:
	var restore := RestoreComponent.find_on(body)
	if restore == null:
		return
	restore.restore_all()


func _on_checkpoint_changed(_zone: String, _spawn_id: StringName) -> void:
	_update_visual()


func _on_progress_replaced() -> void:
	_sync_availability(true)
	_update_visual(true)


func _is_unlocked() -> bool:
	return required_flag.is_empty() or GameState.has_flag(required_flag) \
		or (not checkpoint_id.is_empty() and GameState.get_checkpoint_spawn_id() == checkpoint_id)


func _sync_availability(immediate: bool) -> void:
	if _is_unlocked():
		if GameState.progress_changed.is_connected(_on_progress_changed):
			GameState.progress_changed.disconnect(_on_progress_changed)
		if immediate:
			_summoned = true
			visible = true
			position.y = _rest_y
			_trigger.monitoring = true
		elif not _summoned:
			_summon()
		return
	if _summon_tween:
		_summon_tween.kill()
	_summoned = false
	visible = false
	position.y = _rest_y
	_trigger.monitoring = false
	if _player_inside:
		_player_inside = false
		GameState.exit_charm_station()
	if not GameState.progress_changed.is_connected(_on_progress_changed):
		GameState.progress_changed.connect(_on_progress_changed)


func _on_progress_changed() -> void:
	if not _summoned and _is_unlocked():
		_sync_availability(false)


func _summon() -> void:
	_summoned = true
	visible = true
	_trigger.monitoring = true
	if _summon_tween:
		_summon_tween.kill()
	if summon_rise_height > 0.0 and summon_duration > 0.0:
		position.y = _rest_y - summon_rise_height
		_summon_tween = create_tween()
		_summon_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_summon_tween.tween_property(self, ^"position:y", _rest_y, summon_duration)
	else:
		position.y = _rest_y
	play_revive()
	if activate_on_summon:
		GameState.set_checkpoint(_zone_path(), checkpoint_id)
	summoned.emit()


func _update_visual(immediate: bool = false) -> void:
	# Signal nối từ _enter_tree nên có thể tới trước _ready (nạp save lúc vào khu); _ready tự cập nhật sau
	if not is_node_ready():
		return
	if _visual == null:
		return
	_visual.set_active(is_active(), active_material, crystal_spin_speed, immediate)


func _zone_path() -> String:
	return get_tree().current_scene.scene_file_path
