class_name SpiritGuide
extends Node3D
## Linh hồn mời cáo vào ký ức: thoát ra từ con quái gục sau cùng trong vessels, lướt tới chỗ đứng chờ (gốc node này) rồi đợi.
## Người chơi tự bấm tương tác thì linh hồn nói một câu (words) rồi cổng mới mở, mực loang ra từ chính linh hồn. Xem xong thì linh hồn được thả, tan đi.
## Để trống vessels thì linh hồn hiện thẳng ở chỗ chờ khi cổng đủ điều kiện mở (ví dụ vừa có được một món đồ).
## Save đã dọn trận từ trước thì linh hồn đứng chờ sẵn. Hướng mặt lúc chờ = +Z của node này.
## Hiệu năng: nghe signal, đi bằng tween; không có _process.

@export var portal: MemoryPortal
## Những con quái có thể là người này: con gục sau cùng mới là họ, con khác chết như thường
@export var vessels: Array[Enemy] = []
## Cảnh chết "vỏ mực nứt ra linh hồn" thay cho cảnh chết thường của con cuối; trong đó có node Release (SpiritRelease)
@export var release_kit: PackedScene
## Quái gục thấp hơn chỗ chờ quá mức này (rơi vực): linh hồn hiện thẳng ở chỗ chờ
@export_range(0.5, 20.0, 0.5, "suffix:m") var fall_limit: float = 2.0

## Câu nói hiện lớn giữa màn trước khi mực loang. Để trống = mở cổng ngay
@export var words: String = ""

@export_group("Nhịp")
## Người chơi bấm: quay sang nhìn cáo
@export_range(0.05, 3.0, 0.05, "suffix:s") var turn_time: float = 0.35
## Được thả: cúi chào, rồi bay lên và tan
@export_range(0.0, 3.0, 0.05, "suffix:s") var bow_time: float = 0.45
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var bow_angle: float = deg_to_rad(24.0)
@export_range(0.05, 5.0, 0.05, "suffix:s") var leave_time: float = 1.6
@export_range(0.0, 10.0, 0.1, "suffix:m") var leave_height: float = 2.4

@export_group("Ánh sáng")
## Ánh ấm hắt xuống sàn quanh linh hồn, để từ xa cũng thấy giữa ban ngày. 0 = không có
@export_range(0.0, 10.0, 0.1) var glow_energy: float = 2.5
@export_range(0.05, 5.0, 0.05, "suffix:s") var glow_time: float = 0.9

var _alive: Array[Enemy] = []

@onready var spirit: MemoryPassenger = $Spirit
@onready var _glow: OmniLight3D = $Spirit/Glow
@onready var _words: MemoryWords = $Words
@onready var _interactable: InteractableComponent = $InteractableComponent


func _ready() -> void:
	spirit.hide()
	_glow.light_energy = 0.0
	_interactable.enabled = false
	if portal == null or release_kit == null:
		push_error("%s cần portal và release_kit" % get_path())
		return
	# Cổng tự biết đã xem hay chưa sau _ready của nó
	if not portal.is_node_ready():
		await portal.ready
	if portal.is_finished():
		queue_free()
		return
	_interactable.availability_check = _can_open
	_interactable.interacted.connect(_on_interacted)
	spirit.boarded.connect(_on_spirit_arrived)
	portal.left.connect(_on_portal_left)
	if portal.can_open():
		_stand()
		return
	if vessels.is_empty():
		GameState.progress_changed.connect(_on_progress_changed)
		return
	for enemy: Enemy in vessels:
		_alive.append(enemy)
		enemy.died.connect(_on_vessel_died, CONNECT_ONE_SHOT)
	_mark_last()


## Đã đứng ở chỗ chờ (chưa chắc bấm được: cổng còn đợi điều kiện của nó, ví dụ dọn xong trận)
func is_waiting() -> bool:
	return _interactable.enabled


func _can_open(_interactor: Node3D) -> bool:
	return portal.can_open()


func _on_progress_changed() -> void:
	if not portal.can_open():
		return
	GameState.progress_changed.disconnect(_on_progress_changed)
	_stand()


func _on_vessel_died(enemy: Enemy) -> void:
	_alive.erase(enemy)
	if not _alive.is_empty():
		_mark_last()
	elif enemy.global_position.y < global_position.y - fall_limit:
		_stand()
	else:
		spirit.wake(enemy.global_position, _savior_of(enemy))
		_fade_glow(glow_energy, glow_time)


## Còn đúng một con: nó là người này, đổi cảnh chết trước khi nó gục
func _mark_last() -> void:
	if _alive.size() != 1:
		return
	var enemy: Enemy = _alive[0]
	var usual: Node = enemy.get_node_or_null(^"DeathEffectComponent")
	if usual != null:
		# Xoá ngay, không đợi cuối khung: một nhát có thể hạ cả hai con, để lại thì diễn hai cảnh chết chồng nhau
		usual.free()
	var kit: Node = release_kit.instantiate()
	var release := kit.get_node(^"Release") as SpiritRelease
	release.health = enemy.health
	release.model = enemy.model
	enemy.add_child(kit)
	# SpiritRelease tìm con quái qua owner
	release.owner = enemy


## Người vừa hạ con quái, để linh hồn quay lại nhìn. Chết vì môi trường thì nhìn về phía chỗ chờ
func _savior_of(enemy: Enemy) -> Node3D:
	if enemy.last_hit != null and is_instance_valid(enemy.last_hit.source) and enemy.last_hit.source is Node3D:
		return enemy.last_hit.source as Node3D
	return self


func _stand() -> void:
	spirit.transform = Transform3D.IDENTITY
	spirit.reset_physics_interpolation()
	spirit.show()
	_glow.light_energy = glow_energy
	_on_spirit_arrived(spirit)


func _on_spirit_arrived(_passenger: MemoryPassenger) -> void:
	_interactable.enabled = true


func _on_interacted(interactor: Node3D) -> void:
	_interactable.enabled = false
	var way: Vector3 = to_local(interactor.global_position)
	_physics_tween().tween_property(spirit, ^"rotation:y", spirit.rotation.y + angle_difference(spirit.rotation.y, atan2(way.x, way.z)), turn_time)
	var player := interactor as Player
	if not words.is_empty():
		# Đứng yên nghe hết câu, như lúc mực loang; cổng giữ khoá tiếp khi mở
		player.set_controls_enabled(false)
		player.set_damage_protection(self, true)
		await _words.speak(words)
	portal.open(player, spirit)
	if not words.is_empty():
		player.set_damage_protection(self, false)


func _on_portal_left() -> void:
	_interactable.enabled = false
	var tween: Tween = _physics_tween()
	tween.tween_property(spirit, ^"rotation:x", bow_angle, bow_time).set_trans(Tween.TRANS_SINE)
	tween.tween_property(spirit, ^"rotation:x", 0.0, bow_time).set_trans(Tween.TRANS_SINE)
	tween.tween_property(spirit, ^"position:y", leave_height, leave_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(spirit, ^"fade", 1.0, leave_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(_glow, ^"light_energy", 0.0, leave_time)
	tween.tween_callback(queue_free)


func _fade_glow(energy: float, duration: float) -> void:
	create_tween().tween_property(_glow, ^"light_energy", energy, duration)


## Nhịp vật lý: node nội suy vật lý mà dời theo khung hình thì bị giật
func _physics_tween() -> Tween:
	return create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
