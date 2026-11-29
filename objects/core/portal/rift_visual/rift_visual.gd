class_name RiftVisual
extends PortalVisual
## Cổng vết nứt không gian (cổng chuyển tier trong map).
## Điều phối nhịp rách để gameplay chỉ nhận cổng sau khi phần mở đã xong.

enum Phase { CRACK, TEAR, IDLE, ENTER }

@export_group("Nhịp")
@export_range(0.0, 2.0, 0.01) var crack_time: float = 0.60
@export_range(0.0, 2.0, 0.01) var tear_time: float = 0.50
@export_range(0.0, 0.30, 0.01) var enter_time: float = 0.18
@export_group("Hình")
@export var aperture_size: Vector2 = Vector2(1.92, 2.95)
@export var tint: Color = Color(0.22, 0.89, 0.75)
@export_range(0, 5, 1) var shard_count: int = 4
@export_range(0, 8, 1) var mote_count: int = 5
@export_range(0.0, 0.04, 0.001) var distortion: float = 0.015
@export_range(0.0, 3.0, 0.05) var spill_energy: float = 0.72
@export_range(0.0, 8.0, 0.05) var spill_range: float = 3.25
## Độ sáng vũng sáng dưới sàn khi cổng mở hẳn
@export_range(0.0, 2.0, 0.01) var floor_glow: float = 0.5

var _material: ShaderMaterial
var _floor_material: ShaderMaterial
var _cue: Tween
var _phase: Phase = Phase.IDLE

@onready var _surface: MeshInstance3D = $Surface
@onready var _spill: OmniLight3D = $Spill
@onready var _floor: MeshInstance3D = $FloorGlow
@onready var _crack_audio: AudioStreamPlayer3D = $CrackAudio
@onready var _open_audio: AudioStreamPlayer3D = $OpenAudio
@onready var _idle_audio: AudioStreamPlayer3D = $IdleAudio
@onready var _enter_audio: AudioStreamPlayer3D = $EnterAudio


func _ready() -> void:
	_material = _surface.material_override as ShaderMaterial
	_floor_material = _floor.material_override as ShaderMaterial
	_apply_shape()
	configure_tint(tint)
	show_idle()


func configure_tint(color: Color) -> void:
	if _material == null:
		tint = color
		return
	tint = color
	_material.set_shader_parameter(&"tint", tint)
	_floor_material.set_shader_parameter(&"glow_color", tint)
	_spill.light_color = tint


func set_available(available: bool) -> void:
	if available:
		show_idle()
	else:
		_cancel()
		hide()


func play_opening() -> void:
	_cancel()
	show()
	_set_pose(Phase.CRACK, 0.0)
	_play(_crack_audio)
	# Bước vật lý giữ nhịp đầu khỏi nhận cả thời gian của frame nạp khu.
	_cue = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_cue.tween_method(_set_pose_progress, 0.0, 1.0, maxf(crack_time, 0.0))
	_cue.tween_callback(_begin_tear)
	_cue.tween_method(_set_pose_progress, 0.0, 1.0, maxf(tear_time, 0.0))
	_cue.tween_callback(_finish_opening)


func show_idle() -> void:
	_cancel()
	show()
	_set_pose(Phase.IDLE, 1.0)
	_play(_idle_audio)


func play_entry() -> float:
	_cancel()
	show()
	_set_pose(Phase.ENTER, 0.0)
	_play(_enter_audio)
	var duration: float = clampf(enter_time, 0.0, 0.30)
	_cue = create_tween().set_ignore_time_scale()
	_cue.tween_method(_set_pose_progress, 0.0, 1.0, duration)
	_cue.tween_callback(_finish_entry)
	return duration


func show_sample(phase: Phase, progress: float) -> void:
	_cancel()
	show()
	_set_pose(phase, clampf(progress, 0.0, 1.0))
	_material.set_shader_parameter(&"motion", 0.0)


func _apply_shape() -> void:
	var extent: Vector2 = Vector2(maxf(absf(aperture_size.x), 0.05), maxf(absf(aperture_size.y), 0.05))
	_surface.position.y = extent.y * 0.50
	_surface.scale = Vector3(extent.x, extent.y, 1.0)
	_spill.position.y = extent.y * 0.24
	_spill.omni_range = maxf(spill_range, 0.02)
	_material.set_shader_parameter(&"shard_count", clampi(shard_count, 0, 5))
	_material.set_shader_parameter(&"mote_count", clampi(mote_count, 0, 8))
	_material.set_shader_parameter(&"distortion", clampf(distortion, 0.0, 0.04))


func _set_pose(phase: Phase, progress: float) -> void:
	_phase = phase
	_material.set_shader_parameter(&"phase", int(phase))
	_set_pose_progress(progress)


func _set_pose_progress(progress: float) -> void:
	_material.set_shader_parameter(&"progress", progress)
	match _phase:
		Phase.CRACK:
			_spill.light_energy = spill_energy * progress * 0.28
		Phase.TEAR:
			_spill.light_energy = spill_energy * lerpf(0.28, 1.0, progress)
		Phase.IDLE:
			_spill.light_energy = spill_energy
		Phase.ENTER:
			_spill.light_energy = spill_energy * (1.0 + sin(progress * PI) * 1.30)
	# Vũng sáng dưới sàn bám theo độ sáng cổng
	var strength: float = _spill.light_energy / maxf(spill_energy, 0.001)
	_floor_material.set_shader_parameter(&"energy", floor_glow * strength)
	_floor.visible = strength > 0.01


func _begin_tear() -> void:
	_set_pose(Phase.TEAR, 0.0)
	_play(_open_audio)


func _finish_opening() -> void:
	_cue = null
	_set_pose(Phase.IDLE, 1.0)
	_play(_idle_audio)
	opened.emit()


func _finish_entry() -> void:
	_cue = null
	_set_pose(Phase.IDLE, 1.0)
	entry_finished.emit()


func _cancel() -> void:
	if _cue:
		_cue.kill()
		_cue = null
	_crack_audio.stop()
	_open_audio.stop()
	_idle_audio.stop()
	_enter_audio.stop()
	_material.set_shader_parameter(&"motion", 1.0)


func _play(slot: AudioStreamPlayer3D) -> void:
	if slot.stream != null:
		slot.play()
