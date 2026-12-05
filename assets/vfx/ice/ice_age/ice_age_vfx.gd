class_name IceAgeVfx
extends Node3D
## Hình ảnh chiêu Băng Giá: nghe IceAgeArea.spread_started rồi diễn sàn băng nứt lan ra, sóng xung kích, cụm gai
## pha lê mọc theo tuyến lan, bụi tuyết lúc dậm; đứng lại linger_time rồi gai vỡ thành mảnh, sàn tan, tự tắt hẳn.
## Mọi node tạo sẵn một lần (rebuild), mỗi lần ra chiêu chỉ đặt lại; không tạo / xoá node khi đang chơi.

## Tỉ lệ nhỏ nhất thay cho 0: basis suy biến (scale 0) làm Godot báo lỗi khi tính biến đổi
const MIN_SCALE := 0.001

## Vùng băng phát signal spread_started
@export var area: IceAgeArea
@export_group("Spikes")
## Mesh một gai (cân giữa, cao 1 m); trống = không vẽ gai
@export var spike_mesh: Mesh
## Số cụm gai rải trong vòng (mỗi cụm 1 gai chính + 2 gai phụ)
@export_range(0, 64) var spike_count: int = 18
## Chiều cao gai chính thấp nhất / cao nhất (m)
@export var spike_height_range: Vector2 = Vector2(1.4, 2.6)
## Gai phụ cao bằng chừng này lần gai chính
@export_range(0.1, 1.0, 0.05) var side_spike_ratio: float = 0.55
## Gai phụ lệch khỏi gai chính (m)
@export_range(0.0, 1.0, 0.05) var side_spike_offset: float = 0.3
## Gai mọc mất bao lâu kể từ lúc tuyến băng lan tới (s)
@export_range(0.01, 1.0, 0.01) var spike_grow_time: float = 0.12
@export_group("Timing")
## Gai và sàn đứng lại bao lâu sau khi lan xong (s)
@export_range(0.0, 10.0, 0.05) var linger_time: float = 1.0
## Thời gian vỡ / tan (s)
@export_range(0.05, 3.0, 0.05) var melt_time: float = 0.4
@export_group("Shake")
## Độ rung màn hình lúc dậm (0 = tắt)
@export_range(0.0, 1.0, 0.05) var shake_trauma: float = 0.35

var _clusters: Array[Node3D] = []
var _heights: PackedFloat32Array = []
var _tween: Tween
var _playing: bool = false
var _rng := RandomNumberGenerator.new()

@onready var _floor: MeshInstance3D = $Floor
@onready var _floor_mat: ShaderMaterial = _floor.material_override as ShaderMaterial
@onready var _wave: MeshInstance3D = $Wave
@onready var _spike_root: Node3D = $Spikes
@onready var _snow: GPUParticles3D = $Snow
@onready var _shards: GPUParticles3D = $Shards


func _ready() -> void:
	top_level = true
	_rng.randomize()
	if area:
		area.spread_started.connect(_on_spread_started)
	rebuild()


## Tạo lại cụm gai theo spike_count / spike_mesh (gọi khi đổi thông số lúc chạy)
func rebuild() -> void:
	_stop()
	for c in _clusters:
		c.free()
	_clusters.clear()
	if spike_mesh:
		for i in spike_count:
			var cluster := Node3D.new()
			for j in 3:
				var spike := MeshInstance3D.new()
				spike.mesh = spike_mesh
				spike.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				cluster.add_child(spike)
			_spike_root.add_child(cluster)
			_clusters.append(cluster)
	_heights.resize(_clusters.size())


func is_playing() -> bool:
	return _playing


func get_spike_count() -> int:
	return _clusters.size()


func _on_spread_started(origin: Vector3, radius: float, spread_time: float) -> void:
	global_position = origin
	global_rotation = Vector3.ZERO
	_playing = true
	visible = true
	_layout(radius)
	var spread := maxf(spread_time, 0.0)
	var grow := maxf(spread, 0.01)
	_floor.scale = Vector3(radius, 1.0, radius)
	_floor_mat.set_shader_parameter(&"fade", 0.0)
	_set_progress(0.0)
	_wave.scale = Vector3.ONE * MIN_SCALE
	_wave.visible = true
	_play_particles(_snow, radius * 0.5)
	if shake_trauma > 0.0:
		ScreenShake.add_trauma(shake_trauma)
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.tween_method(_set_progress, 0.0, 1.0, grow)
	_tween.tween_property(_wave, ^"scale", Vector3(radius, 1.0, radius), grow).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	for i in _clusters.size():
		var cluster := _clusters[i]
		# Cụm gai mọc đúng lúc tuyến băng lan tới chỗ nó
		var delay := spread * (Vector2(cluster.position.x, cluster.position.z).length() / maxf(radius, 0.01))
		_tween.tween_property(cluster, ^"scale", Vector3(1.0, _heights[i], 1.0), spike_grow_time).set_delay(delay) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.chain().tween_callback(_wave.hide)
	_tween.chain().tween_interval(linger_time)
	_tween.chain().tween_callback(_play_particles.bind(_shards, radius * 0.7))
	_tween.tween_property(_spike_root, ^"scale", Vector3(1.0, MIN_SCALE, 1.0), melt_time).set_ease(Tween.EASE_IN)
	_tween.tween_method(_set_fade, 0.0, 1.0, melt_time)
	# Chờ mảnh vỡ rơi hết rồi mới tắt hẳn
	_tween.chain().tween_interval(_shards.lifetime)
	_tween.chain().tween_callback(_stop)


func _layout(radius: float) -> void:
	_spike_root.scale = Vector3.ONE
	var lo := minf(spike_height_range.x, spike_height_range.y)
	var hi := maxf(spike_height_range.x, spike_height_range.y)
	for i in _clusters.size():
		var cluster := _clusters[i]
		# Rải đều theo diện tích (sqrt) để gai không dồn ở tâm
		var dist := radius * sqrt(_rng.randf_range(0.05, 1.0))
		var angle := _rng.randf() * TAU
		cluster.position = Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		# Nghiêng ra ngoài như bị đẩy từ tâm
		cluster.rotation = Vector3(0.0, -angle, _rng.randf_range(-0.3, -0.05))
		cluster.scale = Vector3(1.0, MIN_SCALE, 1.0)
		_heights[i] = _rng.randf_range(lo, hi)
		var spikes := cluster.get_children()
		# Mesh gai cân giữa: nâng nửa chiều cao để gốc chạm sàn
		(spikes[0] as Node3D).transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0))
		for j in [1, 2]:
			var side := spikes[j] as Node3D
			var a := _rng.randf() * TAU
			side.position = Vector3(cos(a) * side_spike_offset, 0.5 * side_spike_ratio, sin(a) * side_spike_offset)
			side.rotation = Vector3(cos(a) * 0.45, 0.0, -sin(a) * 0.45)
			side.scale = Vector3(0.7, side_spike_ratio, 0.7)


func _play_particles(p: GPUParticles3D, ring: float) -> void:
	var mat := p.process_material as ParticleProcessMaterial
	if mat:
		mat.emission_ring_radius = maxf(ring, 0.05)
		mat.emission_ring_inner_radius = 0.0
	p.restart()


func _set_progress(v: float) -> void:
	_floor_mat.set_shader_parameter(&"progress", v)


func _set_fade(v: float) -> void:
	_floor_mat.set_shader_parameter(&"fade", v)


func _stop() -> void:
	if _tween:
		_tween.kill()
	_playing = false
	visible = false
