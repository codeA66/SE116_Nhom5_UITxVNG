class_name LastFerry
extends MemoryStage
## Ký ức "Chuyến thuyền cuối": đêm mọi người rời đảo. Kể hoàn toàn bằng hình, không có chữ:
## (1) một người lớn đưa đứa trẻ ra thuyền, cúi xuống bên nó rồi quay vào gọi mọi người; nó ngồi xuống thì đèn trước chỗ
##     ngồi sáng: người chơi hiểu mỗi đèn là một người;
## (2) cáo vào sân, gió nổi, đèn sân tắt từ phía cung điện, ba người quay lại theo tiếng gọi và tan vào mực thành quái;
## (3) hạ con nào người đó tỉnh, lên thuyền, thêm một đèn sáng;
## (4) người lớn kia là người thứ sáu, cũng bị gọi: lên tới ngưỡng cổng thì ngoái lại, rồi cổng đóng và gió im bặt;
## (5) cáo ra cầu tàu tiễn chuyến thuyền còn thiếu một người (FerryDeparture). Đèn cuối không bao giờ sáng.
## Người chơi mất điều khiển đúng hai lần, lúc (4) và lúc thuyền rời bến.

@export_group("Người và đèn")
## Đứa trẻ được đưa ra thuyền ngay từ đầu
@export var child: MemoryPassenger
## Chỗ mép thuyền nó bước ra khi cổng đóng
@export var child_reach: Marker3D
## Camera lại gần trong lúc hai người chia tay trên cầu tàu (nhỏ hơn 1 = gần hơn), rồi trả về khi nó đã ngồi yên
@export_range(0.3, 1.0, 0.01) var opening_zoom: float = 0.68
@export_range(0.1, 5.0, 0.1, "suffix:s") var zoom_time: float = 1.8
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
@export var missing: MemoryGuardian
## Chỗ khuất sau cổng
@export var palace_inside: Marker3D
## Khung hình đi theo người thứ sáu lên thềm
@export var farewell_shot: CameraCutscene
@export var gate: Node3D
## Cao độ phiến cổng khi đã đóng
@export var gate_closed_y: float = 1.8
@export_range(0.1, 5.0, 0.1, "suffix:s") var gate_time: float = 0.9
@export_range(0.0, 1.0, 0.05) var gate_trauma: float = 0.35
@export var gate_sound: AudioStreamPlayer3D

## Cổng sập thì gió và nhạc tắt trong bấy lâu; ngắn cho hẫng
@export_range(0.0, 5.0, 0.05, "suffix:s") var hush_time: float = 0.35
## Giữ nguyên khung hình cổng đóng trong im lặng
@export_range(0.0, 10.0, 0.1, "suffix:s") var silence_time: float = 1.6

@export_group("Kết")
@export var departure: FerryDeparture
@export var boat_view: Marker3D
## Trả điều khiển rồi thì camera liếc về phía thuyền trong bấy lâu
@export_range(0.0, 10.0, 0.1, "suffix:s") var look_time: float = 2.0
@export_range(0.0, 5.0, 0.1, "suffix:s") var beat: float = 0.8
## Nhạc riêng của ký ức. Chưa có file (stream trống) thì nhạc khu vẫn chạy cho tới lúc cổng sập
@export var music: AudioStreamPlayer

var _player: Player
var _boat_light_full: float = 0.0
var _waiting: int = 0
var _gate_closed: bool = false
var _parted: bool = false


func _ready() -> void:
	_boat_light_full = boat_light.light_energy
	boat_light.light_energy = _boat_light_target()
	wind.density = 0.0
	_waiting = called.size() + 1
	child.boarded.connect(_on_boarded)
	for passenger: MemoryPassenger in called:
		passenger.boarded.connect(_on_boarded)
	missing.gone_in.connect(_shut_gate)
	departure.gone.connect(finished.emit)
	yard.body_entered.connect(_on_yard_entered, CONNECT_ONE_SHOT)
	encounter.enemy_died.connect(_on_enemy_died)
	encounter.cleared.connect(_on_cleared)


func begin(player: Player) -> void:
	_player = player
	wind.set_follow_target(player)
	missing.see_off()
	_zoom(opening_zoom)
	child.boarded.connect(_zoom.bind(1.0).unbind(1), CONNECT_ONE_SHOT)
	if music.stream != null:
		_hush_zone_music(hush_time)
		music.play()


func _exit_tree() -> void:
	_zoom(1.0)
	SceneManager.release_boss_music(get_instance_id(), look_time)


func is_gate_closed() -> bool:
	return _gate_closed


func _on_yard_entered(_body: Node3D) -> void:
	# Vào trận phải thấy đủ rộng, dù hai người kia chưa chia tay xong
	_zoom(1.0)
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(wind, ^"density", 1.0, wind_rise_time)
	tween.tween_property(missing, ^"called", 1.0, wind_rise_time)
	wind_sound.play()
	tween.tween_property(wind_sound, ^"volume_db", wind_volume, wind_rise_time).from(-60.0)
	for i: int in lanterns.size():
		tween.tween_callback(_snuff.bind(i)).set_delay(i * lantern_interval)
	for i: int in called.size():
		called[i].answer_call(palace_inside.global_position, encounter.start_delay + i * encounter.spawn_interval)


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
	_try_depart()


## Mọi người đã tỉnh, trừ một người: camera theo họ lên thềm
func _on_cleared() -> void:
	await _pause(beat)
	farewell_shot.hold_indefinitely = true
	farewell_shot.play_for(_player)
	missing.answer_call()


func _shut_gate() -> void:
	gate_sound.play()
	var tween: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(gate, ^"position:y", gate_closed_y, gate_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tween.finished
	ScreenShake.add_trauma(gate_trauma)
	_gate_closed = true
	_hush()
	child.walk_to([child_reach.global_position])
	await _pause(silence_time)
	if farewell_shot.is_processing():
		farewell_shot.release_hold()
		await _pause(farewell_shot.data.return_time)
	_look_at(boat_view.global_position)
	_parted = true
	_try_depart()


## Từ tiếng gió gào sang im bặt: cả nhạc khu cũng dừng cho tới khi rời ký ức
func _hush() -> void:
	_hush_zone_music(hush_time)
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(wind, ^"density", 0.0, hush_time)
	tween.tween_property(wind_sound, ^"volume_db", -60.0, hush_time)
	tween.tween_property(music, ^"volume_db", -60.0, hush_time)


## Mượn khoá nhạc của trận boss: đúng việc cần làm (tạm dừng nhạc khu, trả lại đúng chỗ đang phát)
func _hush_zone_music(time: float) -> void:
	SceneManager.acquire_boss_music(get_instance_id(), time)


## Thuyền chờ cáo khi chia tay đã xong và mọi người còn lại đã ngồi xuống, tới sau thì chờ
func _try_depart() -> void:
	if _parted and _waiting <= 0:
		departure.wait_for(_player)


## Chờ bằng tween của chính node: cảnh bị gỡ giữa chừng thì khỏi chạy tiếp
func _pause(time: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_interval(time)
	await tween.finished


func _zoom(ratio: float) -> void:
	var rig := get_tree().get_first_node_in_group(CameraRig.GROUP) as CameraRig
	if rig != null:
		rig.zoom_to(ratio, zoom_time)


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
