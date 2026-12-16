@tool
class_name CameraCutscene
extends Node3D
## Cắt cảnh camera: player đi vào vùng Trigger thì khoá điều khiển, hiện viền đen, camera rời player
## trượt tới khung hình nhìn Focus Target, dừng nhìn (đẩy FOV vào, trôi nhẹ), rồi trượt về camera của player.
## Vật lý của player vẫn chạy (đang đứng trên thuyền vẫn được chở đi). Không bỏ qua được.
## Mỗi cutscene tự chứa camera và vùng kích hoạt riêng: nhiều cutscene trong một map không lẫn nhau.
## Hành vi theo FSM dạng node (objects/world/camera_cutscene/states/).

signal started
signal finished
## Camera vừa tới khung hình nhìn mục tiêu (hết đoạn bay tới): vật cần diễn cho người chơi xem nghe signal này
signal shot_reached

@export var data: CameraCutsceneData
## Thứ camera hướng vào (ví dụ điểm boss quỳ)
@export var focus_target: Node3D:
	set(value):
		focus_target = value
		update_configuration_warnings()
## Cờ lưu đã xem. Để trống = chiếu lại mỗi lần đi vào vùng
@export var persistent_id: StringName
## Kích thước vùng kích hoạt (m), hộp đặt giữa đáy tại gốc node
@export var trigger_size: Vector3 = Vector3(4.0, 4.0, 2.0)

@export_group("Signal Trigger")
## Chạy khi node này phát trigger_signal (không tham số) thay vì khi player bước vào vùng. Để trống = dùng vùng kích hoạt
@export var trigger_source: Node
@export var trigger_signal: StringName = &"unlock_started"
@export var manual_only: bool = false

@export_group("Boss Title")
## Nếu gán, hiện thẻ tên boss theo nguyên tố khi camera tới khung hình mục tiêu.
@export var boss_title: BossTitleData
## Bật ở cutscene mở màn có Focus Target là boss mang `boss_title` (tắt mặc định để cảnh chết/đổi pha không tự bật).
@export var show_focus_boss_title: bool = false

## Cutscene đang giữ camera. Mỗi lúc chỉ một cutscene được chạy: hai cảnh cùng giữ camera thì cảnh sau lấy nhầm
## camera của cảnh trước làm "camera player" và cảnh trước trả camera giữa chừng (gấu chết + tường sập)
static var _active: CameraCutscene
## Cutscene được gọi lúc camera đang bận, chạy lần lượt khi cảnh trước trả camera
static var _waiting: Array[CameraCutscene] = []

var player: Player
## Camera của player lúc bắt đầu (để trả lại khi xong)
var player_camera: Camera3D
## Chạy nhịp camera theo thời gian thực ngay cả khi Engine.time_scale < 1 (slow-motion)
var unscaled_time: bool = false
## Giữ khung hình vô hạn ở state Hold cho tới khi caller gọi release_hold()
var hold_indefinitely: bool = false
## Cho phép caller tự điều khiển camera trong state Hold (xoay vòng, zoom cận/văng ra, shake)
var custom_hold_control: bool = false

var _waiting_player: Player
var _resolved_shot_offset: Vector3 = Vector3.ZERO
var _has_resolved_shot: bool = false
var _wall_exclude_rids: Array[RID] = []
var _wall_ray: PhysicsRayQueryParameters3D

@onready var state_machine: StateMachine = $StateMachine
@onready var camera: Camera3D = $CutCamera
@onready var _trigger: Area3D = $Trigger
@onready var _bar_top: ColorRect = $Letterbox/Top
@onready var _bar_bottom: ColorRect = $Letterbox/Bottom


func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(false)
		return
	# Cắt cảnh cập nhật trong _process và đọc mục tiêu đã nội suy, nên camera dùng nội suy thủ công.
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.top_level = true
	var box := BoxShape3D.new()
	box.size = trigger_size
	var shape := _trigger.get_node("CollisionShape3D") as CollisionShape3D
	shape.shape = box
	shape.position.y = trigger_size.y * 0.5
	set_letterbox(0.0)
	if data == null or focus_target == null:
		push_error("%s thiếu data hoặc Focus Target, cutscene bị tắt" % get_path())
		_trigger.monitoring = false
		set_process(false)
		return
	if not persistent_id.is_empty() and GameState.has_flag(persistent_id):
		_trigger.monitoring = false
		set_process(false)
		return
	if manual_only:
		_trigger.monitoring = false
	elif trigger_source:
		_trigger.monitoring = false
		if trigger_source.has_signal(trigger_signal):
			trigger_source.connect(trigger_signal, _on_source_triggered, CONNECT_ONE_SHOT)
		else:
			push_error("%s: trigger_source không có signal '%s'" % [get_path(), trigger_signal])
	else:
		_trigger.body_entered.connect(_on_body_entered)
	set_process(false)


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	_waiting.erase(self)
	if _active != self:
		return
	# Bị gỡ khỏi cây giữa cảnh (boss bị xoá, đổi khu): trả camera và điều khiển rồi cho cảnh đang chờ chạy
	if is_processing():
		end()
	else:
		_active = null
		_play_next()


func _get_configuration_warnings() -> PackedStringArray:
	if focus_target == null:
		return ["Chưa gán Focus Target: camera không biết nhìn vào đâu."]
	return []


## Chạy theo frame hiển thị (không theo physics) cho camera mượt; chỉ bật trong lúc cutscene chạy
func _process(delta: float) -> void:
	var step := delta
	if unscaled_time and Engine.time_scale > 0.001:
		step = clampf(delta / Engine.time_scale, 0.0, 0.05)
	state_machine.physics_update(step)


## Điểm camera nhìn vào
func get_look_point() -> Vector3:
	return _focus_position() + Vector3.UP * data.look_height


## Transform camera tại khung hình, xoay quanh mục tiêu orbit_degrees theo trục đứng
func get_shot_transform(orbit_degrees: float) -> Transform3D:
	var base_offset := _resolved_shot_offset if _has_resolved_shot else data.shot_offset
	var offset := base_offset.rotated(Vector3.UP, deg_to_rad(orbit_degrees))
	var focus := _focus_position()
	var look := focus + Vector3.UP * data.look_height
	var eye := focus + offset
	if _has_resolved_shot and _should_avoid_walls() and not custom_hold_control:
		eye = CutsceneCameraWallGuard.clamp_eye_to_walls(
			get_world_3d(),
			focus,
			eye,
			look,
			_wall_exclude_rids,
			data.wall_min_distance,
			data.wall_margin,
			_wall_ray
		)
	return Transform3D(Basis.IDENTITY, eye).looking_at(look, Vector3.UP)


## 0 = không có viền, 1 = viền đủ letterbox_ratio
func set_letterbox(amount: float) -> void:
	var ratio := (data.letterbox_ratio if data else 0.0) * clampf(amount, 0.0, 1.0)
	_bar_top.anchor_bottom = ratio
	_bar_bottom.anchor_top = 1.0 - ratio
	_bar_top.visible = ratio > 0.0
	_bar_bottom.visible = ratio > 0.0


func begin(body_player: Player) -> void:
	player = body_player
	player_camera = get_viewport().get_camera_3d()
	player.set_controls_enabled(false)
	_set_hud_visible(false)
	camera.global_transform = player_camera.global_transform
	camera.fov = player_camera.fov
	_has_resolved_shot = false
	_wall_exclude_rids.clear()
	if _should_avoid_walls() and not custom_hold_control:
		_wall_exclude_rids = CutsceneCameraWallGuard.collect_exclude_rids(focus_target)
		if _wall_ray == null:
			_wall_ray = CutsceneCameraWallGuard.make_ray(_wall_exclude_rids)
		else:
			_wall_ray.exclude = _wall_exclude_rids
		_resolved_shot_offset = CutsceneCameraWallGuard.resolve_clear_shot_offset(
			get_world_3d(),
			_focus_position(),
			data.shot_offset,
			data.look_height,
			data.hold_orbit_degrees,
			_wall_exclude_rids,
			data.wall_min_distance,
			data.wall_margin
		)
		_has_resolved_shot = true
	camera.make_current()
	set_process(true)
	started.emit()


## Xin giữ camera trước khi chạy. Đang có cảnh khác chạy thì xếp hàng, trả false; cảnh đó xong sẽ tự gọi lại
func claim_camera(body_player: Player) -> bool:
	if _active != self and is_instance_valid(_active) and _active.is_processing():
		_waiting_player = body_player
		if not _waiting.has(self):
			_waiting.append(self)
		return false
	_active = self
	return true


## Còn chiếu được: chưa xem (hoặc không lưu cờ). Đã xem thì vật nghe cutscene không cần chờ
func is_pending() -> bool:
	return persistent_id.is_empty() or not GameState.has_flag(persistent_id)


func play_for(body_player: Player) -> void:
	if is_processing() or get_viewport().get_camera_3d() == null:
		return
	state_machine.transition_to(CameraCutsceneState.IDLE)
	(state_machine.current_state as CameraCutsceneState).on_player_entered(body_player)


func cancel_playback() -> void:
	hold_indefinitely = false
	unscaled_time = false
	custom_hold_control = false
	if _resolve_boss_title() != null:
		BossTitleOverlay.dismiss_active(self)
	if is_processing():
		state_machine.transition_to(CameraCutsceneState.DONE)


func release_hold() -> void:
	hold_indefinitely = false
	if is_processing() and state_machine.current_state and state_machine.current_state.name == CameraCutsceneState.HOLD:
		state_machine.transition_to(CameraCutsceneState.OUTRO)


func is_holding() -> bool:
	return is_processing() and state_machine.current_state != null and state_machine.current_state.name == CameraCutsceneState.HOLD


func end() -> void:
	hold_indefinitely = false
	unscaled_time = false
	custom_hold_control = false
	_has_resolved_shot = false
	_wall_exclude_rids.clear()
	set_process(false)
	set_letterbox(0.0)
	if is_instance_valid(player_camera):
		player_camera.make_current()
	if is_instance_valid(player):
		player.set_controls_enabled(true)
		_set_hud_visible(true)
	if not persistent_id.is_empty():
		GameState.set_flag(persistent_id)
	if _active == self:
		_active = null
	finished.emit()
	_play_next()


## State Hold gọi khi camera tới khung hình: signal phát từ chính class khai báo nó
func notify_shot_reached() -> void:
	var resolved_title := _resolve_boss_title()
	if resolved_title != null:
		BossTitleOverlay.present(self, resolved_title)
	shot_reached.emit()


func _resolve_boss_title() -> BossTitleData:
	if boss_title != null:
		return boss_title
	if show_focus_boss_title and focus_target != null and &"boss_title" in focus_target:
		return focus_target.get(&"boss_title") as BossTitleData
	return null


func _should_avoid_walls() -> bool:
	if Engine.is_editor_hint() or data == null or focus_target == null:
		return false
	match data.wall_avoidance:
		CameraCutsceneData.WallAvoidanceMode.ALWAYS:
			return true
		CameraCutsceneData.WallAvoidanceMode.NEVER:
			return false
		_:
			return focus_target is CharacterBody3D


func _set_hud_visible(shown: bool) -> void:
	var hud := player.get_node_or_null("HUD") as CanvasLayer
	if hud:
		hud.visible = shown


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		(state_machine.current_state as CameraCutsceneState).on_player_entered(body as Player)


func _on_source_triggered() -> void:
	# Tìm player qua camera rig, không qua camera hiện tại: lúc cảnh khác đang chạy, camera hiện tại là camera cắt cảnh
	var rig := get_tree().get_first_node_in_group(CameraRig.GROUP) as CameraRig
	var target_player := rig.get_parent() as Player if rig else null
	if target_player == null:
		push_warning("%s: không tìm thấy player qua camera rig, bỏ qua cutscene" % get_path())
		return
	(state_machine.current_state as CameraCutsceneState).on_player_entered(target_player)


## Chạy cảnh đang chờ kế tiếp; bỏ qua cảnh đã bị xoá hoặc không chạy được (không có camera)
static func _play_next() -> void:
	while not _waiting.is_empty() and not (is_instance_valid(_active) and _active.is_processing()):
		# Đọc qua Variant: gán thẳng vật đã bị giải phóng vào biến có kiểu sẽ báo lỗi
		var entry: Variant = _waiting.pop_front()
		if not is_instance_valid(entry):
			continue
		var next: CameraCutscene = entry as CameraCutscene
		if not next.is_inside_tree():
			continue
		var next_player: Variant = next._waiting_player
		next._waiting_player = null
		if is_instance_valid(next_player):
			next.play_for(next_player as Player)


## Vị trí mục tiêu đã nội suy vật lý: mục tiêu di chuyển theo nhịp vật lý (thuyền, thang) mà camera chạy theo khung hình;
## đọc vị trí thô thì camera nhích từng nấc (giật). Tắt nội suy thì hàm này trả đúng vị trí thường
func _focus_position() -> Vector3:
	return focus_target.get_global_transform_interpolated().origin
