extends Node3D
## Bàn thờ mở lối sang Pyralon sau khi người chơi đặt đủ ấn.

@export var altar: Tier3Altar
@export_file("*.tscn") var destination: String
@export var arrival: StringName
@export_group("Ánh sáng")
@export_range(0.1, 5.0) var descent_time: float = 0.65
@export_range(0.1, 5.0) var expansion_time: float = 1.25
@export_range(0.1, 3.0) var cover_time: float = 0.35
@export_group("Âm thanh")
@export var beam_sound: AudioStream = preload("res://assets/audio/ambience/pyralon_arena/pyralon_transfer_beam.ogg")
@export_range(-24.0, 12.0, 0.5) var beam_volume_db: float = 0.0

var _beam_player: AudioStreamPlayer

@onready var _interaction: InteractableComponent = $Interaction
@onready var _shot: CameraCutscene = $Shot
@onready var _beam: MeshInstance3D = $Beam
@onready var _cover: ColorRect = $Overlay/Cover


func _ready() -> void:
	_beam_player = AudioStreamPlayer.new()
	_beam_player.name = &"TransferBeamAudio"
	_beam_player.bus = &"SFX"
	add_child(_beam_player)
	_interaction.availability_check = _can_enter
	_interaction.interacted.connect(_start)
	_shot.shot_reached.connect(_illuminate)


func _exit_tree() -> void:
	if _beam_player != null and _beam_player.playing:
		_beam_player.stop()


func _can_enter(actor: Node3D) -> bool:
	var player: Player = actor as Player
	return player != null and player.controls_enabled and altar.is_complete() and not SceneManager.is_busy()


func _start(actor: Node3D) -> void:
	_interaction.enabled = false
	_shot.hold_indefinitely = true
	_shot.play_for(actor as Player)
	if not _shot.is_processing():
		_interaction.enabled = true


func _illuminate() -> void:
	var offset: Vector3 = _shot.player.global_position - global_position
	var radius: float = Vector2(offset.x, offset.z).length() + 1.5
	var height: float = (_beam.mesh as CylinderMesh).height
	_beam.position.y = height * 1.5
	_beam.scale = Vector3(0.3, 1.0, 0.3)
	_beam.show()
	if _beam_player != null and beam_sound != null:
		_beam_player.stream = beam_sound
		_beam_player.volume_db = beam_volume_db
		_beam_player.play()
	var light: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	light.tween_property(_beam, ^"position:y", height * 0.5, descent_time)
	light.tween_property(_beam, ^"scale", Vector3(radius, 1.0, radius), expansion_time)
	light.tween_property(_cover, ^"color:a", 1.0, cover_time)
	await light.finished
	await SceneManager.change_zone(destination, arrival)
	# Nếu tải khu thất bại, trả lại điều khiển để người chơi thử lại.
	if is_inside_tree():
		_cover.color.a = 0.0
		_beam.hide()
		_shot.cancel_playback()
		_interaction.enabled = true
