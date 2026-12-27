class_name ClosingGate
extends MemoryStage
## Ký ức "Đêm đóng cổng": đêm tiếng gọi lên tới chân cầu, cung điện khép cổng. Kể bằng hình, không có chữ:
## (1) một người chạy tới thì khe cổng vừa hẹp lại. Gió của cáo đẩy được cánh cổng: người đó vào, thắp đèn của mình;
## (2) mỗi đợt đông hơn, gió to hơn, cổng khép nhanh hơn; có người bị gọi hoá quái giữa sân, hạ xong họ chạy tiếp;
## (3) cổng nặng quá sức một mình cáo: những người vừa được cứu quay ra ghé vai cùng đẩy;
## (4) còn một người cầm đèn ngoài cầu, là thầy của cáo: thầy dừng lại chặn bão cho cổng kịp đóng. Bão tan, ba tiếng gõ cửa,
##     không ai mở. Thầy hạ đèn soi chân cáo như trong tranh mở đầu rồi đi; thầy đi rồi trời mới sáng.
## Cổng khép không làm thua: người tới sau chỉ đứng chờ. Chỉ gục ngã mới phải làm lại.
## Mỗi đèn thắp lên ngân một tiếng cao hơn tiếng trước, và trả cáo một linh lực.

signal soul_saved(count: int)

## Ngũ cung đi lên: mỗi người vào thì chuông cao thêm một nấc
const SCALE: Array[float] = [1.0, 1.125, 1.25, 1.5, 1.6667, 2.0, 2.25, 2.5, 3.0, 3.3333, 4.0]

@export var gate: WindGate
## Điểm giữa khung cổng, ai vào cũng đi qua đây
@export var threshold: Marker3D
## Nơi tiếng gọi phát ra: cuối cầu
@export var storm: Marker3D

@export_group("Các đợt")
@export var waves: Array[GateWave] = []
@export_range(0.0, 10.0, 0.1, "suffix:s") var first_delay: float = 1.0
@export_range(0.0, 10.0, 0.1, "suffix:s") var wave_beat: float = 1.1
## Hai người liền nhau lọt qua khe cách nhau bấy lâu
@export_range(0.0, 3.0, 0.05, "suffix:s") var file_interval: float = 0.28

@export_group("Trợ giúp")
## Bấy lâu lại trả cáo một linh lực: thổi hụt vài cú cũng không hết đường
@export_range(0.2, 20.0, 0.1, "suffix:s") var energy_interval: float = 1.6
## Có người chờ mà chưa ai thổi: cánh cổng tự rung hé ra để gợi ý
@export_range(0.5, 30.0, 0.1, "suffix:s") var hint_interval: float = 4.0
@export_range(0.0, 0.3, 0.01) var hint_gain: float = 0.08
## Rung ngần này lần mà vẫn không ai thổi thì cổng tự mở đủ cho họ vào
@export_range(1, 30) var hints_before_mercy: int = 5

@export_group("Cùng đẩy")
## Đợt cuối: cổng nặng tới mức một mình không mở nổi
@export var last_wave: GateWave
@export_range(0.0, 20.0, 0.1, "suffix:s") var struggle_time: float = 4.5
@export_range(1, 20) var struggle_blows: int = 3
## Mọi người ghé vai thì cổng hé tới đây, chờ cú thổi của cáo
@export_range(0.0, 0.4, 0.01) var braced_openness: float = 0.3
@export_range(0.5, 30.0, 0.1, "suffix:s") var together_limit: float = 5.0
@export_range(0.05, 3.0, 0.05, "suffix:s") var together_time: float = 0.45
@export_range(0.0, 1.0, 0.05) var together_trauma: float = 0.55
@export_range(0.0, 0.5, 0.01, "suffix:s") var together_hitstop: float = 0.09
@export_range(0.3, 1.0, 0.01) var together_zoom: float = 0.8
@export_range(0.1, 5.0, 0.1, "suffix:s") var zoom_time: float = 1.2

@export_group("Người cầm đèn")
@export var bearer: LampBearer
@export var halt: Marker3D
@export var doorstep: Marker3D
@export var lamp_rest: Marker3D
@export var beyond_door: Marker3D
## Đèn ở giữa sân trong, để trống cả đêm: chỉ sáng khi người cầm đèn đi xuyên qua cổng
@export var last_lamp: BoatLamp
@export var shot: CameraCutscene
## Thầy đứng gõ lệch giữa cổng bấy nhiêu, về phía không có cáo: hai người không bao giờ chồng lên nhau hay che nhau
@export_range(0.0, 2.6, 0.05, "suffix:m") var door_offset: float = 1.4
## Điểm camera nhìn vào: bám theo thầy, lúc hai người đối mặt thì dời ra giữa hai người
@export var gaze: Marker3D
## Dời khỏi thầy tối đa bấy nhiêu: cáo đứng tận xa thì khung hình vẫn giữ thầy
@export_range(0.0, 5.0, 0.05, "suffix:m") var gaze_reach: float = 1.5
## Lúc đó camera tới gần: vị trí so với gaze khi cáo đứng bên phải (bên trái thì lật lại)
@export var close_offset: Vector3 = Vector3(-1.9, 1.7, 6.0)
@export_range(0.1, 5.0, 0.05, "suffix:s") var close_time: float = 1.6
## Thầy đi rồi: camera lùi ra và ngước lên cho thấy cáo, chiếc đèn ở lại và trời sáng
@export var dawn_offset: Vector3 = Vector3(-1.9, 1.9, 9.6)
@export_range(0.0, 10.0, 0.1, "suffix:m") var dawn_look: float = 2.1
@export_range(0.1, 10.0, 0.1, "suffix:s") var dawn_time: float = 2.2
@export_range(0.1, 5.0, 0.05, "suffix:s") var slam_time: float = 1.1
@export_range(0.0, 1.0, 0.05) var slam_trauma: float = 0.6
@export_range(0.0, 10.0, 0.1, "suffix:s") var silence_time: float = 0.8
@export_range(0.0, 5.0, 0.05, "suffix:s") var hush_time: float = 0.35

@export_group("Trời")
@export var wind: AmbientWind
@export var wind_sound: AudioStreamPlayer
@export var gate_sound: AudioStreamPlayer3D
@export var chime: AudioStreamPlayer
@export_range(0.1, 10.0, 0.1, "suffix:s") var storm_blend: float = 1.5
## Nhạc riêng của ký ức; chưa có file thì nhạc khu vẫn chạy cho tới lúc cổng sập
@export var music: AudioStreamPlayer
@export var dawn: MemoryDawn
## Đèn sân; mỗi đèn là model có mặt kính WarmGlass và node con Light. Cặp xa tắt khi đợt cuối tới, cặp gần cổng tắt lúc
## bão ập lên cầu: chỉ còn ánh đèn của người cầm đèn
@export var far_lanterns: Array[Node3D] = []
@export var near_lanterns: Array[Node3D] = []
@export var dead_glass: Material
@export_range(0.05, 3.0, 0.05, "suffix:s") var snuff_time: float = 0.4

var _player: Player
var _saved: int = 0
var _expected: int = 0
var _queue: Array[GateSoul] = []
var _hints: int = 0
var _together: bool = false
var _gate_shut: bool = false
## 0 = camera chỉ nhìn thầy, 1 = nhìn giữa hai người
var _togetherness: float = 0.0
## Thầy bước đi thì camera ở lại với cáo
var _gaze_stays: bool = false

@onready var _energy_clock: Timer = $EnergyClock
@onready var _hint_clock: Timer = $HintClock


func _ready() -> void:
	# Bình minh đổi màu trời: bản riêng để lần xem sau vẫn bắt đầu bằng đêm
	environment = environment.duplicate(true)
	wind.density = 0.0
	wind_sound.volume_db = -60.0
	bearer.wait_unseen(threshold.global_position)
	set_physics_process(false)
	for wave: GateWave in _all_waves():
		for soul: GateSoul in wave.souls():
			soul.hide()
			soul.boarded.connect(_on_at_gate)
			soul.saved.connect(_on_saved)
	gate.passable_changed.connect(_on_passable_changed)
	_energy_clock.timeout.connect(_give_energy)
	_hint_clock.timeout.connect(_on_hint)


func _exit_tree() -> void:
	_zoom(1.0)
	SceneManager.release_boss_music(get_instance_id(), 2.0)


## Chỉ chạy lúc chia tay: cáo luôn nhìn theo thầy, điểm nhìn của camera bám theo hai người
func _physics_process(delta: float) -> void:
	_player.face_direction(_flat_way(_player.global_position, bearer.global_position), delta)
	_aim_camera()


func begin(player: Player) -> void:
	_player = player
	wind.set_follow_target(player)
	wind_sound.play()
	_energy_clock.start(energy_interval)
	if music.stream != null:
		SceneManager.acquire_boss_music(get_instance_id(), hush_time)
		music.play()
	await _pause(first_delay)
	for wave: GateWave in waves:
		await _run_wave(wave)
		await _pause(wave_beat)
	await _last_push()
	await _farewell()
	finished.emit()


func get_saved_count() -> int:
	return _saved


## Mọi người đang ghé vai cùng cáo
func is_pushing_together() -> bool:
	return _together


func is_gate_shut() -> bool:
	return _gate_shut


func _run_wave(wave: GateWave) -> void:
	_expected += wave.size()
	_apply_storm(wave)
	wave.send(_player, storm.global_position)
	while _saved < _expected:
		await soul_saved


func _apply_storm(wave: GateWave) -> void:
	gate.close_time = wave.close_time
	gate.blow_gain = wave.blow_gain
	gate.start_closing()
	wind.wind_speed = wave.wind_speed
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(wind, ^"density", wave.wind_density, storm_blend)
	tween.tween_property(wind_sound, ^"volume_db", wave.wind_volume, storm_blend)


func _on_at_gate(passenger: MemoryPassenger) -> void:
	var soul := passenger as GateSoul
	if gate.is_passable():
		soul.go_in(threshold.global_position)
		return
	_queue.append(soul)
	soul.wait_outside()
	if _hint_clock.is_stopped():
		_hint_clock.start(hint_interval)


func _on_passable_changed(passable: bool) -> void:
	if not passable:
		return
	_hints = 0
	_hint_clock.stop()
	var waiting: Array[GateSoul] = _queue.duplicate()
	_queue.clear()
	for soul: GateSoul in waiting:
		soul.go_in(threshold.global_position)
		await _pause(file_interval)


func _on_saved(_soul: GateSoul) -> void:
	chime.pitch_scale = SCALE[mini(_saved, SCALE.size() - 1)]
	chime.play()
	_saved += 1
	_give_energy()
	soul_saved.emit(_saved)


func _give_energy() -> void:
	_player.energy.set_current(_player.energy.current + 1)


## Có người chờ mà cổng vẫn khép: rung hé ra; lâu quá thì tự mở. Lúc cùng đẩy có nhịp riêng nên không gợi ý
func _on_hint() -> void:
	if _queue.is_empty() or _together:
		_hint_clock.stop()
		return
	_hints += 1
	var mercy: bool = _hints >= hints_before_mercy and not last_wave.souls().has(_queue[0])
	gate.push_open(gate.passable_openness if mercy else hint_gain)


func _last_push() -> void:
	bearer.appear()
	bearer.walk_to([halt.global_position])
	_zoom(together_zoom)
	_snuff(far_lanterns)
	_expected += last_wave.size()
	_apply_storm(last_wave)
	last_wave.send(_player, storm.global_position)
	# Có người lọt vào sớm thì cũng tính là đã tới nơi, không đợi mãi
	while _queue.size() + last_wave.size() - (_expected - _saved) < last_wave.size():
		await _pause(0.1)
	await _struggle()
	await _call_helpers()
	# Cú thổi quyết định là của người chơi; đứng yên thì mọi người vẫn đẩy nổi
	await _blow_or(together_limit)
	HitStop.stop(together_hitstop)
	ScreenShake.add_trauma(together_trauma)
	gate.creak.play()
	gate.hold_at(1.0, together_time)
	while _saved < _expected:
		await soul_saved
	_zoom(1.0)


## Để người chơi tự thấy một mình thổi không nổi
func _struggle() -> void:
	var blows: Array[int] = [0]
	var count := func() -> void: blows[0] += 1
	gate.blown.connect(count)
	var left: float = struggle_time
	while left > 0.0 and blows[0] < struggle_blows:
		await _pause(0.1)
		left -= 0.1
	gate.blown.disconnect(count)


func _call_helpers() -> void:
	_together = true
	var helpers: Array[GateSoul] = _helpers()
	var braced: Array[int] = [0]
	for i: int in helpers.size():
		helpers[i].braced.connect(func() -> void: braced[0] += 1, CONNECT_ONE_SHOT)
		helpers[i].brace(threshold.global_position)
		await _pause(file_interval)
	while braced[0] < helpers.size():
		await _pause(0.05)
	await gate.hold_at(braced_openness, 0.8).finished


func _helpers() -> Array[GateSoul]:
	var list: Array[GateSoul] = []
	for wave: GateWave in waves:
		for soul: GateSoul in wave.souls():
			if soul.brace_spot != null:
				list.append(soul)
	return list


func _blow_or(limit: float) -> void:
	var done: Array[bool] = [false]
	var mark := func() -> void: done[0] = true
	gate.blown.connect(mark, CONNECT_ONE_SHOT)
	var left: float = limit
	while left > 0.0 and not done[0]:
		await _pause(0.05)
		left -= 0.05
	if gate.blown.is_connected(mark):
		gate.blown.disconnect(mark)


## Camera theo thầy từ lúc chặn bão tới lúc đi. Người chơi không điều khiển được đoạn này nên giữ thật gọn, không có quãng chờ
func _farewell() -> void:
	_energy_clock.stop()
	var side: float = _make_room()
	_aim_camera()
	gaze.reset_physics_interpolation()
	shot.hold_indefinitely = true
	shot.play_for(_player)
	var filmed: bool = shot.is_processing()
	set_physics_process(true)
	if filmed and not shot.is_holding():
		await shot.shot_reached
	await bearer.walk_to([halt.global_position]).finished
	_snuff(near_lanterns)
	await bearer.hold_back(storm.global_position)
	for soul: GateSoul in _helpers():
		soul.let_go(threshold.global_position)
	await _pause(0.9)
	await _shut_gate()
	bearer.calm_down(silence_time)
	await _pause(silence_time)
	var door: Vector3 = doorstep.global_position
	var turn := Vector3(door.x, door.y, lerpf(halt.global_position.z, door.z, 0.2))
	await bearer.walk_to_door([turn, door]).finished
	await bearer.face(Vector3(door.x, door.y, threshold.global_position.z)).finished
	await bearer.knock()
	_move_shot(close_offset, side, shot.data.look_height, close_time)
	create_tween().tween_property(self, ^"_togetherness", 1.0, close_time).set_trans(Tween.TRANS_SINE)
	await bearer.face(_player.global_position).finished
	lamp_rest.global_position = bearer.lamp_landing(_player.global_position)
	await bearer.leave_lamp(lamp_rest.global_position)
	_gaze_stays = true
	await bearer.pass_through(beyond_door.global_position)
	last_lamp.lit = true
	chime.pitch_scale = SCALE[SCALE.size() - 1]
	chime.play()
	dawn.rise(environment)
	_move_shot(dawn_offset, side, dawn_look, dawn_time)
	await _pause(dawn_time)
	set_physics_process(false)
	if filmed:
		shot.release_hold()
		await _pause(shot.data.return_time + 0.1)


## Dời chỗ gõ cửa sang phía không có cáo, lật khung hình theo. Trả về 1 nếu cáo ở bên phải cổng, -1 nếu bên trái
func _make_room() -> float:
	var side: float = 1.0 if to_local(_player.global_position).x >= 0.0 else -1.0
	doorstep.position.x = -side * door_offset
	beyond_door.position.x = -side * door_offset
	# Bản riêng: dữ liệu khung hình dùng chung cho lần xem sau
	shot.data = shot.data.duplicate() as CameraCutsceneData
	shot.data.shot_offset.x *= side
	shot.data.hold_orbit_degrees *= side
	return side


func _move_shot(offset: Vector3, side: float, look: float, time: float) -> void:
	var tween: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(shot.data, ^"shot_offset", Vector3(offset.x * side, offset.y, offset.z), time)
	tween.tween_property(shot.data, ^"look_height", look, time)


func _aim_camera() -> void:
	if _gaze_stays:
		return
	var half: Vector3 = (_player.global_position - bearer.global_position) * 0.5
	gaze.global_position = bearer.global_position + half.limit_length(gaze_reach) * _togetherness


func _shut_gate() -> void:
	gate_sound.play()
	await gate.slam(slam_time)
	ScreenShake.add_trauma(slam_trauma)
	_gate_shut = true
	_hush()


## Từ bão gào sang im bặt: nhạc khu cũng dừng cho tới khi rời ký ức
func _hush() -> void:
	SceneManager.acquire_boss_music(get_instance_id(), hush_time)
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(wind, ^"density", 0.0, hush_time)
	tween.tween_property(wind_sound, ^"volume_db", -60.0, hush_time)
	tween.tween_property(music, ^"volume_db", -60.0, hush_time)


func _snuff(lanterns: Array[Node3D]) -> void:
	for lantern: Node3D in lanterns:
		for glass: Node in lantern.find_children("WarmGlass*", "MeshInstance3D", true, false):
			(glass as MeshInstance3D).material_override = dead_glass
		var light := lantern.get_node(^"Light") as OmniLight3D
		var tween: Tween = create_tween()
		tween.tween_property(light, ^"light_energy", 0.0, snuff_time)
		# Tắt hẳn để nhường chỗ cho đèn khác: mỗi vật chỉ nhận tối đa 8 đèn
		tween.tween_callback(light.hide)


func _all_waves() -> Array[GateWave]:
	var list: Array[GateWave] = waves.duplicate()
	list.append(last_wave)
	return list


func _flat_way(from: Vector3, to: Vector3) -> Vector3:
	return Vector3(to.x - from.x, 0.0, to.z - from.z).normalized()


## Chờ bằng tween của chính node: cảnh bị gỡ giữa chừng thì khỏi chạy tiếp
func _pause(time: float) -> void:
	var tween: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_interval(maxf(time, 0.01))
	await tween.finished


func _zoom(ratio: float) -> void:
	var rig := get_tree().get_first_node_in_group(CameraRig.GROUP) as CameraRig
	if rig != null:
		rig.zoom_to(ratio, zoom_time)
