extends Node3D
## Test cập bến phà (FerryRide) khi bến đích đã có phà đậu sẵn.
##  UC1 Bến đích có phà đậu: lúc phà đang chở cáo ở gần chỗ đậu thì phà đậu sẵn phải ẩn (không có khung hình nào
##      hai phà cùng hiện mà chồng lên nhau). Đi xong: phà đậu sẵn hiện lại, phà vừa chở về bến cũ.
##  UC2 Phà đậu sẵn đang ẩn từ trước (tuyến chưa mở): đi xong vẫn ẩn.
##  UC3 Phà ở xa bến đích (> 3 m) không bị ẩn; bến đích không có phà thì cảnh đi phà vẫn chạy bình thường.
## Không ghi save thật.

const BOAT_SCENE: PackedScene = preload("res://levels/zone_3_ice/tier_1/props/ice_warp/boat/ice_warp_boat.tscn")
const PLAYER_SCENE: PackedScene = preload("res://entities/player/player.tscn")

var _failed: bool = false
var _player: Player


func _ready() -> void:
	if GameState.progress_changed.is_connected(SaveManager.save_game):
		GameState.progress_changed.disconnect(SaveManager.save_game)
	if GameState.progress_committed.is_connected(SaveManager.save_game):
		GameState.progress_committed.disconnect(SaveManager.save_game)
	SaveManager.block_saving()
	_run.call_deferred()


func _run() -> void:
	_build_floor()
	_player = PLAYER_SCENE.instantiate() as Player
	add_child(_player)
	(_player.get_node("HurtboxComponent") as HurtboxComponent).invulnerable = true
	await _t_overlap(true, "UC1")
	await _t_overlap(false, "UC2")
	await _t_far_and_empty()
	print("FERRY_DOCK_OVERLAP_CHECK " + ("FAILED" if _failed else "PASSED"))
	get_tree().quit(1 if _failed else 0)


func _build_floor() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	body.add_child(shape)
	add_child(body)


## Bến đi ở gốc, bến đến cách 60 m; trả [phà chở, điểm đến]
func _setup(name_suffix: String) -> Array:
	var target := Marker3D.new()
	target.name = "Arrive" + name_suffix
	target.add_to_group(IceWarpPoint.TARGET_GROUP)
	add_child(target)
	target.global_position = Vector3(60, 0, 0)
	var ride_boat := BOAT_SCENE.instantiate() as IceWarpBoat
	ride_boat.target_name = target.name
	add_child(ride_boat)
	ride_boat.global_position = Vector3(0, -0.7, 8)
	_player.global_position = Vector3(0, 0.1, 0)
	await _frames(5)
	return [ride_boat, target]


func _moored_at(ride_boat: IceWarpBoat, target: Node3D, offset: Vector3) -> IceWarpBoat:
	var moored := BOAT_SCENE.instantiate() as IceWarpBoat
	moored.target_name = &"Nowhere"
	add_child(moored)
	var ride := ride_boat.get_node("FerryRide") as FerryRide
	moored.global_transform = ride.call(&"_dock_transform", target)
	moored.global_position += offset
	return moored


func _t_overlap(start_visible: bool, label: String) -> void:
	var setup: Array = await _setup(label)
	var ride_boat := setup[0] as IceWarpBoat
	var target := setup[1] as Node3D
	var home := ride_boat.global_transform
	var moored := _moored_at(ride_boat, target, Vector3.ZERO)
	moored.visible = start_visible
	await _frames(2)
	var overlap_frames := [0]
	var hidden_seen := [false]
	var ride := ride_boat.get_node("FerryRide") as FerryRide
	var watch := func() -> void:
		if not ride.is_playing():
			return
		var close := ride_boat.global_position.distance_to(moored.global_position) < 3.0
		if close and moored.is_visible_in_tree():
			overlap_frames[0] += 1
		if not moored.visible:
			hidden_seen[0] = true
	get_tree().physics_frame.connect(watch)
	await ride.play(_player, target)
	get_tree().physics_frame.disconnect(watch)
	_check(overlap_frames[0] == 0, "%s không có khung hình nào hai phà cùng hiện chồng nhau (%d khung)" % [label, overlap_frames[0]])
	if start_visible:
		_check(hidden_seen[0], "%s phà đậu sẵn được ẩn trong lúc cập bến" % label)
	_check(moored.visible == start_visible, "%s đi xong phà đậu sẵn trở lại trạng thái hiện = %s" % [label, start_visible])
	_check(ride_boat.global_transform.origin.distance_to(home.origin) < 0.01, "%s phà vừa chở đã về bến cũ" % label)
	ride_boat.queue_free()
	moored.queue_free()
	target.queue_free()
	await _frames(3)


func _t_far_and_empty() -> void:
	var setup: Array = await _setup("UC3")
	var ride_boat := setup[0] as IceWarpBoat
	var target := setup[1] as Node3D
	var far := _moored_at(ride_boat, target, Vector3(0, 0, 12))
	await _frames(2)
	var far_hidden := [false]
	var ride := ride_boat.get_node("FerryRide") as FerryRide
	var watch := func() -> void:
		if not far.visible:
			far_hidden[0] = true
	get_tree().physics_frame.connect(watch)
	await ride.play(_player, target)
	get_tree().physics_frame.disconnect(watch)
	_check(not far_hidden[0], "UC3 phà cách bến đích 12 m không bị ẩn")
	_check(_player.global_position.distance_to(target.global_position) < 0.5, "UC3 cáo tới được bến đích")
	ride_boat.queue_free()
	far.queue_free()
	target.queue_free()
	await _frames(3)


func _check(ok: bool, label: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + label)
	if not ok:
		_failed = true


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
