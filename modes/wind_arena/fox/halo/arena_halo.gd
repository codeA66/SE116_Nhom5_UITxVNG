class_name ArenaHalo
extends Node3D
## Vòng Cổ Thần sau lưng cáo trong Đấu trường: lăn xuyên qua đòn địch thì bừng sáng, nhát kiếm trúng kế tiếp mạnh thêm.
## Cùng luật với AncientGod của game chính, nhưng chạy cho cáo online: máy của người giữ cáo tính, máy khác chỉ hiện.

var _fox: ArenaFox
var _charge_time: float = 0.0
var _bonus_damage: int = 0
var _charge_left: float = 0.0
var _is_shining: bool = false
## Nhát đã ăn cường hoá: con khác trúng cùng nhát ở khung sau cũng được tính
var _swing_empowered: bool = false

@onready var _vfx: AncientHaloVfx = $AncientHaloVfx


func _ready() -> void:
	set_physics_process(false)
	_vfx.bind(_fox.model)
	_fox.downed.connect(_on_fox_downed)
	_fox.revived.connect(_vfx.reveal)
	_fox.hurtbox.hit_evaded.connect(_on_hit_evaded)
	_fox.hitbox.activated.connect(_on_swing_started)
	_fox.hitbox.damage_prepared.connect(_on_damage_prepared)
	_fox.hitbox.hit_applied.connect(_on_hit_applied)
	if not _fox.is_downed():
		_vfx.reveal()


func _physics_process(delta: float) -> void:
	_charge_left -= delta
	if _charge_left <= 0.0:
		_end_charge()


func configure(fox: ArenaFox, charge_time: float, bonus_damage: int) -> void:
	_fox = fox
	_charge_time = maxf(charge_time, 0.0)
	_bonus_damage = maxi(bonus_damage, 0)


func is_charged() -> bool:
	return _charge_left > 0.0


## Đang sáng, kể cả khi do máy khác báo
func is_shining() -> bool:
	return _is_shining


## Máy của người giữ cáo báo sang thì chỉ hiện sáng / tắt
func shine(on: bool) -> void:
	if _is_shining == on:
		return
	_is_shining = on
	if on:
		_vfx.awaken()
	else:
		_vfx.calm()
	if _fox.is_local:
		_fox.halo_changed.emit(on)


func _end_charge() -> void:
	_charge_left = 0.0
	set_physics_process(false)
	shine(false)


## Chỉ tính né lúc đang lăn, không tính bất tử sau khi trúng đòn hay vừa được cứu
func _on_hit_evaded(_info: DamageInfo) -> void:
	if _charge_time <= 0.0 or _fox.state().name != &"Roll":
		return
	_charge_left = _charge_time
	set_physics_process(true)
	shine(true)


func _on_swing_started(_attack: AttackData) -> void:
	_swing_empowered = false


func _on_damage_prepared(_target: HurtboxComponent, info: DamageInfo) -> void:
	if (is_charged() or _swing_empowered) and info.amount > 0:
		info.amount += _bonus_damage


## Khiên chặn hay địch đang bất tử thì không tới đây, nên cường hoá không mất oan
func _on_hit_applied(_target: HurtboxComponent) -> void:
	if not is_charged():
		return
	_swing_empowered = true
	_end_charge()


func _on_fox_downed() -> void:
	_swing_empowered = false
	_end_charge()
	_vfx.conceal()
