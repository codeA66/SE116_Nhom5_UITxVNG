class_name FurnaceNight
extends MemoryStage
## Ký ức "Đêm lò tắt". Kể hoàn toàn bằng hình, không có chữ:
## (1) lò lớn tắt; mọi người đổ đèn của mình vào một lò chung, nhưng càng gom lửa lại thì sân càng tối;
## (2) người nhóm lò lặng lẽ giữ lại một đốm. Những người khác quay sang nhìn, rồi chìm xuống đất;
## (3) tay họ trồi lên giành đốm lửa. Bàn tay nào nắm được thì đốm lửa lịm đi, sân tối thêm; chém vỡ là sáng lại.
##     Đốm lửa không bao giờ tắt hẳn: người chơi chỉ thua khi cáo gục;
## (4) bàn tay cuối vỡ, đốm lửa vẫn còn. Người nhóm lò nâng nó lên soi mặt cáo.
## Người chơi giữ điều khiển từ đầu tới cuối. Thêm đợt tay = thêm một HandWave.

signal wave_cleared

## Từng này tay cùng nắm thì đốm lửa lịm tới mức choked
const GRABS_TO_CHOKE: float = 4.0

@export_group("Lò và lửa")
@export var furnace_fire: StoryEmber
@export var furnace_light: OmniLight3D
## Lò chung: nơi mọi ngọn đèn đổ vào
@export var brazier_fire: StoryEmber
@export var brazier_light: OmniLight3D
## Model lò chung có sẵn ngọn lửa: giấu đi, chỉ cháy bằng đèn mọi người đổ vào
@export var brazier: Node3D
@export var smiths: Array[LampSmith] = []
@export var lighter: FireLighter
@export var ember_light: OmniLight3D
@export var moon: DirectionalLight3D
@export_group("Đường đi của người nhóm lò")
@export var beside_brazier: Marker3D
@export var last_stand: Marker3D
@export_group("Trận")
@export var waves: Array[HandWave] = []
## Đủ cho đợt đông nhất
@export var hands: Array[GraspingHand] = []
## Bàn tay dừng cách người giữ lửa bấy nhiêu khi nắm được
@export_range(0.3, 4.0, 0.05, "suffix:m") var grab_distance: float = 1.25
@export_range(0.0, 5.0, 0.05, "suffix:s") var wave_rest: float = 0.9
@export_group("Nhịp mở đầu")
@export_range(0.0, 5.0, 0.05, "suffix:s") var calm_time: float = 1.2
@export_range(0.05, 5.0, 0.05, "suffix:s") var furnace_die_time: float = 1.3
@export_range(0.05, 5.0, 0.05, "suffix:s") var pour_time: float = 0.8
@export_range(0.05, 3.0, 0.05, "suffix:s") var pour_interval: float = 0.5
@export_range(0.0, 5.0, 0.05, "suffix:m") var pour_arc: float = 1.3
@export_range(0.05, 5.0, 0.05, "suffix:s") var hide_time: float = 0.7
@export_range(0.0, 5.0, 0.05, "suffix:s") var stare_time: float = 0.7
@export_range(0.05, 5.0, 0.05, "suffix:s") var sink_time: float = 1.1
@export_group("Ánh sáng")
## Cỡ lửa của lò chung sau ngọn đèn đầu tiên và sau ngọn đèn cuối cùng: thêm lửa mà lại nhỏ đi
@export var brazier_sizes: Vector2 = Vector2(1.5, 0.7)
## Phần ánh sáng còn lại của sân khi mọi ngọn đèn đã gom vào một chỗ
@export_range(0.0, 1.0, 0.01) var darkest: float = 0.42
## Đốm lửa còn lại bấy nhiêu khi bị nắm bởi nhiều tay nhất
@export_range(0.0, 1.0, 0.01) var choked: float = 0.4
@export_group("Kết")
@export_range(0.5, 6.0, 0.1, "suffix:m") var raise_height: float = 2.9
@export_range(0.05, 5.0, 0.05, "suffix:s") var raise_time: float = 1.1
@export_range(0.5, 4.0, 0.05) var raised_size: float = 1.7
@export_range(0.0, 5.0, 0.05, "suffix:s") var last_look: float = 1.7
@export_group("Máy quay")
@export_range(0.3, 1.0, 0.01) var opening_zoom: float = 1.0
@export_range(0.3, 1.0, 0.01) var ending_zoom: float = 0.62
@export_range(0.1, 5.0, 0.1, "suffix:s") var zoom_time: float = 1.6
@export_group("Âm thanh")
@export var furnace_hum: AudioStreamPlayer
@export var pour_sound: AudioStreamPlayer
@export var grab_sound: AudioStreamPlayer
@export var end_chime: AudioStreamPlayer

var _player: Player
var _standing: int = 0
var _grabbing: int = 0
var _ember_size: float = 0.0
var _ember_energy: float = 0.0
var _moon_energy: float = 0.0
var _ambient_energy: float = 0.0
var _choke: Tween


func _ready() -> void:
	# Cảnh này tối dần bằng cách chỉnh môi trường: dùng bản riêng để lần dựng sau sáng lại từ đầu
	environment = environment.duplicate() as Environment
	_ember_size = lighter.ember.size
	_ember_energy = ember_light.light_energy
	_moon_energy = moon.light_energy
	_ambient_energy = environment.ambient_light_energy
	(brazier.find_child("Flame", true, false) as Node3D).hide()
	lighter.ember.size = 0.0
	ember_light.light_energy = 0.0
	brazier_fire.size = 0.0
	brazier_light.light_energy = 0.0
	for hand: GraspingHand in hands:
		hand.broken.connect(_on_hand_broken)
		hand.grabbed.connect(_on_hand_grabbed)


func begin(player: Player) -> void:
	_player = player
	_zoom(opening_zoom)
	SceneManager.acquire_boss_music(get_instance_id(), zoom_time)
	_play()


func _exit_tree() -> void:
	_zoom(1.0)
	SceneManager.release_boss_music(get_instance_id(), zoom_time)


func _play() -> void:
	await _pause(calm_time)
	await _furnace_dies()
	await _gather_lamps()
	await _keep_one_ember()
	await _sink_crowd()
	_zoom(1.0)
	for wave: HandWave in waves:
		await _pause(wave_rest)
		_send(wave)
		await wave_cleared
	await _pause(wave_rest)
	await _raise_ember()
	finished.emit()


func _furnace_dies() -> void:
	furnace_fire.resize(0.0, furnace_die_time)
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(furnace_light, ^"light_energy", 0.0, furnace_die_time)
	tween.tween_property(furnace_hum, ^"volume_db", -60.0, furnace_die_time)
	await tween.finished
	furnace_light.hide()


## Mỗi ngọn đèn đổ vào thì lò chung không lớn lên mà cả sân tối thêm một nấc
func _gather_lamps() -> void:
	var brazier_energy: float = _ember_energy
	for i: int in smiths.size():
		smiths[i].pour_lamp(brazier_fire.global_position, pour_time, pour_arc)
		var share: float = float(i + 1) / smiths.size()
		var step: Tween = create_tween()
		step.tween_interval(pour_time)
		step.tween_callback(_feed_brazier.bind(share, brazier_energy))
		await _pause(pour_interval)
	await _pause(pour_time)


func _feed_brazier(share: float, energy: float) -> void:
	pour_sound.pitch_scale = lerpf(1.15, 0.7, share)
	pour_sound.play()
	var size: float = lerpf(brazier_sizes.x, brazier_sizes.y, share)
	brazier_fire.size = size * brazier_fire.flare_gain
	brazier_fire.resize(size, pour_interval)
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(brazier_light, ^"light_energy", energy * size / brazier_sizes.x, pour_interval)
	tween.tween_method(_set_daylight, lerpf(1.0, darkest, share - 1.0 / smiths.size()), lerpf(1.0, darkest, share), pour_interval)


## Người nhóm lò tới bên lò chung, giấu một đốm lửa vào ngực. Phần còn lại lịm tắt sau lưng
func _keep_one_ember() -> void:
	await lighter.walk_to([beside_brazier.global_position]).finished
	var hands_at: Vector3 = lighter.ember.position
	lighter.ember.global_position = brazier_fire.global_position
	lighter.ember.size = _ember_size
	lighter.ember.fly(lighter.to_global(hands_at), hide_time, 0.4)
	create_tween().tween_property(ember_light, ^"light_energy", _ember_energy, hide_time)
	brazier_fire.resize(0.0, hide_time * 2.0)
	create_tween().tween_property(brazier_light, ^"light_energy", 0.0, hide_time * 2.0)
	await _pause(hide_time)
	brazier_light.hide()
	# Bay tới theo toạ độ thế giới: đặt lại đúng chỗ trên tay trước khi đi tiếp
	lighter.ember.position = hands_at
	for smith: LampSmith in smiths:
		smith.face(last_stand.global_position)
	await lighter.walk_to([last_stand.global_position]).finished
	lighter.face(_player.global_position)


func _sink_crowd() -> void:
	await _pause(stare_time)
	for smith: LampSmith in smiths:
		smith.sink(2.4, sink_time)
	await _pause(sink_time)


func _send(wave: HandWave) -> void:
	var centre: Vector3 = last_stand.global_position
	_standing = mini(wave.angles.size(), hands.size())
	if _standing < wave.angles.size():
		push_warning("%s: đợt cần %d tay mà cảnh chỉ có %d" % [name, wave.angles.size(), hands.size()])
	for i: int in _standing:
		var angle: float = deg_to_rad(wave.angles[i])
		var out: Vector3 = Vector3(sin(angle) * wave.ring.x, 0.0, cos(angle) * wave.ring.y)
		var goal: Vector3 = centre + out.normalized() * grab_distance
		var send: Tween = create_tween()
		send.tween_interval(maxf(i * wave.interval, 0.01))
		send.tween_callback(hands[i].hunt.bind(centre + out, goal, wave.hops, centre))


func _on_hand_grabbed(_hand: GraspingHand) -> void:
	_grabbing += 1
	grab_sound.play()
	_refresh_ember()


func _on_hand_broken(hand: GraspingHand) -> void:
	_standing -= 1
	if hand.was_holding():
		_grabbing -= 1
		_refresh_ember()
	if _standing <= 0:
		wave_cleared.emit()


## Bao nhiêu tay đang nắm thì đốm lửa lịm bấy nhiêu phần, buông hết là sáng lại như cũ
func _refresh_ember() -> void:
	var left: float = lerpf(1.0, choked, clampf(float(_grabbing) / GRABS_TO_CHOKE, 0.0, 1.0))
	lighter.ember.resize(_ember_size * left, 0.35)
	if _choke:
		_choke.kill()
	_choke = create_tween()
	_choke.tween_property(ember_light, ^"light_energy", _ember_energy * left, 0.35)


func _raise_ember() -> void:
	lighter.face(_player.global_position)
	_zoom(ending_zoom)
	lighter.ember.fly(lighter.global_position + Vector3.UP * raise_height, raise_time, 0.0)
	lighter.ember.resize(raised_size, raise_time)
	end_chime.play()
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(ember_light, ^"light_energy", _ember_energy * raised_size, raise_time)
	tween.tween_method(_set_daylight, darkest, lerpf(darkest, 1.0, 0.6), raise_time)
	await _pause(raise_time + last_look)


func _set_daylight(ratio: float) -> void:
	moon.light_energy = _moon_energy * ratio
	environment.ambient_light_energy = _ambient_energy * ratio


func _zoom(ratio: float) -> void:
	var rig := get_tree().get_first_node_in_group(CameraRig.GROUP) as CameraRig
	if rig != null:
		rig.zoom_to(ratio, zoom_time)


## Chờ bằng tween của chính node: cảnh bị gỡ giữa chừng thì khỏi chạy tiếp
func _pause(time: float) -> void:
	await create_tween().tween_interval(maxf(time, 0.01)).finished
