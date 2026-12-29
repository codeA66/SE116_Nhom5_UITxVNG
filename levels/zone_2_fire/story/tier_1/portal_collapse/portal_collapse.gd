class_name PortalCollapse
extends Node3D
## Cổng xoáy sập sau khi cáo từ ký ức trở về: xoáy giật, đá nứt sáng, nổ tung, đá đổ lấp lối, bệ nghiêng và tối. Bụi tan thì
## phần thưởng hiện ra. Lần nạp khu sau thì cổng đã sập sẵn (theo cờ của ký ức), không diễn lại.
## Đặt node này cùng chỗ với cổng và SAU cổng, phần thưởng trong cây. Không gây sát thương, không khoá điều khiển.
## Hiệu năng: chỉ tween; đá chặn lối là một khối va chạm, chỉ bật khi đã sập.

signal collapsed

@export var memory: MemoryPortal
@export var portal: WarpPortal
## Phần của cổng sẽ đổ và tắt
@export var pedestal: Node3D
@export var disc: Node3D
## Viên đá năng lượng trên bệ
@export var stone: Node3D
@export var reward: CharmPickup
@export_group("Phần tử")
@export var rubble: Array[Node3D] = []
@export var block_shape: CollisionShape3D
@export var flash: OmniLight3D
@export var debris: CPUParticles3D
@export var dust: CPUParticles3D
@export var strain_sound: AudioStreamPlayer3D
@export var fall_sound: AudioStreamPlayer3D
@export_group("Nhịp")
@export_range(0.0, 5.0, 0.05, "suffix:s") var look_time: float = 0.35
@export_range(0.05, 5.0, 0.05, "suffix:s") var strain_time: float = 0.9
@export_range(0.05, 3.0, 0.05, "suffix:s") var fall_time: float = 0.5
@export_range(0.0, 1.0, 0.01, "suffix:s") var rubble_interval: float = 0.05
@export_range(0.0, 5.0, 0.05, "suffix:s") var dust_time: float = 0.9
@export_group("Hình")
@export var fallen_tilt: Vector3 = Vector3(-4.0, 3.0, -7.0)
@export_range(0.0, 3.0, 0.01, "suffix:m") var fallen_depth: float = 0.45
@export_range(0.5, 12.0, 0.1, "suffix:m") var rubble_height: float = 5.0
## Vật liệu phát sáng trên bệ, và thứ thay cho nó khi cổng đã chết
@export var glow_material: Material
@export var dead_material: Material
@export var flash_energy: float = 9.0
@export_range(0.0, 1.0, 0.05) var trauma: float = 0.55

var is_collapsed: bool = false


func _ready() -> void:
	_set_ruin_visible(false)
	if GameState.has_flag(memory.persistent_id):
		_show_ruin()
	else:
		memory.left.connect(_play, CONNECT_ONE_SHOT)


func _play() -> void:
	await _pause(look_time)
	strain_sound.play()
	flash.show()
	var strain: Tween = create_tween().set_parallel()
	strain.tween_property(flash, ^"light_energy", flash_energy, strain_time).from(0.0).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	strain.tween_method(_convulse, 0.0, 1.0, strain_time)
	await strain.finished
	_burst()
	await _pause(fall_time + dust_time)
	is_collapsed = true
	_give_reward()
	collapsed.emit()


## Xoáy co giật mỗi lúc một mạnh rồi phình ra trước khi nổ
func _convulse(weight: float) -> void:
	disc.scale = Vector3.ONE * (1.0 + sin(weight * weight * 34.0) * 0.22 * weight + 0.25 * weight * weight * weight)


func _burst() -> void:
	portal.shut_down()
	disc.hide()
	stone.hide()
	_darken_pedestal()
	ScreenShake.add_trauma_at(trauma, global_position, 12.0, 30.0)
	fall_sound.play()
	debris.restart()
	dust.restart()
	var fade: Tween = create_tween()
	fade.tween_property(flash, ^"light_energy", 0.0, fall_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fade.tween_callback(flash.hide)
	var fall: Tween = create_tween().set_parallel()
	fall.tween_property(pedestal, ^"rotation_degrees", fallen_tilt, fall_time).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	fall.tween_property(pedestal, ^"position:y", -fallen_depth, fall_time).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	for i: int in rubble.size():
		var rock: Node3D = rubble[i]
		var rest: float = rock.position.y
		# Nhấc lên ngay: chờ tới lượt mới nhấc thì đá nằm sẵn dưới đất một nhịp
		rock.position.y = rest + rubble_height
		rock.show()
		fall.tween_property(rock, ^"position:y", rest, fall_time).set_delay(i * rubble_interval).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	block_shape.set_deferred(&"disabled", false)


func _show_ruin() -> void:
	is_collapsed = true
	portal.shut_down(true)
	disc.hide()
	stone.hide()
	_darken_pedestal()
	pedestal.rotation_degrees = fallen_tilt
	pedestal.position.y = -fallen_depth
	_set_ruin_visible(true)
	# Trễ một nhịp: phần thưởng phải sẵn sàng rồi mới hiện được
	_give_reward.call_deferred()


func _darken_pedestal() -> void:
	for node: Node in pedestal.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for i: int in mesh.get_surface_override_material_count():
			if mesh.get_active_material(i) == glow_material:
				mesh.set_surface_override_material(i, dead_material)


func _set_ruin_visible(value: bool) -> void:
	for rock: Node3D in rubble:
		rock.visible = value
	block_shape.set_deferred(&"disabled", not value)


## Đã có bùa này từ trước thì vật phẩm tự xoá: cổng vẫn sập, không có bản thứ hai
func _give_reward() -> void:
	if is_instance_valid(reward):
		reward.reveal()


func _pause(time: float) -> void:
	await create_tween().tween_interval(maxf(time, 0.01)).finished
