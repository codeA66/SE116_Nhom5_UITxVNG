class_name ActionSfxComponent
extends Node3D
## Phát âm thanh cho hành động của nhân vật theo sự kiện, âm thanh lấy từ ActionSfxSet.
## Nguồn sự kiện đều là signal (không kiểm tra mỗi frame):
##  - hitbox.activated -> "swing", hitbox.hit_applied -> "hit"
##  - state_machine.state_changed -> tên sự kiện theo state_events (Dash -> "roll", Hurt -> "hurt"...)
##  - hệ thống khác (animation call-method, nhặt đồ, tiếp đất...) gọi play(&"footstep") / play_land()
## Dùng vài AudioStreamPlayer3D tạo sẵn, phát xoay vòng, không tạo node mới mỗi lần.

@export var sfx: ActionSfxSet
@export var hitbox: HitboxComponent
@export var state_machine: StateMachine
## State -> sự kiện phát khi vừa vào state
@export var state_events: Dictionary[StringName, StringName] = {}
@export var swing_event: StringName = &"swing"
@export var hit_event: StringName = &"hit"
@export var land_event: StringName = &"land"
## Số tiếng phát chồng cùng lúc tối đa
@export_range(1, 8) var voices: int = 4
@export var bus: StringName = &"SFX"

var _players: Array[AudioStreamPlayer3D] = []
var _next_voice: int = 0


func _ready() -> void:
	for index: int in voices:
		var player := AudioStreamPlayer3D.new()
		player.bus = bus
		add_child(player)
		_players.append(player)
	if hitbox != null:
		hitbox.activated.connect(_on_hitbox_activated)
		hitbox.hit_applied.connect(_on_hit_applied)
	if state_machine != null and not state_events.is_empty():
		state_machine.state_changed.connect(_on_state_changed)


## Phát âm thanh của sự kiện; sự kiện chưa có file thì bỏ qua. Trả về true nếu có phát
func play(event: StringName) -> bool:
	if sfx == null or _players.is_empty():
		return false
	var stream := sfx.get_stream(event)
	if stream == null:
		return false
	var player := _players[_next_voice]
	_next_voice = (_next_voice + 1) % _players.size()
	player.stream = stream
	player.volume_db = sfx.volume_db
	player.pitch_scale = 1.0 + randf_range(-sfx.pitch_variation, sfx.pitch_variation)
	player.play()
	return true


## Nối thẳng với signal tiếp đất có kèm tốc độ (player: hard_landed)
func play_land(_impact_speed: float) -> void:
	play(land_event)


func _on_hitbox_activated(_attack: AttackData) -> void:
	play(swing_event)


func _on_hit_applied(_hurtbox: HurtboxComponent) -> void:
	play(hit_event)


func _on_state_changed(_from: StringName, to: StringName) -> void:
	var event: StringName = state_events.get(to, &"")
	if event != &"":
		play(event)
