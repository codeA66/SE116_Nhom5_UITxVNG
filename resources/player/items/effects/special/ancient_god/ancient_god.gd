class_name AncientGod
extends Node3D
## Bùa Cổ Thần: lướt xuyên qua đòn địch thì vòng sau lưng bừng sáng, nhát kiếm trúng kế tiếp mạnh thêm.
## Là Node3D để vòng ẩn theo khi player bị ẩn.

var _player: Player
var _hurtbox: HurtboxComponent
var _charge_time: float = 0.0
var _bonus_damage: int = 0
var _equipped: bool = false
var _fallen: bool = false
## Còn lại của cú lướt (s): chỉ tính né trong lúc lướt, không tính bất tử sau khi bị đánh hay hồi sinh
var _dodge_left: float = 0.0
var _charge_left: float = 0.0
## Nhát đã ăn cường hoá: địch khác trong cùng nhát cũng nhận, dù vùng quét chạm chúng ở frame sau
var _swing_empowered: bool = false

@onready var _halo: AncientHaloVfx = $AncientHaloVfx


func _ready() -> void:
	set_physics_process(false)
	_halo.bind(_player.model)


func _physics_process(delta: float) -> void:
	_dodge_left = maxf(_dodge_left - delta, 0.0)
	if _charge_left > 0.0:
		_charge_left = maxf(_charge_left - delta, 0.0)
		if _charge_left <= 0.0:
			_halo.calm()
	if _dodge_left <= 0.0 and _charge_left <= 0.0:
		set_physics_process(false)


func configure(actor: Player, hurtbox: HurtboxComponent, charge_time: float, bonus_damage: int) -> void:
	_player = actor
	_hurtbox = hurtbox
	_charge_time = maxf(charge_time, 0.0)
	_bonus_damage = maxi(bonus_damage, 0)


func set_equipped(enabled: bool) -> void:
	if _equipped == enabled:
		return
	_equipped = enabled
	if enabled:
		_player.dodge_iframes_started.connect(_on_dodge_started)
		_hurtbox.hit_evaded.connect(_on_hit_evaded)
		_player.hitbox.damage_prepared.connect(_on_sword_prepared)
		_player.hitbox.hit_applied.connect(_on_sword_applied)
		_player.hitbox.activated.connect(_on_swing_started)
		_player.state_machine.state_changed.connect(_on_state_changed)
		_halo.reveal()
	else:
		_player.dodge_iframes_started.disconnect(_on_dodge_started)
		_hurtbox.hit_evaded.disconnect(_on_hit_evaded)
		_player.hitbox.damage_prepared.disconnect(_on_sword_prepared)
		_player.hitbox.hit_applied.disconnect(_on_sword_applied)
		_player.hitbox.activated.disconnect(_on_swing_started)
		_player.state_machine.state_changed.disconnect(_on_state_changed)
		_reset_charge()
		_fallen = false
		_halo.conceal()


func is_charged() -> bool:
	return _charge_left > 0.0


func _on_dodge_started(duration: float) -> void:
	_dodge_left = duration
	set_physics_process(true)


func _on_hit_evaded(_info: DamageInfo) -> void:
	if _dodge_left <= 0.0 or _charge_time <= 0.0:
		return
	# Nhiều đòn chạm trong cùng cú lướt chỉ bừng sáng một lần
	_dodge_left = 0.0
	_charge_left = _charge_time
	_halo.awaken()


func _on_swing_started(_attack: AttackData) -> void:
	_swing_empowered = false


func _on_sword_prepared(_target: HurtboxComponent, info: DamageInfo) -> void:
	if (is_charged() or _swing_empowered) and info.amount > 0 and _is_sword_attack(info.attack):
		# Cộng vào cùng nhát kiếm để khiên, kháng và ngưỡng máu boss chỉ xử lý một lần
		info.amount += _bonus_damage


func _on_sword_applied(_target: HurtboxComponent) -> void:
	# Khiên chặn hay địch đang bất tử thì chưa tới đây, nên cường hoá không bị mất oan
	if not is_charged() or not _is_sword_attack(_player.hitbox.attack):
		return
	_swing_empowered = true
	_charge_left = 0.0
	_halo.calm()


func _is_sword_attack(attack: AttackData) -> bool:
	var weapon: WeaponData = _player.get_weapon()
	return weapon != null and weapon.slot == WeaponData.Slot.SWORD and weapon.combo.has(attack)


func _on_state_changed(_from: StringName, to: StringName) -> void:
	var fallen: bool = to == PlayerState.DEAD or to == PlayerState.RESPAWN
	if fallen == _fallen:
		return
	_fallen = fallen
	if fallen:
		_reset_charge()
		_halo.conceal()
	else:
		_halo.reveal()


func _reset_charge() -> void:
	_dodge_left = 0.0
	_charge_left = 0.0
	_swing_empowered = false
	set_physics_process(false)
