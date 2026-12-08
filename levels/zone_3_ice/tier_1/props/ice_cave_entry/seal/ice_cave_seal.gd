class_name IceCaveSeal
extends StaticBody3D
## Đống đá bít miệng hang: Thổi Gió trúng thì đá văng theo hướng gió, loé sáng, rung nhẹ và lộ mặt cổng parabol trắng (Veil).
## Mở một lần là nhớ luôn (persistent_id, ghi cả vào bản chụp checkpoint nên chết cũng không bít lại).
## Cổng đi vào phía sau (IceCaveEntry) đặt required_flag = persistent_id để chỉ chuyển cảnh khi đá đã vỡ.
## Gốc ở mặt sàn giữa miệng hang, +Z hướng ra ngoài (cùng quy ước với IceCaveEntry).
## Cách bắt cú thổi và quỹ đạo đá văng giống SecretWall của map Gió. Không có _process: mọi chuyển động chạy bằng tween.
## Gợi ý câu đố (luật map 9): lúc còn bít, gió tuyết rò qua khe đá (WindLeak) cho thấy phía sau là khoảng trống, gió thổi được.

signal opened

## Cờ lưu đã mở. Phải đặt (cổng phía sau dựa vào cờ này)
@export var persistent_id: StringName

@export_group("Vỡ")
@export_range(0.1, 4.0, 0.05) var debris_time: float = 1.1
## Quãng văng ngang theo hướng gió và độ cao vọt lên của đá (m)
@export_range(0.0, 12.0, 0.1) var debris_reach: float = 3.5
@export_range(0.0, 6.0, 0.1) var debris_lift: float = 1.4
@export_range(0.0, 1.0, 0.01) var break_trauma: float = 0.35
@export_range(0.0, 20.0, 0.1) var flash_energy: float = 5.0
@export_range(0.05, 2.0, 0.05) var flash_time: float = 0.5
## Thời gian mặt cổng trắng hiện dần sau khi đá vỡ
@export_range(0.05, 3.0, 0.05) var veil_fade_time: float = 0.8

var is_open: bool = false

## Vị trí / xoay / cỡ ban đầu của từng tảng đá, để bít lại khi save bị thay (đá đã văng đi lúc vỡ)
var _rock_rest: Dictionary[Node3D, Transform3D] = {}

@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _rocks: Node3D = $Rocks
@onready var _veil: GeometryInstance3D = $Veil
@onready var _flash: OmniLight3D = $Flash
@onready var _receiver: WindReceiverComponent = $WindReceiver
@onready var _leak: CPUParticles3D = $WindLeak


func _ready() -> void:
	_flash.light_energy = 0.0
	if persistent_id.is_empty():
		push_error("%s chưa đặt persistent_id" % get_path())
	for child: Node in _rocks.get_children():
		var chunk := child as Node3D
		if chunk:
			_rock_rest[chunk] = chunk.transform
	_receiver.pushed.connect(_on_wind)
	# Nạp save khác / xoá save mà không nạp lại scene: đồng bộ lại theo cờ (giống Checkpoint)
	GameState.progress_replaced.connect(_apply_saved_state)
	_apply_saved_state()


func _exit_tree() -> void:
	if GameState.progress_replaced.is_connected(_apply_saved_state):
		GameState.progress_replaced.disconnect(_apply_saved_state)


## Đặt ngay trạng thái mở / bít theo cờ trong save, không chạy hiệu ứng
func _apply_saved_state() -> void:
	if not persistent_id.is_empty() and GameState.has_flag(persistent_id):
		_set_open_state()
		_set_reveal(1.0)
	else:
		_set_closed_state()


## Mở từ code (test, cutscene)
func open(direction: Vector3 = Vector3.ZERO) -> void:
	if is_open:
		return
	if not persistent_id.is_empty():
		GameState.set_flag_permanent(persistent_id)
	_set_open_state()
	_play_break(direction)
	_veil.show()
	create_tween().tween_method(_set_reveal, 0.0, 1.0, veil_fade_time).set_delay(debris_time * 0.3)
	opened.emit()


func _on_wind(impulse: Vector3) -> void:
	if not is_open:
		open(impulse)


func _set_open_state() -> void:
	is_open = true
	_shape.set_deferred(&"disabled", true)
	_receiver.set_deferred(&"monitorable", false)
	_rocks.hide()
	_veil.show()
	_leak.emitting = false
	_leak.hide()


func _set_closed_state() -> void:
	is_open = false
	_shape.set_deferred(&"disabled", false)
	_receiver.set_deferred(&"monitorable", true)
	for chunk: Node3D in _rock_rest:
		if is_instance_valid(chunk):
			chunk.transform = _rock_rest[chunk]
	_rocks.show()
	_set_reveal(0.0)
	_veil.hide()
	_leak.show()
	_leak.emitting = true


## Đá văng theo hướng gió rồi rơi và thu nhỏ; xong thì ẩn để không còn lượt vẽ
func _play_break(direction: Vector3) -> void:
	var push := direction
	push.y = 0.0
	var outward := global_basis.z
	outward.y = 0.0
	outward = outward.normalized()
	push = push.normalized() if push.length() > 0.001 else outward
	# Người chơi luôn thổi từ ngoài vào: lật hướng ra phía ngoài miệng hang để đá văng trước camera, không xuyên vào núi
	if push.dot(outward) < 0.0:
		push = push - 2.0 * push.dot(outward) * outward
	_rocks.show()
	var flight := create_tween().set_parallel()
	var chunks := _rocks.get_children()
	for index: int in range(chunks.size()):
		var chunk := chunks[index] as Node3D
		if chunk == null:
			continue
		# Lệch hướng cố định theo thứ tự đá: lần vỡ nào cũng giống nhau, không cần RNG
		var spread := float(index) / maxf(float(chunks.size() - 1), 1.0) - 0.5
		var side := global_basis.x * spread * debris_reach * 0.6
		var start := chunk.position
		var end := start + _rocks.global_basis.inverse() * (push * debris_reach * (0.55 + absf(spread)) + side)
		end.y = 0.0
		flight.tween_method(_fly_chunk.bind(chunk, start, end), 0.0, 1.0, debris_time)
		flight.tween_property(chunk, ^"rotation", chunk.rotation + Vector3(spread * 6.0, 3.0 + spread, spread * 4.0), debris_time)
		flight.tween_property(chunk, ^"scale", chunk.scale * 0.05, debris_time * 0.4).set_delay(debris_time * 0.6)
	flight.chain().tween_callback(_rocks.hide)
	_flash.light_energy = flash_energy
	create_tween().tween_property(_flash, ^"light_energy", 0.0, flash_time)
	ScreenShake.add_trauma(break_trauma)


## Quỹ đạo parabol: vọt lên debris_lift ở giữa đường rồi rơi xuống sàn
func _fly_chunk(t: float, chunk: Node3D, start: Vector3, end: Vector3) -> void:
	var point := start.lerp(end, 1.0 - pow(1.0 - t, 2.0))
	point.y = lerpf(start.y, end.y, t) + sin(t * PI) * debris_lift
	chunk.position = point


func _set_reveal(value: float) -> void:
	var mat := _veil.material_override as ShaderMaterial
	if mat:
		mat.set_shader_parameter(&"reveal", value)
