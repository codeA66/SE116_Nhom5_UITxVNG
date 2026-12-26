class_name LastFerry
extends MemoryStage
## Ký ức "Chuyến thuyền cuối": đêm mọi người rời đảo. Kể hoàn toàn bằng hình, không có chữ:
## (1) một đứa trẻ lên thuyền, đèn trước chỗ ngồi sáng: người chơi hiểu mỗi đèn là một người;
## (2) cáo vào sân, gió nổi, đèn sân tắt từ phía cung điện, ba người quay lại theo tiếng gọi và tan vào mực thành quái;
## (3) hạ con nào người đó tỉnh, lên thuyền, thêm một đèn sáng;
## (4) người thứ sáu đi vào cung điện, cổng đóng: đèn cuối không bao giờ sáng.
## Người chơi luôn điều khiển được, camera chỉ liếc qua rồi về.

@export_group("Người và đèn")
## Người tự lên thuyền ngay từ đầu
@export var early_boarders: Array[MemoryPassenger] = []
## Người bị gọi, xếp cùng thứ tự với quái trong encounter (người thứ i tan đúng lúc quái thứ i hiện)
@export var called: Array[MemoryPassenger] = []
@export var lamps: Array[BoatLamp] = []
## Ánh sáng chung của thuyền, mạnh dần theo số đèn
@export var boat_light: OmniLight3D

@export_group("Trận")
@export var encounter: Encounter
## Vùng kích hoạt của encounter: gió nổi cùng lúc trận bắt đầu đếm start_delay
@export var yard: Area3D

@export_group("Gió nổi")
@export var wind: AmbientWind
@export var wind_sound: AudioStreamPlayer
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var wind_volume: float = -10.0
@export_range(0.1, 5.0, 0.1, "suffix:s") var wind_rise_time: float = 1.5
## Đèn sân, từ phía cung điện ra bến; mỗi đèn là một model có mặt kính WarmGlass
@export var lanterns: Array[Node3D] = []
@export var lantern_lights: Array[OmniLight3D] = []
@export var dead_glass: Material
@export_range(0.0, 2.0, 0.05, "suffix:s") var lantern_interval: float = 0.35

@export_group("Người thứ sáu")
@export var missing: MemoryShade
## Chỗ khuất sau cổng
@export var palace_inside: Marker3D
@export_range(0.1, 10.0, 0.1, "suffix:s") var walk_in_time: float = 2.6
@export var gate: Node3D
## Cao độ phiến cổng khi đã đóng
@export var gate_closed_y: float = 1.8
@export_range(0.1, 5.0, 0.1, "suffix:s") var gate_time: float = 0.9
@export_range(0.0, 1.0, 0.05) var gate_trauma: float = 0.35
@export var gate_sound: AudioStreamPlayer3D

@export_group("Kết")
@export var boat_view: Marker3D
## Camera liếc về cổng / về thuyền trong bấy lâu
@export_range(0.0, 10.0, 0.1, "suffix:s") var look_time: float = 3.0
@export_range(0.0, 5.0, 0.1, "suffix:s") var beat: float = 0.8

var _player: Player
var _boat_light_full: float = 0.0
var _waiting: int = 0
var _gate_closed: bool = false
var _ending: bool = false


func _ready() -> void:
	_boat_light_full = boat_light.light_energy
	boat_light.light_energy = _boat_light_target()
	wind.density = 0.0
	_waiting = early_boarders.size() + called.size()
	for passenger: MemoryPassenger in early_boarders + called:
		passenger.boarded.connect(_on_boarded)
	yard.body_entered.connect(_on_yard_entered, CONNECT_ONE_SHOT)
	encounter.enemy_died.connect(_on_enemy_died)
	encounter.cleared.connect(_on_cleared)


func begin(player: Player) -> void:
	_player = player
	wind.set_follow_target(player)
	for passenger: MemoryPassenger in early_boarders:
		passenger.board()


func is_gate_closed() -> bool:
	return _gate_closed


func _on_yard_entered(_body: Node3D) -> void:
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(wind, ^"density", 1.0, wind_rise_time)
	tween.tween_property(missing, ^"called", 1.0, wind_rise_time)
	wind_sound.play()
	tween.tween_property(wind_sound, ^"volume_db", wind_volume, wind_rise_time).from(-60.0)
	for i: int in lanterns.size():
		tween.tween_callback(_snuff.bind(i)).set_delay(i * lantern_interval)
	for i: int in called.size():
		called[i].answer_call(missing.global_position, encounter.start_delay + i * encounter.spawn_interval)


func _snuff(index: int) -> void:
	for glass: Node in lanterns[index].find_children("WarmGlass*", "MeshInstance3D", true, false):
		(glass as MeshInstance3D).material_override = dead_glass
	var light: OmniLight3D = lantern_lights[index]
	var tween: Tween = create_tween()
	tween.tween_property(light, ^"light_energy", 0.0, lantern_interval)
	# Tắt hẳn để nhường chỗ cho đèn khác: mỗi vật chỉ nhận tối đa 8 đèn
	tween.tween_callback(light.hide)


func _on_enemy_died(enemy: Enemy) -> void:
	for passenger: MemoryPassenger in called:
		if passenger.enemy == enemy:
			# Quái rơi khỏi sân: người tỉnh lại ở chỗ mình đứng lúc đầu
			var fell: bool = enemy.global_position.y < global_position.y - 0.5
			passenger.wake(passenger.global_position if fell else enemy.global_position, _player)
			return


func _on_boarded(_passenger: MemoryPassenger) -> void:
	_waiting -= 1
	create_tween().tween_property(boat_light, ^"light_energy", _boat_light_target(), 0.6)
	_try_end()


func _on_cleared() -> void:
	var tween: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_interval(beat)
	tween.tween_callback(_look_at.bind(missing.global_position))
	tween.tween_property(missing, ^"rotation:y", missing.rotation.y + PI, beat)
	tween.tween_property(missing, ^"global_position", palace_inside.global_position, walk_in_time)
	tween.parallel().tween_property(missing, ^"drift", 1.0, beat)
	tween.tween_callback(_shut_gate)
	tween.tween_property(gate, ^"position:y", gate_closed_y, gate_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_on_gate_shut)


func _shut_gate() -> void:
	missing.hide()
	gate_sound.play()


func _on_gate_shut() -> void:
	ScreenShake.add_trauma(gate_trauma)
	_gate_closed = true
	_try_end()


## Kết khi cổng đã đóng và mọi người còn lại đã ngồi xuống, tới sau thì chờ
func _try_end() -> void:
	if _ending or not _gate_closed or _waiting > 0:
		return
	_ending = true
	var tween: Tween = create_tween()
	tween.tween_interval(beat)
	tween.tween_callback(_look_at.bind(boat_view.global_position))
	tween.tween_property(wind_sound, ^"volume_db", -60.0, look_time)
	tween.tween_callback(finished.emit)


func _look_at(point: Vector3) -> void:
	var rig := get_tree().get_first_node_in_group(CameraRig.GROUP) as CameraRig
	if rig != null:
		rig.peek_at(point, look_time)


func _boat_light_target() -> float:
	var lit: int = 0
	for lamp: BoatLamp in lamps:
		if lamp.lit:
			lit += 1
	return _boat_light_full * lit / maxf(lamps.size() - 1, 1.0)
