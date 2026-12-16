class_name StepSpikeTrap
extends Area3D
## Bẫy gai dẫm: player bước lên ô -> ô sáng báo trong trigger_delay -> gai trồi lên đâm mọi mục tiêu đứng trên ô
## (player và quái) -> giữ active_duration -> thụt xuống -> nghỉ cooldown rồi mới kích hoạt lại.
## Mỗi mục tiêu chỉ trúng một lần mỗi lượt trồi. Chỉ player kích hoạt được, quái thì không.
## Hiệu năng: theo dõi mục tiêu bằng signal vào/ra; _physics_process chỉ chạy khi bẫy đang trong một lượt.

signal triggered
signal spikes_raised
signal spikes_lowered

enum Phase { IDLE, WARNING, ACTIVE, COOLDOWN }

@export_group("Kích thước")
## Kích thước ô (x, z) theo mét, không cần vuông
@export var size: Vector2 = Vector2(2.0, 2.0):
	set(value):
		size = Vector2(maxf(value.x, 0.1), maxf(value.y, 0.1))
		if is_node_ready():
			_build()
## Khoảng cách giữa các mũi gai
@export_range(0.2, 2.0, 0.05) var spike_spacing: float = 0.45:
	set(value):
		spike_spacing = value
		if is_node_ready():
			_build()
@export_range(0.1, 3.0, 0.05) var spike_height: float = 0.7
@export var spike_material: Material
@export var plate_material: Material

@export_group("Nhịp")
## Thời gian báo trước khi gai trồi (s). 0 = đâm ngay khi dẫm
@export_range(0.0, 100.0, 0.05) var trigger_delay: float = 0.4
## Gai giữ ở trên bao lâu (s)
@export_range(0.05, 10.0, 0.05) var active_duration: float = 0.8
## Nghỉ sau khi gai thụt xuống (s)
@export_range(0.0, 20.0, 0.05) var cooldown: float = 1.0
## Thời gian gai trồi lên / thụt xuống (chỉ là hình, sát thương tính ngay lúc trồi)
@export_range(0.01, 0.5, 0.01) var rise_time: float = 0.06

@export_group("Sát thương")
@export var damage: int = 100
@export var damage_type: DamageInfo.Type = DamageInfo.Type.PHYSICAL
@export var knockback: float = 5.0
## Bỏ qua bất tử của mục tiêu (kể cả dash). Mặc định không: dash qua được là một cách né
@export var ignore_invincibility: bool = false

@export_group("Báo hiệu")
@export var warning_color: Color = Color(1.0, 0.55, 0.1)
@export var active_color: Color = Color(1.0, 0.15, 0.05)
@export_range(0.0, 8.0, 0.1) var warning_energy: float = 2.5

## Gai thụt hẳn vẫn chừa chóp ló lên mặt ô để người chơi nhận ra bẫy
const RETRACTED_SCALE := 0.08
const SPIKE_SFX: AudioStream = preload("res://assets/audio/sfx/system/world/hazards/spike_trap_trigger.ogg")

var _phase: Phase = Phase.IDLE
var _timer: float = 0.0
var _inside: Array[HurtboxComponent] = []
var _hit_this_round: Array[HurtboxComponent] = []
var _plate_mat: StandardMaterial3D
var _tween: Tween
var _spike_sfx: AudioStreamPlayer3D

@onready var _plate: MeshInstance3D = $Plate
@onready var _spikes: MultiMeshInstance3D = $Spikes
@onready var _shape: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	_build()
	set_physics_process(false)
	if Engine.is_editor_hint():
		return
	_spike_sfx = AudioStreamPlayer3D.new()
	_spike_sfx.name = &"SpikeSound"
	_spike_sfx.stream = SPIKE_SFX
	_spike_sfx.bus = &"SFX"
	_spike_sfx.unit_size = 22.0
	_spike_sfx.max_distance = 32.0
	_spike_sfx.attenuation_filter_cutoff_hz = 20500.0
	_spike_sfx.attenuation_filter_db = 0.0
	add_child(_spike_sfx)
	monitorable = false
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)
	_set_spikes_up(false, true)


func _physics_process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	match _phase:
		Phase.WARNING:
			_raise()
		Phase.ACTIVE:
			_lower()
		Phase.COOLDOWN:
			_go_idle()


func get_phase() -> Phase:
	return _phase


func _on_area_entered(area: Area3D) -> void:
	var hurtbox := area as HurtboxComponent
	if hurtbox == null or _inside.has(hurtbox):
		return
	_inside.append(hurtbox)
	if _phase == Phase.ACTIVE:
		_hit(hurtbox)
	elif _phase == Phase.IDLE and _is_player(hurtbox):
		_start_warning()


func _on_area_exited(area: Area3D) -> void:
	var hurtbox := area as HurtboxComponent
	if hurtbox:
		_inside.erase(hurtbox)


func _start_warning() -> void:
	_phase = Phase.WARNING
	_timer = trigger_delay
	_set_glow(warning_color, warning_energy)
	triggered.emit()
	set_physics_process(true)
	if trigger_delay <= 0.0:
		_raise()


func _raise() -> void:
	_phase = Phase.ACTIVE
	_timer = active_duration
	_hit_this_round.clear()
	_set_glow(active_color, warning_energy)
	_set_spikes_up(true)
	if _spike_sfx != null:
		_spike_sfx.pitch_scale = randf_range(0.95, 1.06)
		_spike_sfx.play()
	spikes_raised.emit()
	for hurtbox in _inside.duplicate():
		_hit(hurtbox)


func _lower() -> void:
	_phase = Phase.COOLDOWN
	_timer = cooldown
	_set_glow(Color.BLACK, 0.0)
	_set_spikes_up(false)
	spikes_lowered.emit()


func _go_idle() -> void:
	_phase = Phase.IDLE
	set_physics_process(false)
	# Player vẫn đứng trên ô lúc hết nghỉ: kích hoạt lại, không bắt bước ra rồi vào
	for hurtbox in _inside:
		if is_instance_valid(hurtbox) and _is_player(hurtbox):
			_start_warning()
			return


func _hit(hurtbox: HurtboxComponent) -> void:
	if not is_instance_valid(hurtbox) or _hit_this_round.has(hurtbox) or not hurtbox.is_alive():
		return
	_hit_this_round.append(hurtbox)
	var direction := hurtbox.global_position - global_position
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		direction = hurtbox.global_basis.z
		direction.y = 0.0
	var info := DamageInfo.new(damage, damage_type, direction.normalized() * knockback, self)
	info.ignores_invincibility = ignore_invincibility
	hurtbox.receive_hit(info)


func _is_player(hurtbox: HurtboxComponent) -> bool:
	return hurtbox.owner is Player


func _set_spikes_up(up: bool, instant: bool = false) -> void:
	var target := Vector3(1.0, 1.0 if up else RETRACTED_SCALE, 1.0)
	if _tween:
		_tween.kill()
	if instant:
		_spikes.scale = target
		return
	_tween = create_tween()
	_tween.tween_property(_spikes, ^"scale", target, rise_time)


func _set_glow(color: Color, energy: float) -> void:
	if _plate_mat == null:
		return
	_plate_mat.emission_enabled = energy > 0.0
	_plate_mat.emission = color
	_plate_mat.emission_energy_multiplier = energy


## Dựng va chạm, tấm nền và lưới gai theo size. Mỗi bẫy có shape / mesh riêng để đổi size không ảnh hưởng bẫy khác.
func _build() -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, 1.0, size.y)
	_shape.shape = box
	_shape.position = Vector3(0.0, 0.5, 0.0)

	var plate := BoxMesh.new()
	plate.size = Vector3(size.x, 0.06, size.y)
	_plate.mesh = plate
	_plate.position = Vector3(0.0, 0.03, 0.0)
	# Material riêng mỗi bẫy vì màu báo hiệu đổi theo từng bẫy
	if plate_material is StandardMaterial3D:
		_plate_mat = (plate_material as StandardMaterial3D).duplicate()
	else:
		_plate_mat = StandardMaterial3D.new()
		_plate_mat.albedo_color = Color(0.55, 0.68, 0.78)
		_plate_mat.roughness = 0.4
	_plate.material_override = _plate_mat

	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = clampf(spike_spacing * 0.3, 0.04, 0.3)
	cone.height = spike_height
	cone.radial_segments = 5
	cone.rings = 1
	cone.material = spike_material
	var cols := maxi(int(size.x / spike_spacing), 1)
	var rows := maxi(int(size.y / spike_spacing), 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cone
	mm.instance_count = cols * rows
	var step := Vector2(size.x / cols, size.y / rows)
	var i := 0
	for c in cols:
		for r in rows:
			var p := Vector3(-size.x * 0.5 + step.x * (c + 0.5), spike_height * 0.5, -size.y * 0.5 + step.y * (r + 0.5))
			mm.set_instance_transform(i, Transform3D(Basis(), p))
			i += 1
	_spikes.multimesh = mm
	_spikes.position = Vector3(0.0, 0.0, 0.0)
	_spikes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
