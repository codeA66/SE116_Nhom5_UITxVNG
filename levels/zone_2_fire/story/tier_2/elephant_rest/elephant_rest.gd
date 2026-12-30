class_name ElephantRest
extends Node3D
## Voi gục thì lửa rời xác nó và bị lò kéo về phía cổng ra. Ông gọi voi hiện lên bên chiếc đe nhưng không còn gõ nổi nữa.
## Người chơi gõ thay ông MỘT lần: tiếng "nghỉ thôi" cuối cùng cũng tới tai con voi. Lửa đứt ra bay lên trời, linh hồn voi đứng
## dậy, về nằm cạnh ông như ở Động Băng, rồi cả hai tan đi, để lại lá bùa.
## Không bắt buộc: sách thưởng và cổng ra của đấu trường hiện như cũ, ai vội cứ đi, lần sau quay lại ông vẫn đợi.
## Hiệu năng: chỉ nghe signal và tween, xong thì gỡ hết.

signal finished

@export var fight: BossFight
## Cờ "Voi đã được nghỉ", giữ cả khi chết
@export var rested_flag: StringName
@export var embers: Array[StoryEmber] = []
## Nơi lửa bị kéo về: cổng ra
@export var maw: Marker3D
@export var caller: ElephantCaller
@export var anvil: CallAnvil
@export var elephant: ElephantShade
@export var reward: CharmPickup
@export var rumble: AudioStreamPlayer
## Lớp tro phủ dần lên xác voi khi lửa đã đi
@export var ash: StandardMaterial3D
@export_group("Chỗ đặt đe")
## Các chỗ có thể đặt đe; chọn chỗ đầu tiên đủ xa xác voi và người chơi
@export var seats: Array[Marker3D] = []
@export_range(0.0, 20.0, 0.1, "suffix:m") var corpse_gap: float = 7.5
@export_range(0.0, 20.0, 0.1, "suffix:m") var player_gap: float = 2.8
## Voi nằm cách đe bấy nhiêu, về phía nó đi tới nên không bao giờ giẫm qua đe
@export_range(0.0, 20.0, 0.1, "suffix:m") var bed_gap: float = 5.4
@export_range(0.0, 5.0, 0.05, "suffix:m") var caller_gap: float = 2.2
@export_group("Lửa")
@export_range(0.0, 10.0, 0.1, "suffix:m") var body_radius: float = 2.2
@export_range(0.0, 10.0, 0.1, "suffix:m") var rise_height: float = 2.6
@export_range(0.05, 5.0, 0.05, "suffix:s") var rise_time: float = 0.9
## Phần quãng đường tới cổng mà lửa bị kéo đi rồi ghì lại
@export_range(0.0, 1.0, 0.01) var strain: float = 0.35
@export_range(0.05, 5.0, 0.05, "suffix:s") var strain_time: float = 1.2
@export_range(0.0, 30.0, 0.5, "suffix:m") var release_height: float = 14.0
@export_range(0.05, 5.0, 0.05, "suffix:s") var release_time: float = 1.6
@export_range(0.0, 1.0, 0.01) var ash_cover: float = 0.95
@export_group("Nghỉ")
@export_range(0.05, 5.0, 0.05, "suffix:s") var fade_time: float = 1.0
## Chỗ ông ngồi so với tâm voi: về phía đầu voi, và ra phía máy quay để hai cái bóng cùng màu không lẫn vào nhau
@export_range(0.0, 6.0, 0.1, "suffix:m") var sit_ahead: float = 2.8
@export_range(0.0, 6.0, 0.1, "suffix:m") var sit_side: float = 3.7
@export_range(0.0, 3.0, 0.05, "suffix:m") var sit_depth: float = 0.42
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var sit_lean: float = deg_to_rad(20.0)
@export_range(0.0, 10.0, 0.1, "suffix:s") var asleep_time: float = 2.4
@export_group("Tiếng lò")
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var rumble_volume: float = -10.0

const SILENT_DB: float = -60.0
## Hướng về phía máy quay của khu (yaw 45 độ): ông ngồi bên này con voi thì mới thấy
const TOWARD_CAMERA: Vector3 = Vector3(0.7071, 0.0, 0.7071)

var _body: Vector3


func _ready() -> void:
	for ember: StoryEmber in embers:
		ember.hide()
	if GameState.has_flag(rested_flag):
		reward.reveal()
		return
	anvil.struck.connect(_on_struck, CONNECT_ONE_SHOT)
	if fight.is_defeated:
		# Đã hạ voi mà bỏ đi khi chưa gõ: xác không còn, ông vẫn ngồi đợi
		_body = fight.global_position
		_wait_at(seats[0].global_position)
	else:
		fight.defeated.connect(_on_defeated, CONNECT_ONE_SHOT)


func _on_defeated() -> void:
	var boss := fight.boss as WarElephant
	if boss == null:
		return
	await boss.corpse_settled
	_body = Vector3(boss.global_position.x, fight.global_position.y, boss.global_position.z)
	await LootShower.when_done(get_tree())
	_pull_fire()
	await _pause(rise_time)
	_wait_at(_pick_seat())


func _pull_fire() -> void:
	var golden: float = TAU * 0.382
	for i: int in embers.size():
		var share: float = float(i + 1) / float(embers.size())
		var side: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, golden * float(i)) * body_radius * sqrt(share)
		var ember: StoryEmber = embers[i]
		ember.global_position = _body + side + Vector3.UP * 0.5
		var full: float = ember.size
		ember.size = 0.0
		ember.show()
		ember.resize(full, rise_time * 0.6)
		ember.fly(ember.global_position + Vector3.UP * rise_height * lerpf(0.5, 1.0, share), rise_time)
	await _pause(rise_time)
	rumble.volume_db = SILENT_DB
	rumble.play()
	create_tween().tween_property(rumble, ^"volume_db", rumble_volume, strain_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	for ember: StoryEmber in embers:
		var way: Vector3 = maw.global_position - ember.global_position
		ember.fly(ember.global_position + way * strain * lerpf(0.6, 1.0, fposmod(ember.global_position.x, 1.0)), strain_time, 0.0, Tween.EASE_OUT)


func _pick_seat() -> Vector3:
	var fox: Node3D = _fox()
	var best: Vector3 = seats[0].global_position
	var best_room: float = -INF
	for seat: Marker3D in seats:
		var at: Vector3 = seat.global_position
		var spare: float = at.distance_to(_body) - corpse_gap
		if fox != null:
			spare = minf(spare, at.distance_to(fox.global_position) - player_gap)
		if spare >= 0.0:
			return at
		if spare > best_room:
			best_room = spare
			best = at
	return best


## Ông hiện ra bên đe, giơ búa mà không nện nổi, rồi nhìn sang cáo
func _wait_at(seat: Vector3) -> void:
	anvil.global_position = seat
	var from_body: Vector3 = _toward_body(seat)
	# Đứng ngang với đe theo màn hình thì búa trên tay không chồng lên đe; chọn bên xa voi để không chắn đường nó tới
	var side: Vector3 = TOWARD_CAMERA.cross(Vector3.UP)
	caller.global_position = seat - side * caller_gap * (1.0 if side.dot(from_body) >= 0.0 else -1.0)
	anvil.rise(fade_time)
	caller.rise(seat)
	# Ông đã tỉnh sẵn: gọi warm() ở đây sẽ cắt ngang tween đang cho ông hiện ra
	caller.called = 0.0
	await _pause(fade_time)
	await caller.falter().finished
	var fox: Node3D = _fox()
	if fox != null:
		caller.face(fox.global_position)
	anvil.invite(true)


func _on_struck() -> void:
	GameState.set_flag_permanent(rested_flag)
	anvil.ring(CallAnvil.Ring.REST)
	_release_fire()
	_cool_body()
	var seat: Vector3 = anvil.global_position
	var bed: Vector3 = seat + _toward_body(seat) * bed_gap
	elephant.global_position = _body
	elephant.sleep()
	elephant.appear(fade_time)
	caller.face(_body)
	await _pause(fade_time)
	await _pause(elephant.get_up())
	await elephant.walk_to(bed).finished
	var lying: float = elephant.lie_down()
	# Ông tới ngồi tựa vào nó, ở phía máy quay nhìn thấy
	var ahead: Vector3 = -_toward_body(seat)
	var side: Vector3 = ahead.cross(Vector3.UP)
	if side.dot(TOWARD_CAMERA) < 0.0:
		side = -side
	var beside: Vector3 = bed + ahead * sit_ahead + side * sit_side
	# Vòng qua phía máy quay chứ không đi xuyên chiếc đe
	await caller.walk_to([seat + TOWARD_CAMERA * caller_gap, beside]).finished
	await caller.face(beside + side).finished
	caller.let_go(0.6)
	caller.sit(sit_depth, sit_lean, 0.9)
	await _pause(maxf(lying - 2.0, 0.0) + asleep_time)
	elephant.vanish(fade_time * 2.0)
	anvil.vanish(fade_time * 2.0)
	caller.depart()
	await _pause(maxf(fade_time * 2.0, caller.leave_time) + 0.1)
	# Lá bùa nằm đúng chỗ chiếc đe, nên chờ đe tan hẳn: hiện sớm thì cột sáng đâm xuyên qua đe
	reward.global_position = seat
	reward.reveal()
	finished.emit()


func _release_fire() -> void:
	create_tween().tween_property(rumble, ^"volume_db", SILENT_DB, release_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	for ember: StoryEmber in embers:
		if ember.visible:
			ember.resize(0.0, release_time)
			ember.fly(ember.global_position + Vector3.UP * release_height, release_time, 0.0, Tween.EASE_IN).finished.connect(ember.hide)


## Lửa đi rồi thì xác nguội thành tro. Chỉ phủ thêm một lớp từ bên ngoài, không đụng vào vật liệu hay code của trùm
func _cool_body() -> void:
	if not is_instance_valid(fight.boss):
		return
	ash.albedo_color.a = 0.0
	for part: Node in fight.boss.find_children("*", "GeometryInstance3D", true, false):
		if part is CPUParticles3D:
			(part as CPUParticles3D).emitting = false
		elif part is MeshInstance3D:
			(part as MeshInstance3D).material_overlay = ash
	create_tween().tween_property(ash, ^"albedo_color:a", ash_cover, release_time)


func _toward_body(from: Vector3) -> Vector3:
	var way: Vector3 = _body - from
	way.y = 0.0
	return way.normalized() if way.length() > 0.5 else Vector3.LEFT


func _fox() -> Node3D:
	var collector: Node = get_tree().get_first_node_in_group(PickupCollector.GROUP)
	return collector.owner as Node3D if collector != null else null


func _pause(time: float) -> void:
	await create_tween().tween_interval(maxf(time, 0.01)).finished
