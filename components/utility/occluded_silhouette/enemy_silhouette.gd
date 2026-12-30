class_name EnemySilhouette
extends OccludedSilhouette
## Bóng xuyên tường của quái: chỉ con đang đuổi mới hiện, để không lộ quái chưa phát hiện mình ở phòng khác.
## Boss (quái có boss_title) không dùng: to nên hiếm khi bị che hết.

var _enemy: Enemy


func _ready() -> void:
	super()
	_enemy = body as Enemy
	if _enemy == null or _enemy.boss_title != null:
		set_active(false)
		return
	# Signal này phát mỗi khi có / mất mục tiêu, nên quái đứng yên không tốn tick nào
	_enemy.offscreen_sleep_blockers_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	set_active(_is_wanted())


func _is_wanted() -> bool:
	return _enemy.has_target() and not _enemy.is_dead()
