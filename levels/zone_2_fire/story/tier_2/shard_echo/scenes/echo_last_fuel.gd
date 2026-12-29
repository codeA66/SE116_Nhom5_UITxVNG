class_name EchoLastFuel
extends ShardEcho
## Mảnh ở lò tối: lò đói lửa, thợ rèn lần lượt ném vào thứ cuối cùng của mình: ghế, búa, rồi tạp dề. Mỗi món lửa chỉ bùng lên
## một chốc, và người vừa ném thì nguội đi.

@export var smiths: Array[LampSmith] = []
## Món đồ của từng người, cùng thứ tự với smiths
@export var keepsakes: Array[Node3D] = []
@export var fire: StoryEmber
@export var fire_light: OmniLight3D
@export var toss_sound: AudioStreamPlayer
@export_range(0.05, 5.0, 0.05, "suffix:s") var look_time: float = 0.8
@export_range(0.05, 5.0, 0.05, "suffix:s") var toss_time: float = 0.65
@export_range(0.0, 6.0, 0.1, "suffix:m") var toss_arc: float = 1.9
@export_range(0.0, 5.0, 0.05, "suffix:s") var toss_gap: float = 0.45
## Cỡ lửa sau món đầu tiên và sau món cuối cùng: càng cho nhiều lại càng nhỏ
@export var fire_sizes: Vector2 = Vector2(2.3, 0.9)
@export_range(0.0, 5.0, 0.05, "suffix:s") var last_look: float = 1.1


func _play() -> void:
	var energy: float = fire_light.light_energy
	for i: int in smiths.size():
		smiths[i].lamp.hide()
		smiths[i].rise(fire.global_position)
		smiths[i].called = 0.0
		_hold(smiths[i], keepsakes[i])
	await _pause(look_time)
	for i: int in smiths.size():
		var share: float = float(i) / maxf(smiths.size() - 1, 1.0)
		await _toss(keepsakes[i])
		keepsakes[i].hide()
		toss_sound.pitch_scale = lerpf(1.1, 0.75, share)
		toss_sound.play()
		fire.size = lerpf(fire_sizes.x, fire_sizes.y, share)
		fire.flare()
		create_tween().tween_property(fire_light, ^"light_energy", energy * fire.size / fire_sizes.x, toss_gap)
		smiths[i].cool(toss_time)
		await _pause(toss_gap)
	await _pause(last_look)
	fire.resize(0.0, look_time)
	create_tween().tween_property(fire_light, ^"light_energy", 0.0, look_time)
	for smith: LampSmith in smiths:
		smith.depart()
	await _pause(maxf(look_time, smiths[0].leave_time) + 0.1)


## Món đồ nằm trong tay người thợ trước khi bị ném
func _hold(smith: LampSmith, keepsake: Node3D) -> void:
	keepsake.global_position = smith.to_global(Vector3(0.0, smith.look.grip.y + 0.15, smith.look.grip.z + 0.2))
	keepsake.rotation = Vector3(0.0, smith.rotation.y, 0.0)
	keepsake.scale = Vector3.ONE * 0.05
	create_tween().tween_property(keepsake, ^"scale", Vector3.ONE, smith.rise_time)


func _toss(keepsake: Node3D) -> void:
	var from: Vector3 = keepsake.global_position
	var tween: Tween = create_tween().set_parallel()
	tween.tween_method(_carry.bind(keepsake, from, fire.global_position), 0.0, 1.0, toss_time)
	tween.tween_property(keepsake, ^"rotation:x", TAU * 0.75, toss_time)
	tween.tween_property(keepsake, ^"scale", Vector3.ONE * 0.45, toss_time * 0.3).set_delay(toss_time * 0.7)
	await tween.finished


func _carry(weight: float, keepsake: Node3D, from: Vector3, to: Vector3) -> void:
	keepsake.global_position = from.lerp(to, weight) + Vector3.UP * sin(weight * PI) * toss_arc
