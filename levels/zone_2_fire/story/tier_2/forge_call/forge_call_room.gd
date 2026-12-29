class_name ForgeCallRoom
extends Node
## Một phòng nghe được tiếng búa. Thêm phòng = thêm một node này dưới ForgeCall, không sửa code.

signal entered(room: ForgeCallRoom)
signal exited(room: ForgeCallRoom)

@export var zone: TierZone
## Trận của phòng: có đủ các cờ này (đã dọn xong) thì tiếng búa mới vang lên. Để trống = phòng không có trận
@export var cleared_flags: Array[StringName] = []
@export var sound: AudioStream
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var volume_db: float = -20.0
@export_range(0.5, 20.0, 0.1, "suffix:s") var interval: float = 6.0
## Tạp dề trong phòng đung đưa theo mỗi nhịp
@export var aprons: Array[ApronRow] = []
@export_range(0.0, 2.0, 0.05) var sway_strength: float = 1.0


func _ready() -> void:
	zone.player_entered.connect(func() -> void: entered.emit(self))
	zone.player_exited.connect(func() -> void: exited.emit(self))


func is_quiet() -> bool:
	return cleared_flags.all(GameState.has_flag)


func sway() -> void:
	for row: ApronRow in aprons:
		row.sway(sway_strength)
