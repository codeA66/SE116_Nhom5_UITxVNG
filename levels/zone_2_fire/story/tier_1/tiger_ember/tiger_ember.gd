class_name TigerEmber
extends Node3D
## Hổ gục thì lửa rời xác nó. Tàn lửa trôi về phía người chơi như một phần thưởng, khựng lại, rồi bị thứ gì đó giật phắt đi
## về phía cổng sang tầng 2, kèm tiếng lò rền. Người chơi hiểu: có kẻ đang gom lửa.
## Diễn sau khi máy quay cảnh chết trả về và mưa tiền của hổ rơi hết, một lần duy nhất vì BossFight chỉ phát defeated lúc vừa thắng. Không giữ điều
## khiển, không chặn sách thưởng hay cổng ra. Hiệu năng: chỉ nghe signal và tween.

signal finished

@export var fight: BossFight
@export var embers: Array[StoryEmber] = []
## Nơi lửa bị hút vào: cổng sang tầng 2
@export var maw: Marker3D
@export var rumble: AudioStreamPlayer
@export_group("Rời xác")
## Tàn lửa hiện quanh xác trong vòng này, cao tới rise_height
@export_range(0.0, 10.0, 0.1, "suffix:m") var body_radius: float = 1.5
@export_range(0.0, 10.0, 0.1, "suffix:m") var rise_height: float = 2.1
@export_range(0.05, 5.0, 0.05, "suffix:s") var rise_time: float = 0.8
@export_group("Trôi về phía người chơi")
## Phần quãng đường tới người chơi mà tàn lửa đi được trước khi bị giật lại
@export_range(0.0, 1.0, 0.01) var reach: float = 0.5
@export_range(0.0, 20.0, 0.1, "suffix:m") var max_reach: float = 5.0
@export_range(0.05, 5.0, 0.05, "suffix:s") var drift_time: float = 0.85
@export_range(0.0, 3.0, 0.05, "suffix:s") var stall_time: float = 0.25
@export_group("Bị giật đi")
@export_range(0.05, 5.0, 0.05, "suffix:s") var pull_time: float = 0.7
@export_range(0.0, 1.0, 0.01, "suffix:s") var pull_interval: float = 0.05
@export_range(0.0, 1.0, 0.05) var pull_trauma: float = 0.25
@export_group("Tiếng lò")
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var rumble_volume: float = -6.0
@export_range(0.05, 5.0, 0.05, "suffix:s") var rumble_fade: float = 1.2

const SILENT_DB: float = -60.0


func _ready() -> void:
	for ember: StoryEmber in embers:
		ember.hide()
	if not fight.is_defeated:
		fight.defeated.connect(_on_defeated, CONNECT_ONE_SHOT)


func _on_defeated() -> void:
	var tiger: FireSabretooth = fight.boss as FireSabretooth
	if tiger == null:
		return
	var body: Vector3 = tiger.global_position
	var framing: CameraCutscene = tiger.get_node_or_null(^"DeathFraming") as CameraCutscene
	if framing != null and framing.is_processing():
		await framing.finished
	await LootShower.when_done(get_tree())
	_play(body)


func _play(body: Vector3) -> void:
	var golden: float = TAU * 0.382
	for i: int in embers.size():
		var share: float = float(i + 1) / float(embers.size())
		var side: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, golden * float(i)) * body_radius * sqrt(share)
		var ember: StoryEmber = embers[i]
		ember.global_position = body + side + Vector3.UP * 0.35
		var full: float = ember.size
		ember.size = 0.0
		ember.show()
		ember.resize(full, rise_time * 0.6)
		ember.fly(ember.global_position + Vector3.UP * rise_height * lerpf(0.55, 1.0, share), rise_time)
	await _pause(rise_time)
	var player: Node3D = _fox()
	var wish: Vector3 = Vector3.ZERO
	if player != null:
		wish = (player.global_position - body) * reach
		wish.y = 0.0
		wish = wish.limit_length(max_reach)
	for ember: StoryEmber in embers:
		ember.fly(ember.global_position + wish, drift_time, 0.0, Tween.EASE_OUT)
	await _pause(drift_time)
	_swell()
	await _pause(stall_time)
	ScreenShake.add_trauma(pull_trauma)
	# Tàn gần cổng nhất bị kéo đi trước, cả đàn thành một dòng
	var row: Array[StoryEmber] = embers.duplicate()
	row.sort_custom(func(a: StoryEmber, b: StoryEmber) -> bool: return a.global_position.distance_squared_to(maw.global_position) < b.global_position.distance_squared_to(maw.global_position))
	for ember: StoryEmber in row:
		ember.fly(maw.global_position, pull_time, 0.0, Tween.EASE_IN).finished.connect(ember.hide)
		await _pause(pull_interval)
	await _pause(pull_time)
	finished.emit()


func _fox() -> Node3D:
	var collector: Node = get_tree().get_first_node_in_group(PickupCollector.GROUP)
	return collector.owner as Node3D if collector != null else null


func _swell() -> void:
	rumble.volume_db = SILENT_DB
	rumble.play()
	var sound: Tween = create_tween()
	sound.tween_property(rumble, ^"volume_db", rumble_volume, stall_time + pull_time * 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	sound.tween_interval(pull_time)
	sound.tween_property(rumble, ^"volume_db", SILENT_DB, rumble_fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	sound.tween_callback(rumble.stop)


func _pause(time: float) -> void:
	await create_tween().tween_interval(maxf(time, 0.01)).finished
