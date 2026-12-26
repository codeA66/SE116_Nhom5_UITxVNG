class_name SnowMortar
extends Enemy
## Pháo Tuyết (map băng): yêu tinh băng đứng cạnh pháo cối, không di chuyển. Hành vi bắn nằm ở state MortarAttack.
## Không bị đẩy lùi, không bị gió thổi: luôn đứng nguyên chỗ đặt. Đạn (MortarShell) lấy từ ObjectPool.
## Model tách phần (Barrel, Body, Head, Arm_L/R...) nên animation tạo bằng code như người tuyết.

signal shell_fired(point: Vector3)
signal shell_landed(point: Vector3)

## Độ dài clip Windup (s); state tua nhanh / chậm cho khớp windup_time trong MortarAttackData
const WINDUP_CLIP := 0.6
const FIRE_CLIP := 0.45
const RAY_UP := 1.0
const RAY_DOWN := 8.0

@export_group("Báo hiệu nạp đạn")
## Độ sáng pha lê miệng nòng ở cuối lúc nạp đạn: giúp người chơi để ý pháo sắp bắn trên nền tuyết trắng
@export var windup_glow_energy: float = 6.0
## Độ sáng ngay sau phát bắn (tắt nhanh rồi hồi về mức chờ)
@export var fire_glow_energy: float = 0.3

var _ray: PhysicsRayQueryParameters3D

@onready var _skin: Node3D = $Model/Visual/MortarSkin
@onready var _muzzle: Node3D = _skin.find_child("Muzzle", true, false) as Node3D
@onready var _pool: ObjectPool = $ShellPool


func _ready() -> void:
	# Pool để initial_size 0 trong scene: gắn signal trước rồi mới tạo sẵn (pool _ready chạy trước quái)
	_pool.configure_instance = func(node: Node) -> void:
		(node as MortarShell).landed.connect(_on_shell_landed)
	_pool.reserve(2)
	_build_animations()
	super()
	# Quái đứng yên: tắt lực ngoài (gió...) ngay từ đầu
	external_forces_enabled = false
	_ray = PhysicsRayQueryParameters3D.new()
	_ray.exclude = [get_rid()]


func _pre_state_update(delta: float) -> void:
	super(delta)
	# Không bao giờ trượt ngang: mọi nguồn vận tốc ngang (đẩy, tách đám) bị xoá trước khi move_and_slide
	velocity.x = 0.0
	velocity.z = 0.0


func move_toward_direction(_direction: Vector3, _delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0


func resists_knockback() -> bool:
	return true


## Bắn một quả về điểm aim (chỗ cáo đứng lúc bắn), rơi xuống mặt sàn ngay dưới điểm đó
@warning_ignore("shadowed_variable_base_class")
func fire_shell(aim: Vector3, data: MortarAttackData) -> void:
	var point := _ground_below(aim, data.ground_mask)
	var shell := _pool.acquire() as MortarShell
	shell.launch(_muzzle.global_position, point, data, self.data.attack, self)
	shell_fired.emit(point)


## Clip hành động (Windup / Fire) còn đang chạy không
func is_action_playing() -> bool:
	return _anim.is_playing() and _anim.current_animation != &"Idle"


func play_windup(windup_time: float) -> void:
	play_action(&"Windup", WINDUP_CLIP / maxf(windup_time, 0.05), 0.0)


func _ground_below(aim: Vector3, mask: int) -> Vector3:
	_ray.collision_mask = mask
	_ray.from = aim + Vector3.UP * RAY_UP
	_ray.to = aim + Vector3.DOWN * RAY_DOWN
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	return hit.position if not hit.is_empty() else aim


func _on_shell_landed(shell: MortarShell, point: Vector3) -> void:
	_pool.release(shell)
	shell_landed.emit(point)


func _build_animations() -> void:
	_anim.root_node = ^".."
	var barrel := _skin.find_child("Barrel", true, false) as Node3D
	var body := _skin.find_child("Body", true, false) as Node3D
	var head := _skin.find_child("Head", true, false) as Node3D
	var arm_r := _skin.find_child("Arm_R", true, false) as Node3D
	var arm_l := _skin.find_child("Arm_L", true, false) as Node3D
	var carriage := _skin.find_child("Carriage", true, false) as Node3D
	var glow := _skin.find_child("MuzzleGlow", true, false) as Node3D
	var library := AnimationLibrary.new()
	var idle := _clip(library, &"Idle", 1.6)
	idle.loop_mode = Animation.LOOP_LINEAR
	var windup := _clip(library, &"Windup", WINDUP_CLIP)
	var fire := _clip(library, &"Fire", FIRE_CLIP)
	var hurt := _clip(library, &"Hurt", 0.3)
	var death := _clip(library, &"Death", 0.8)
	var neutral := _clip(library, &"RESET", 0.05)

	for part: Node3D in [body, head, arm_r, arm_l, barrel]:
		_rotation(neutral, part, [0.0], [Vector3.ZERO])
	_rotation(idle, body, [0.0, 0.8, 1.6], [Vector3.ZERO, Vector3(0.04, 0, 0.03), Vector3.ZERO])
	_rotation(idle, head, [0.0, 0.8, 1.6], [Vector3.ZERO, Vector3(-0.05, 0, -0.06), Vector3.ZERO])
	_scale(idle, glow, [0.0, 0.8, 1.6], [1.0, 1.25, 1.0])
	_scale(neutral, glow, [0.0], [1.0])
	_scale(neutral, carriage, [0.0], [1.0])

	# Nạp đạn: tay phải giơ cao, nòng hạ thấp một chút, pha lê miệng pháo bùng to
	var raised := Vector3(-2.2, 0, 0.3)
	_rotation(windup, arm_r, [0.0, WINDUP_CLIP], [Vector3.ZERO, raised])
	_rotation(windup, body, [0.0, WINDUP_CLIP], [Vector3.ZERO, Vector3(0.12, 0.2, 0)])
	_rotation(windup, barrel, [0.0, WINDUP_CLIP], [Vector3.ZERO, Vector3(-0.12, 0, 0)])
	_scale(windup, glow, [0.0, WINDUP_CLIP], [1.0, 1.8])
	# Bắn: tay đập xuống, nòng giật mạnh về sau rồi về, bệ pháo nén lại
	_rotation(fire, arm_r, [0.0, 0.08, FIRE_CLIP], [raised, Vector3(0.4, 0, 0.1), Vector3.ZERO])
	_rotation(fire, body, [0.0, 0.08, FIRE_CLIP], [Vector3(0.12, 0.2, 0), Vector3(-0.1, -0.1, 0), Vector3.ZERO])
	_rotation(fire, barrel, [0.0, 0.06, FIRE_CLIP], [Vector3(-0.12, 0, 0), Vector3(0.3, 0, 0), Vector3.ZERO])
	_scale(fire, glow, [0.0, 0.06, FIRE_CLIP], [1.8, 0.3, 1.0])
	_scale(fire, carriage, [0.0, 0.06, FIRE_CLIP], [1.0, 0.88, 1.0], true)

	_rotation(hurt, body, [0.0, 0.08, 0.3], [Vector3.ZERO, Vector3(-0.25, 0, 0.12), Vector3.ZERO])
	_rotation(hurt, head, [0.0, 0.08, 0.3], [Vector3.ZERO, Vector3(-0.2, 0, -0.15), Vector3.ZERO])
	_rotation(death, body, [0.0, 0.25, 0.8], [Vector3.ZERO, Vector3(-0.15, 0, 0), Vector3(0.2, 0, 1.3)])
	_rotation(death, barrel, [0.0, 0.8], [Vector3.ZERO, Vector3(0.7, 0, 0)])
	_scale(death, glow, [0.0, 0.5], [1.0, 0.0])
	_build_glow_tracks(glow as MeshInstance3D, idle, windup, fire, neutral)
	var body_path := NodePath("%s:position" % get_path_to(body))
	_track(death, body_path, [0.0, 0.8], [body.position, body.position - Vector3.UP * 0.25])
	_track(neutral, body_path, [0.0], [body.position])
	_anim.add_animation_library(&"", library)


## Độ sáng miệng nòng theo từng clip. Vật liệu phát sáng dùng chung với viên ngọc trên má pháo và với
## các con Pháo Tuyết khác, nên mỗi con giữ một bản sao riêng gắn vào material_override của MuzzleGlow.
func _build_glow_tracks(glow: MeshInstance3D, idle: Animation, windup: Animation, fire: Animation, neutral: Animation) -> void:
	if glow == null or glow.mesh == null:
		return
	var source := glow.get_active_material(0) as StandardMaterial3D
	if source == null:
		return
	var material := source.duplicate() as StandardMaterial3D
	glow.material_override = material
	var rest := material.emission_energy_multiplier
	var path := NodePath("%s:material_override:emission_energy_multiplier" % get_path_to(glow))
	_track(neutral, path, [0.0], [rest])
	_track(idle, path, [0.0, 0.8, 1.6], [rest, rest * 1.3, rest])
	_track(windup, path, [0.0, WINDUP_CLIP], [rest, windup_glow_energy])
	_track(fire, path, [0.0, 0.06, FIRE_CLIP], [windup_glow_energy, fire_glow_energy, rest])


func _clip(library: AnimationLibrary, clip_name: StringName, length: float) -> Animation:
	var clip := Animation.new()
	clip.length = length
	library.add_animation(clip_name, clip)
	return clip


func _rotation(clip: Animation, part: Node3D, times: Array[float], offsets: Array[Vector3]) -> void:
	var values: Array = []
	for offset in offsets:
		values.append(part.rotation + offset)
	_track(clip, NodePath("%s:rotation" % get_path_to(part)), times, values)


## only_y: chỉ nén theo chiều cao (bệ pháo), còn lại phóng đều
func _scale(clip: Animation, part: Node3D, times: Array[float], factors: Array[float], only_y: bool = false) -> void:
	var values: Array = []
	for f in factors:
		values.append(part.scale * (Vector3(1.0, f, 1.0) if only_y else Vector3.ONE * f))
	_track(clip, NodePath("%s:scale" % get_path_to(part)), times, values)


func _track(clip: Animation, path: NodePath, times: Array[float], values: Array) -> void:
	var track := clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(track, path)
	for index in times.size():
		clip.track_insert_key(track, times[index], values[index])
