class_name IceKeyCrystal
extends Node3D
## Tinh thể chìa trên bệ (đảo lấy chìa): bấm tương tác để thắp -> bật cờ lit_flag, Encounter (required_flag = lit_flag)
## tự bắt đầu đợt quái; thắng (cleared) thì bật key_flag, mở bến khoá và thuyền về.
## Trận chưa đặt quái thì bật key_flag ngay để vẫn chơi thử hết tuyến.

signal lit
signal key_granted

@export var encounter: Encounter
## Cờ thắp tinh thể; Encounter dùng làm required_flag
@export var lit_flag: StringName
## Cờ chìa: bến khoá và thuyền về nghe cờ này
@export var key_flag: StringName
@export_group("Ánh sáng")
@export var idle_energy: float = 0.4
@export var lit_energy: float = 3.0
@export var key_energy: float = 1.6
@export_range(0.05, 3.0, 0.05) var light_time: float = 0.6
@export_range(0.0, 1.0, 0.01) var light_trauma: float = 0.2

var _tween: Tween

@onready var _interactable: InteractableComponent = $InteractableComponent
@onready var _glow: OmniLight3D = $Glow


func _ready() -> void:
	if encounter == null or lit_flag.is_empty() or key_flag.is_empty():
		push_error("%s thiếu encounter / lit_flag / key_flag" % get_path())
		_interactable.enabled = false
		return
	if GameState.has_flag(key_flag):
		_interactable.enabled = false
		_glow.light_energy = key_energy
		return
	_glow.light_energy = idle_energy
	_interactable.interacted.connect(_on_interacted)
	encounter.cleared.connect(_grant_key, CONNECT_ONE_SHOT)


func _on_interacted(_interactor: Node3D) -> void:
	_interactable.enabled = false
	ScreenShake.add_trauma(light_trauma)
	_set_light(lit_energy)
	lit.emit()
	if not encounter.has_pending_enemies():
		_grant_key()
		return
	GameState.set_flag(lit_flag)


func _grant_key() -> void:
	GameState.set_flag(key_flag)
	_set_light(key_energy)
	key_granted.emit()


func _set_light(energy: float) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_glow, "light_energy", energy, light_time)
