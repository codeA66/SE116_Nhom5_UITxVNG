class_name BossMusicSet
extends Resource
## Cấu hình nhạc nền nhiều phase cho một boss (phát trên bus Music).

## Danh sách track theo thứ tự phase (0 = Phase 1, 1 = Phase 2, ...).
@export var phases: Array[AudioStream] = []
## Âm lượng chung (dB) cho bộ nhạc nền boss.
@export_range(-30.0, 6.0, 0.5) var volume_db: float = -4.0
## Hiệu chỉnh âm lượng riêng từng phase (dB), để trống = 0 dB.
@export var phase_volumes_db: PackedFloat32Array = PackedFloat32Array()
@export_range(0.0, 5.0, 0.05) var fade_in_sec: float = 0.85
@export_range(0.0, 5.0, 0.05) var crossfade_sec: float = 1.25
@export_range(0.0, 6.0, 0.05) var fade_out_sec: float = 2.0


func get_phase_stream(phase_index: int) -> AudioStream:
	if phase_index < 0 or phase_index >= phases.size():
		return null
	return phases[phase_index]


func get_phase_volume_db(phase_index: int) -> float:
	var offset := phase_volumes_db[phase_index] if (phase_index >= 0 and phase_index < phase_volumes_db.size()) else 0.0
	return volume_db + offset
