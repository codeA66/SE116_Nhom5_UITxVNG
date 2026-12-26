class_name ArenaFox
extends TwoFox
## Cáo của Đấu trường gió: không dây, có máu như game chính. Hết máu thì gục, một người bạn đứng cạnh đủ lâu thì dậy.
## Chơi online: trúng đòn hay chém trúng ai là máy của chính người đó quyết định, các máy khác chỉ hiện lại.

signal downed
signal revived
## Vòng Cổ Thần của con cáo này vừa sáng / tắt, chỉ phát ở máy của người giữ cáo
@warning_ignore("unused_signal")
signal halo_changed(on: bool)

## Vừa được cứu dậy thì chưa bị đánh ngay (s)
@export var revive_invincibility: float = 1.5
@export var revive_health: int = 1
## Nhịp nhấp nháy lúc còn bất tử sau khi trúng đòn (s)
@export var blink_interval: float = 0.08

## Những con cáo khác, ai cũng cứu được mình
var teammates: Array[ArenaFox] = []
## Có người chơi giữ con cáo này. Phòng chưa đủ người hoặc người đó đã thoát thì cáo không ở trong sân
var is_present: bool = true
## Vòng Cổ Thần, null = chưa được tặng
var halo: ArenaHalo

var _hitstop_left: float = 0.0
var _blink: Tween
var _home: Vector3

@onready var health: HealthComponent = $HealthComponent
@onready var revive_spot: ReviveSpot = $ReviveSpot
@onready var upgrades: FoxUpgrades = $Upgrades


func _ready() -> void:
	# Bản riêng: nâng cấp của con này không được đổi sang con khác, cũng không ghi vào file .tres
	tuning = tuning.duplicate() as TwoFoxTuning
	movement = movement.duplicate() as MovementStats
	super()
	_home = global_position
	hurtbox.hurt.connect(_on_hurt)
	hitbox.hit_applied.connect(_on_hit_applied)
	state_machine.state_changed.connect(_on_state_changed)
	set_vulnerable(true)
	if not is_local:
		hitbox.collision_mask = 0


func _physics_process(delta: float) -> void:
	if _hitstop_left <= 0.0:
		super(delta)
		return
	_hitstop_left -= delta
	# Phím bấm trong lúc khựng vẫn được ghi nhận
	if _controls_enabled:
		input.tick(delta)
	if _hitstop_left <= 0.0:
		visual.process_mode = Node.PROCESS_MODE_INHERIT


## Sân có tường kín, không có mép để hụt chân
func has_ground() -> bool:
	return true


func on_kill_zone_entered() -> void:
	teleport(_home)


func is_downed() -> bool:
	return state() is ArenaFoxDowned


## Đang đứng trong sân và còn đánh được
func is_standing() -> bool:
	return is_present and not is_downed()


func set_present(on: bool) -> void:
	is_present = on
	visible = on
	# Tắt hẳn xử lý thì thân và các vùng va chạm cũng ra khỏi thế giới vật lý
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


## Cáo của máy khác thì luôn tắt: máy đó tự tính
func set_vulnerable(on: bool) -> void:
	hurtbox.invulnerable = not (on and is_local)


## helper: người vừa cứu, null = tự dậy
func revive(helper: ArenaFox = null) -> void:
	health.set_current_health(revive_health + (helper.upgrades.revive_health_bonus if helper else 0))
	state_machine.transition_to(&"Idle")
	hurtbox.set_invincible(revive_invincibility)


func _start_blink(duration: float) -> void:
	_stop_blink()
	_blink = create_tween().set_loops(maxi(ceili(duration / (blink_interval * 2.0)), 1))
	_blink.tween_callback(visual.hide)
	_blink.tween_interval(blink_interval)
	_blink.tween_callback(visual.show)
	_blink.tween_interval(blink_interval)


func _stop_blink() -> void:
	if _blink:
		_blink.kill()
	visual.show()


func _on_hurt(info: DamageInfo, _damage_taken: int) -> void:
	knockback = info.knockback
	state_machine.transition_to(&"Downed" if health.is_dead() else &"Stunned")


## Khựng một nhịp khi chém trúng. Chỉ con cáo khựng, không dừng cả game: người kia vẫn đang chơi
func _on_hit_applied(_target: HurtboxComponent) -> void:
	if hitbox.attack.hitstop <= 0.0:
		return
	_hitstop_left = hitbox.attack.hitstop
	visual.process_mode = Node.PROCESS_MODE_DISABLED


## Nghe state thay vì nghe đòn: cáo của máy kia cũng đi qua đây nên hai máy thấy như nhau
func _on_state_changed(from: StringName, to: StringName) -> void:
	if to == &"Stunned":
		_start_blink(hurtbox.invincibility_time)
	elif to == &"Downed":
		_stop_blink()
		downed.emit()
	elif from == &"Downed":
		_start_blink(revive_invincibility)
		revived.emit()
