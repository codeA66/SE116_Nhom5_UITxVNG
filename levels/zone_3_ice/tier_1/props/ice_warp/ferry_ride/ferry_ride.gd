class_name FerryRide
extends Node
## Cảnh đi phà: cáo bước lên phà → phà chạy ra biển → tối màn → phà cập bến đảo kia → cáo bước xuống bến.
## Gắn làm con của thuyền (Node3D gốc ở mặt nước, +Z hướng ra biển). Người chơi không tự đi lên phà được:
## chỉ cảnh này đặt cáo lên sàn (node Deck của thuyền).

signal finished

@export_group("Lên phà")
@export_range(0.1, 5.0, 0.05) var board_time: float = 0.8
## Độ cao vòng bước lên (m), người chơi không nhảy được nên chỉ là bước nhỏ
@export_range(0.0, 2.0, 0.05) var step_height: float = 0.4
## Quãng bước qua mép thuyền (m): vòng cung chỉ nằm trong quãng này, phần còn lại đi phẳng trên cầu tàu
@export_range(0.1, 5.0, 0.05) var step_length: float = 1.2
## Tốc độ đi bộ lúc lên / xuống (m/s): đường dài hơn board_time / leave_time cho phép thì kéo dài thời gian
@export_range(0.5, 20.0, 0.1) var walk_speed: float = 5.0
@export_group("Chạy")
@export_range(0.0, 50.0, 0.5) var sail_distance: float = 6.0
@export_range(0.1, 10.0, 0.1) var sail_time: float = 2.0
@export_group("Cập bến")
## Khoảng cách từ điểm đến (đầu cầu tàu phía đảo) ra tới gốc thuyền khi cập bến (m).
## Mọi bến tier 1 dựng cùng khuôn: thuyền đậu cách điểm đến 7,4 m (hub: Arrive -13, Boat -20,4)
@export_range(0.0, 20.0, 0.1) var dock_gap: float = 8.0
## Gốc thuyền thấp hơn mặt bến (m), giống lúc đặt thuyền ở bến đi
@export_range(0.0, 3.0, 0.05) var dock_depth: float = 0.7
@export_range(0.1, 5.0, 0.05) var leave_time: float = 0.6
## Thuyền khác đậu trong bán kính này quanh chỗ cập bến (m) bị ẩn lúc phà này cập vào, tránh hai phà chồng nhau
@export_range(0.0, 20.0, 0.1) var occupied_radius: float = 4.0

var _playing: bool = false

@onready var _boat: Node3D = get_parent() as Node3D
@onready var _deck: Node3D = _boat.get_node(^"Deck") as Node3D


func is_playing() -> bool:
	return _playing


func play(player: Player, target: Node3D) -> void:
	if _playing:
		return
	_playing = true
	var home := _boat.global_transform
	# Tắt vật lý player: cảnh tự dời vị trí, không để trọng lực / FSM kéo lệch khỏi sàn phà
	player.set_controls_enabled(false)
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)

	await _step(player, player.global_position, _deck.global_position, board_time, true)
	await _sail(player, home, home.translated(home.basis.z.normalized() * sail_distance), Tween.EASE_IN)

	var dock := _dock_transform(target)
	# Thuyền đậu sẵn ở bến đích -> trạng thái hiện trước đó, để trả lại đúng (tuyến chưa mở thì vẫn ẩn)
	var hidden: Dictionary[Node3D, bool] = {}
	await SceneManager.run_in_dark(func() -> void:
		# lambda chép biến theo giá trị: gán lại sẽ mất, nên đổ vào Dictionary sẵn có (kiểu tham chiếu)
		hidden.merge(_hide_boats_at(dock.origin))
		_boat.global_transform = dock.translated(dock.basis.z.normalized() * sail_distance)
		player.teleport(_deck.global_position, -dock.basis.z)
		player.set_physics_process(false))
	await _sail(player, _boat.global_transform, dock, Tween.EASE_OUT)
	await _step(player, player.global_position, target.global_position, leave_time, false)

	player.teleport(target.global_position, -target.global_basis.z)
	player.set_physics_process(true)
	player.set_controls_enabled(true)
	# Đưa thuyền về bến cũ sau khi cáo đã xuống: lần sau đi tiếp được
	_boat.global_transform = home
	for boat: Node3D in hidden:
		if is_instance_valid(boat):
			boat.visible = hidden[boat]
	_playing = false
	finished.emit()


## Ẩn thuyền khác đang đậu gần chỗ cập bến (chỉ tìm một lần mỗi chuyến, không quét mỗi frame)
func _hide_boats_at(spot: Vector3) -> Dictionary[Node3D, bool]:
	var out: Dictionary[Node3D, bool] = {}
	for node in get_tree().get_nodes_in_group(IceWarpBoat.GROUP):
		var boat := node as Node3D
		if boat == null or boat == _boat or boat.global_position.distance_to(spot) > occupied_radius:
			continue
		out[boat] = boat.visible
		boat.visible = false
	return out


## Gốc thuyền ở bến đích: ngoài mép bến dock_gap, thấp hơn bến dock_depth, +Z quay ra biển (ngược hướng nhìn của điểm đến)
func _dock_transform(target: Node3D) -> Transform3D:
	var out := target.global_basis.z
	out.y = 0.0
	out = out.normalized() if not out.is_zero_approx() else Vector3.BACK
	var basis := Basis.looking_at(-out, Vector3.UP)
	var origin := target.global_position + out * dock_gap + Vector3.DOWN * dock_depth
	return Transform3D(basis, origin)


## Cáo đi từ a tới b, bước vòng cung qua mép thuyền (cuối đường nếu đang lên, đầu đường nếu đang xuống)
func _step(player: Player, from: Vector3, to: Vector3, duration: float, edge_at_end: bool) -> void:
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var length := flat.length()
	player.face_instantly(flat)
	player.play_anim(Player.ANIM_RUN)
	var arc := minf(step_length, length)
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(func(t: float) -> void:
		var along := t * length
		var into_arc := (along - (length - arc)) if edge_at_end else along
		var lift := sin(clampf(into_arc / arc, 0.0, 1.0) * PI) if arc > 0.0 else 0.0
		player.global_position = from.lerp(to, t) + Vector3.UP * step_height * lift,
		0.0, 1.0, maxf(duration, length / walk_speed))
	await tween.finished
	player.play_anim(Player.ANIM_IDLE)


## Thuyền chạy từ a tới b, cáo đứng trên Deck đi theo
func _sail(player: Player, from: Transform3D, to: Transform3D, ease_type: Tween.EaseType) -> void:
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.set_trans(Tween.TRANS_SINE).set_ease(ease_type)
	tween.tween_method(func(t: float) -> void:
		_boat.global_transform = from.interpolate_with(to, t)
		player.global_position = _deck.global_position, 0.0, 1.0, sail_time)
	await tween.finished
