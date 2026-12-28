class_name SharedFire
extends Node3D
## Phòng 12, ngay sau khi mở lồng: người vừa bị ba quái canh dìm xuống dung nham không bỏ chạy mà chia lửa cho chính chúng.
## (1) quay nhìn về bờ bên kia, đốm lửa trên tay bùng lên;
## (2) búa rơi xuống sàn rồi ba thợ rèn hiện ra, đen như muội than;
## (3) ba mồi lửa bay qua hố. Hai người đầu nhận ngay và ấm lại;
## (4) người thứ ba lùi lại không dám nhận. Mồi lửa đứng chờ, rồi người đó buông búa bước tới;
## (5) cả ba quay nhìn người chia lửa rồi tan đi, để lại búa và lửa. Người chơi rời phòng thì người nhóm lò cũng gửi đốm lửa
##     lên đuốc mà đi.
## Không chữ, không giữ điều khiển, không gây sát thương. Bỏ đi giữa chừng cũng được: búa và lửa còn nằm trên đường ra.
## Diễn đúng một lần, theo cờ đã cứu của HostageRescue. Hiệu năng: chỉ nghe signal và tween, không có _process.

signal finished

@export var rescue: HostageRescue
@export var lighter: FireLighter
@export var cage_prompt: InteractableComponent
## Vùng của phòng: người chơi ra khỏi đây thì người nhóm lò mới đi
@export var room_area: Area3D
## Người cuối danh sách là người không dám nhận
@export var posts: Array[SmithPost] = []
## Chỗ đốm lửa được gửi lại (đầu cây đuốc trên sàn gỗ)
@export var keep_at: Marker3D
## Đốm lửa đã nằm sẵn trên đuốc khi vào lại khu
@export var kept_ember: StoryEmber
## Cây đuốc nguội có sẵn ngọn lửa trong model: giấu đi, chỉ cháy bằng đốm lửa được gửi lại
@export var torch: Node3D
@export_range(0.0, 4.0, 0.01) var kept_size: float = 1.5

@export_group("Nhịp")
@export_range(0.0, 5.0, 0.05, "suffix:s") var look_time: float = 0.45
@export_range(0.0, 3.0, 0.05, "suffix:s") var post_interval: float = 0.25
@export_range(0.0, 5.0, 0.05, "suffix:s") var rise_wait: float = 0.35
@export_range(0.0, 5.0, 0.05, "suffix:s") var gift_interval: float = 0.35
@export_range(0.05, 5.0, 0.05, "suffix:s") var flight_time: float = 0.95
@export_range(0.0, 10.0, 0.1, "suffix:m") var flight_arc: float = 1.8
@export_group("Người thứ ba")
## Mồi lửa dừng cách ngực người đó bấy nhiêu
@export_range(0.0, 5.0, 0.05, "suffix:m") var wait_distance: float = 1.5
@export_range(0.0, 5.0, 0.05, "suffix:s") var refuse_time: float = 1.05
@export_range(0.05, 5.0, 0.05, "suffix:s") var step_time: float = 0.65
@export_range(0.0, 5.0, 0.05, "suffix:s") var warm_hold: float = 0.5
@export_range(0.0, 5.0, 0.05, "suffix:s") var thanks_time: float = 0.6
@export_group("Âm thanh")
@export var ignite: AudioStreamPlayer
## Mỗi người ấm lại là một tiếng chuông cao hơn
@export var chime: AudioStreamPlayer
@export var chime_notes: Array[float] = [1.0, 1.25, 1.5]

var is_finished: bool = false

var _player_inside: bool = false


func _ready() -> void:
	kept_ember.hide()
	(torch.find_child("Flame", true, false) as Node3D).hide()
	if GameState.has_flag(rescue.persistent_id):
		_show_aftermath()
		return
	cage_prompt.interacted.connect(_on_cage_opened)
	rescue.rescued.connect(_play, CONNECT_ONE_SHOT)
	room_area.body_entered.connect(_on_room_entered)
	room_area.body_exited.connect(_on_room_exited)


func _on_cage_opened(_actor: Node3D) -> void:
	# Bước khỏi lồng thì mặt phải nhìn theo hướng đi, không trôi lùi
	lighter.face(rescue.get_node(^"Shore").global_position)


func _play() -> void:
	var refuser: SmithPost = posts.back()
	lighter.face(_middle())
	await _pause(look_time)
	ignite.play()
	lighter.ember.flare()
	for post: SmithPost in posts:
		_raise(post, post != refuser)
		await _pause(post_interval)
	await _pause(rise_wait)
	for post: SmithPost in posts:
		if post == refuser:
			_offer(post)
		else:
			_give(post)
		await _pause(gift_interval)
	# Chờ hai người đầu ấm lại rồi mới dồn mắt vào người thứ ba
	await _pause(flight_time)
	for post: SmithPost in posts:
		if post != refuser:
			post.smith.face(refuser.smith.global_position)
	await _pause(refuse_time)
	await _accept(refuser)
	await _pause(warm_hold)
	for post: SmithPost in posts:
		post.smith.face(lighter.global_position)
	await _pause(thanks_time)
	for post: SmithPost in posts:
		post.leave_ember()
	await _pause(refuser.settle_time)
	is_finished = true
	finished.emit()
	if not _player_inside:
		_send_off()


## Búa trước, người sau: thấy cây búa thì biết ngay đây là thợ rèn chứ không phải quái sống lại
func _raise(post: SmithPost, drops: bool) -> void:
	post.grip()
	await _pause(post.grip_time)
	post.smith.rise(lighter.global_position)
	if drops:
		await _pause(post.grip_time)
		post.drop_hammer()


func _give(post: SmithPost) -> void:
	lighter.give(post.ember)
	await post.ember.fly(post.smith.heart(), flight_time, flight_arc).finished
	_warm(post)


func _offer(post: SmithPost) -> void:
	lighter.give(post.ember)
	var heart: Vector3 = post.smith.heart()
	var back: Vector3 = lighter.global_position - heart
	back.y = 0.0
	post.ember.fly(heart + back.normalized() * wait_distance, flight_time, flight_arc)
	await _pause(flight_time * 0.65)
	post.smith.shrink_from(post.ember.global_position)


## Người thứ ba buông búa rồi tự bước tới mồi lửa: không ai ép
func _accept(post: SmithPost) -> void:
	post.drop_hammer()
	await _pause(post.drop_time)
	var spot: Vector3 = post.ember.global_position
	var way: Vector3 = spot - post.smith.global_position
	way.y = 0.0
	# Dừng sao cho ngực chạm mồi lửa
	var goal: Vector3 = post.smith.global_position + way - way.normalized() * post.smith.heart_offset.z
	await post.smith.step_to(goal, step_time).finished
	_warm(post)


func _warm(post: SmithPost) -> void:
	post.smith.warm()
	post.ember.flare()
	chime.pitch_scale = chime_notes[posts.find(post) % chime_notes.size()]
	chime.play()


func _middle() -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	for post: SmithPost in posts:
		sum += post.global_position
	return sum / float(posts.size())


func _show_aftermath() -> void:
	is_finished = true
	lighter.hide()
	for post: SmithPost in posts:
		post.show_aftermath()
	_light_torch()


func _light_torch() -> void:
	kept_ember.global_position = keep_at.global_position
	kept_ember.size = kept_size
	kept_ember.show()


func _send_off() -> void:
	room_area.body_entered.disconnect(_on_room_entered)
	room_area.body_exited.disconnect(_on_room_exited)
	await lighter.leave(keep_at.global_position, kept_size).finished
	# Đổi sang đốm lửa có đèn của cây đuốc, cùng chỗ cùng cỡ nên không thấy chỗ nối
	lighter.ember.hide()
	_light_torch()


func _on_room_entered(_body: Node3D) -> void:
	_player_inside = true


func _on_room_exited(_body: Node3D) -> void:
	_player_inside = false
	if is_finished:
		_send_off()


func _pause(time: float) -> void:
	await create_tween().tween_interval(maxf(time, 0.01)).finished
