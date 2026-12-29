class_name CallingNight
extends MemoryStage
## Ký ức "Đêm gọi voi". Kể hoàn toàn bằng hình, không có chữ, không có quái, không thể thua:
## (1) con voi đang ngủ; ông gọi voi giơ búa mà không nỡ gõ, lùi lại, nhìn sang cáo;
## (2) người chơi gõ thay ông. Nhát 1 con voi mừng rỡ tỉnh dậy, nhát 2 nó tới gần, nhát 3 thợ rèn đổ lửa trói chân nó mà
##     nó vẫn nhìn cáo;
## (3) nhát cuối, gõ hay không gõ thì con voi vẫn tự bước tới: nó tin người gọi mình;
## (4) lửa trói kín người nó. Ông gọi voi lao tới gõ tiếng "nghỉ thôi" hết lần này tới lần khác, nhưng nó không nghe nữa.
## Không bao giờ kẹt: chần chừ lâu thì ông tự gõ với bàn tay run.

signal _answered(by_player: bool)

@export var elephant: ElephantShade
@export var caller: ElephantCaller
@export var anvil: CallAnvil
@export var smiths: Array[LampSmith] = []
@export_group("Chỗ đứng")
@export var beside_anvil: Marker3D
@export var step_back: Marker3D
## Con voi tới lần lượt từng chỗ sau nhát 2, 3 và nhát cuối
@export var approach: Array[Marker3D] = []
## Lửa trói lên tới đâu sau nhát 3 và nhát cuối
@export_range(0.0, 1.0, 0.01) var bound_legs: float = 0.42
@export_group("Lửa")
@export var furnace_fire: StoryEmber
@export var furnace_light: OmniLight3D
@export_range(1.0, 5.0, 0.05) var furnace_surge: float = 2.2
@export_range(0.05, 5.0, 0.05, "suffix:s") var pour_time: float = 0.9
@export_range(0.0, 5.0, 0.05, "suffix:m") var pour_arc: float = 1.6
@export_range(0.0, 2.0, 0.05, "suffix:s") var pour_interval: float = 0.2
@export_range(0.0, 5.0, 0.05, "suffix:m") var pour_height: float = 1.0
@export_group("Nhịp")
@export_range(0.0, 5.0, 0.05, "suffix:s") var calm_time: float = 1.0
## Chờ người chơi gõ bấy nhiêu rồi ông tự gõ
@export_range(1.0, 60.0, 0.5, "suffix:s") var patience: float = 9.0
## Trước nhát cuối: chờ bấy nhiêu thì con voi tự bước tới
@export_range(1.0, 60.0, 0.5, "suffix:s") var trust_time: float = 5.0
@export_range(0.0, 5.0, 0.05, "suffix:s") var look_time: float = 0.8
@export_range(0.05, 5.0, 0.05, "suffix:s") var seal_time: float = 1.6
@export_range(1, 10) var rest_rings: int = 4
@export_range(0.0, 5.0, 0.05, "suffix:s") var last_look: float = 1.6
@export_group("Máy quay")
@export_range(0.3, 1.0, 0.01) var opening_zoom: float = 0.86
@export_range(0.3, 1.0, 0.01) var ending_zoom: float = 0.66
@export_range(0.1, 5.0, 0.1, "suffix:s") var zoom_time: float = 1.6
@export_group("Âm thanh")
@export var breath: AudioStreamPlayer
@export var heave: AudioStreamPlayer
@export var trumpet: AudioStreamPlayer
@export var pour_sound: AudioStreamPlayer
@export var seal_sound: AudioStreamPlayer

var _player: Player


func _ready() -> void:
	environment = environment.duplicate() as Environment
	anvil.struck.connect(_answered.emit.bind(true))
	elephant.sleep()


func begin(player: Player) -> void:
	_player = player
	_zoom(opening_zoom)
	SceneManager.acquire_boss_music(get_instance_id(), zoom_time)
	_play()


func _exit_tree() -> void:
	_zoom(1.0)
	SceneManager.release_boss_music(get_instance_id(), zoom_time)


func _play() -> void:
	breath.play()
	await _pause(calm_time)
	await _refuse()
	await _call(patience)
	await _wake()
	await _call(patience)
	await _come_closer()
	await _call(patience)
	await _bind_legs()
	await _last_step()
	await _seal()
	await _ring_for_rest()
	finished.emit()


## Giơ búa lên rồi lại hạ xuống, nhường chỗ cho cáo
func _refuse() -> void:
	await caller.falter().finished
	await caller.walk_to([step_back.global_position]).finished
	caller.face(_player.global_position)
	await _pause(caller.turn_time)


## Chờ một nhát búa. Người chơi không gõ thì ông tự gõ
func _call(wait: float) -> void:
	if not await _wait_for_strike(wait):
		await caller.walk_to([beside_anvil.global_position]).finished
		await caller.face(anvil.global_position).finished
		await caller.falter().finished
		var landed: Tween = caller.strike(anvil.ring.bind(CallAnvil.Ring.WORK))
		await landed.finished
		caller.walk_to([step_back.global_position])
	else:
		anvil.ring(CallAnvil.Ring.WORK)


func _wait_for_strike(wait: float) -> bool:
	anvil.invite(true)
	var timer: Tween = create_tween()
	timer.tween_interval(wait)
	timer.tween_callback(_answered.emit.bind(false))
	var by_player: bool = await _answered
	timer.kill()
	anvil.invite(false)
	return by_player


## Nhát 1: nghe gọi là dậy ngay, mừng rỡ
func _wake() -> void:
	breath.stop()
	heave.play()
	await _pause(elephant.get_up())
	elephant.face(_player.global_position)
	trumpet.play()
	await _pause(elephant.call_out() + look_time * 0.5)


func _come_closer() -> void:
	await elephant.walk_to(approach[0].global_position).finished
	elephant.face(_player.global_position)
	await _pause(look_time)


## Nhát 3: thợ rèn đổ lửa đèn vào chân nó. Nó vẫn chỉ nhìn cáo
func _bind_legs() -> void:
	await elephant.walk_to(approach[1].global_position).finished
	for smith: LampSmith in smiths:
		smith.face(elephant.global_position)
	for smith: LampSmith in smiths:
		smith.pour_lamp(elephant.global_position + Vector3.UP * pour_height, pour_time, pour_arc)
		pour_sound.play()
		await _pause(pour_interval)
	elephant.bind_fire(bound_legs, pour_time)
	await elephant.face(_player.global_position).finished
	await _pause(look_time)


## Nhát cuối: có gõ hay không thì nó vẫn tự bước tới
func _last_step() -> void:
	caller.face(elephant.global_position)
	if await _wait_for_strike(trust_time):
		anvil.ring(CallAnvil.Ring.WORK)
	await elephant.walk_to(approach[2].global_position).finished
	elephant.face(_player.global_position)
	await _pause(look_time)


func _seal() -> void:
	seal_sound.play()
	furnace_fire.resize(furnace_fire.size * furnace_surge, seal_time * 0.4)
	create_tween().tween_property(furnace_light, ^"light_energy", furnace_light.light_energy * furnace_surge, seal_time * 0.4)
	elephant.bind_fire(1.0, seal_time)
	ScreenShake.add_trauma(0.3)
	await _pause(seal_time * 0.6)
	trumpet.pitch_scale = 0.72
	trumpet.play()
	elephant.call_out()
	await _pause(seal_time * 0.4)


## Ông lao tới gõ tiếng nghỉ. Con voi quay đi, không nghe thấy nữa
func _ring_for_rest() -> void:
	_zoom(ending_zoom)
	caller.walk_speed *= 2.0
	await caller.walk_to([beside_anvil.global_position]).finished
	caller.face(anvil.global_position)
	await _pause(caller.turn_time * 0.5)
	caller.raise_time *= 0.55
	caller.lower_time *= 0.35
	for i: int in rest_rings:
		await caller.strike(anvil.ring.bind(CallAnvil.Ring.REST)).finished
		if i == 0:
			# Quay lưng lại với tiếng gọi quen thuộc, đứng canh lò
			elephant.face(furnace_fire.global_position)
	caller.bow(caller.swing_lean * 2.0, 0.8, last_look)
	await _pause(last_look)


func _zoom(ratio: float) -> void:
	var rig := get_tree().get_first_node_in_group(CameraRig.GROUP) as CameraRig
	if rig != null:
		rig.zoom_to(ratio, zoom_time)


## Chờ bằng tween của chính node: cảnh bị gỡ giữa chừng thì khỏi chạy tiếp
func _pause(time: float) -> void:
	await create_tween().tween_interval(maxf(time, 0.01)).finished
