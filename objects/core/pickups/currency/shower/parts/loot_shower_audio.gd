class_name LootShowerAudio
extends Node
## Tiếng của mưa tiền. Nhiều loa xoay vòng vì đổi pitch_scale trên một loa sẽ kéo lệch cả tiếng đang vang.

const NOTE_VOICES: int = 6
const CLINK_VOICES: int = 4
const SEMITONES: float = 12.0

@export_range(0.0, 1.0, 0.005, "suffix:s") var clink_interval: float = 0.035
@export var bus: StringName = &"SFX"

var _data: LootShowerData
var _single: AudioStreamPlayer
var _tail: AudioStreamPlayer
var _notes: Array[AudioStreamPlayer] = []
var _clinks: Array[AudioStreamPlayer] = []
var _note_turn: int = 0
var _clink_turn: int = 0
var _last_clink_ms: int = -1000


func setup(data: LootShowerData) -> void:
	_data = data
	if _single != null:
		return
	_single = _make_voice(null)
	_tail = _make_voice(null)
	for i: int in NOTE_VOICES:
		_notes.append(_make_voice(data.note_sound))
	for i: int in CLINK_VOICES:
		_clinks.append(_make_voice(data.clink_sound))


func play_charge() -> void:
	_play(_single, _data.charge_sound, 1.0, 0.0)


func play_burst() -> void:
	_play(_tail, _data.burst_sound, 1.0, 1.0)


func play_finale() -> void:
	_play(_single, _data.finale_sound, 1.0, 1.0)


## Ngọc chạm sàn: giới hạn tần suất để một đợt rơi cùng lúc không thành tiếng ồn
func play_clink() -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_clink_ms < int(clink_interval * 1000.0):
		return
	_last_clink_ms = now
	_clink_turn = (_clink_turn + 1) % CLINK_VOICES
	_play(_clinks[_clink_turn], _data.clink_sound, randf_range(0.82, 1.3), randf_range(-13.0, -8.0))


## progress 0..1: đi từ nốt thấp nhất lên nốt cao nhất của thang
func play_note(progress: float) -> void:
	if _data.note_steps.is_empty():
		return
	var step: int = _data.note_steps[roundi(clampf(progress, 0.0, 1.0) * float(_data.note_steps.size() - 1))]
	_note_turn = (_note_turn + 1) % NOTE_VOICES
	_play(_notes[_note_turn], _data.note_sound, pow(2.0, float(step) / SEMITONES), lerpf(-7.0, -4.0, progress))


func _play(voice: AudioStreamPlayer, stream: AudioStream, pitch: float, volume: float) -> void:
	if stream == null:
		return
	voice.stream = stream
	voice.pitch_scale = pitch
	voice.volume_db = _data.volume_db + volume
	voice.play()


func _make_voice(stream: AudioStream) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.stream = stream
	voice.bus = bus
	add_child(voice)
	return voice
