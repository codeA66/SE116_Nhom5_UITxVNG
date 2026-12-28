class_name PullDown
extends Area3D
## Phòng vừa dọn sạch thì đất nứt quanh cáo, những bàn tay trồi lên kéo cáo xuống ký ức. Vùng này phải phủ cả phòng.
## Bỏ dở ký ức (thoát game giữa chừng) thì lần sau bước vào phòng lại bị kéo xuống; xem xong rồi thì không bao giờ nữa.
## Khoá điều khiển đúng grab_time giây rồi tới lượt mực của MemoryPortal; suốt lúc đó cáo không mất máu.
## Hiệu năng: chỉ nghe signal, không có _process.

const FLOOR_PROBE: float = 0.6
const WORLD_LAYER: int = 1
const PIT_LIFT: float = 0.06

## Mọi nguồn phải dọn xong. Nguồn: node có signal cleared và hàm is_active() (SpawnerCage, Encounter...)
@export var sources: Array[Node] = []
@export var portal: MemoryPortal
@export var hands: Array[GraspingHand] = []
## Miệng hố toác ra dưới chân cáo
@export var pit: MeshInstance3D
@export var rumble: AudioStreamPlayer
@export_group("Nhịp")
## Lặng đi sau khi con quái cuối gục
@export_range(0.0, 5.0, 0.05, "suffix:s") var quiet_time: float = 1.0
@export_range(0.1, 3.0, 0.05, "suffix:s") var grab_time: float = 1.2
## Cáo bắt đầu lún sau khi các bàn tay đã nắm được, lún nốt trong lúc mực phủ
@export_range(0.0, 3.0, 0.05, "suffix:s") var sink_delay: float = 0.95
@export_range(0.1, 3.0, 0.05, "suffix:s") var sink_time: float = 1.0
@export_range(0.0, 1.0, 0.01, "suffix:s") var hand_interval: float = 0.06
@export_group("Hình")
@export_range(0.3, 4.0, 0.05, "suffix:m") var ring_radius: float = 2.1
## Tay chỉ mọc trong cung này, chừa phía camera để không che mất cáo
@export_range(1.0, 6.28, 0.01, "radians_as_degrees") var ring_arc: float = deg_to_rad(250.0)
@export_range(0.0, 4.0, 0.05, "suffix:m") var sink_depth: float = 1.7
@export_range(0.2, 1.0, 0.01) var zoom: float = 0.62
@export_range(0.0, 1.0, 0.05) var trauma: float = 0.35

var _player: Player
var _busy: bool = false


func _ready() -> void:
	for source: Node in sources:
		source.connect(&"cleared", _try)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		_player = body as Player
		_try()


func _on_body_exited(body: Node3D) -> void:
	if body == _player and not _busy:
		_player = null


func _try() -> void:
	if _busy or not _is_ready():
		return
	_busy = true
	await _pause(quiet_time)
	# Trong lúc lặng cáo có thể đã chạy khỏi phòng hoặc gục: chờ lần vào sau
	if not _is_ready() or not overlaps_body(_player):
		_busy = false
		_player = null
		return
	await _pull()
	_busy = false


func _is_ready() -> bool:
	if sources.is_empty() or _player == null or _player.health.is_dead() or not portal.can_open():
		return false
	for source: Node in sources:
		if not bool(source.call(&"is_active")):
			return false
	return true


func _pull() -> void:
	_player.set_controls_enabled(false)
	_player.set_damage_protection(self, true)
	rumble.play()
	ScreenShake.add_trauma(trauma)
	_zoom(zoom, grab_time)
	var centre: Vector3 = _player.global_position
	var away: float = _angle_away_from_camera()
	for i: int in hands.size():
		var angle: float = away + ring_arc * (float(i) / maxi(hands.size() - 1, 1) - 0.5)
		var spot: Vector3 = centre + Vector3(sin(angle), 0.0, cos(angle)) * ring_radius
		if _has_floor(spot):
			create_tween().tween_callback(hands[i].hunt.bind(spot, spot, 0, centre)).set_delay(maxf(i * hand_interval, 0.01))
	_open_pit(centre)
	# Chỉ hạ hình, thân va chạm đứng yên: sàn vẫn liền, không có chuyện rơi thật
	var sink: Tween = create_tween()
	sink.tween_property(_player.model, ^"position:y", -sink_depth, sink_time).set_delay(sink_delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _pause(grab_time)
	portal.open(_player)
	# MemoryPortal đã tự che chở cáo từ đây
	_player.set_damage_protection(self, false)
	await portal.arrived
	sink.kill()
	_player.model.position.y = 0.0
	pit.hide()
	for hand: GraspingHand in hands:
		hand.clear()


func _open_pit(centre: Vector3) -> void:
	pit.global_position = centre + Vector3.UP * PIT_LIFT
	pit.show()
	var opening: Tween = create_tween()
	opening.tween_method(_set_pit.bind(GraspingHand.PROGRESS), 0.0, 1.0, sink_delay * 0.6)
	opening.tween_method(_set_pit.bind(GraspingHand.OPEN), 0.0, 1.0, sink_time * 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_pit(value: float, parameter: StringName) -> void:
	pit.set_instance_shader_parameter(parameter, value)


func _angle_away_from_camera() -> float:
	var back: Vector3 = get_viewport().get_camera_3d().global_basis.z
	return atan2(-back.x, -back.z)


## Sát mép sàn thì bỏ bàn tay đó, không để nó mọc giữa khoảng không
func _has_floor(spot: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * FLOOR_PROBE, spot + Vector3.DOWN * FLOOR_PROBE, WORLD_LAYER)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _zoom(ratio: float, time: float) -> void:
	var rig := get_tree().get_first_node_in_group(CameraRig.GROUP) as CameraRig
	if rig != null:
		rig.zoom_to(ratio, time)


func _pause(time: float) -> void:
	await create_tween().tween_interval(maxf(time, 0.01)).finished
