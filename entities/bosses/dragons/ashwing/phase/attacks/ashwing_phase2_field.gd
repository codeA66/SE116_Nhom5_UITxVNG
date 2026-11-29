class_name AshwingPhase2Field
extends Node3D
## Bộ điều phối toàn bộ đòn tấn công Phase 2 nâng cấp của Ashwing (lốc hợp thể, v.v.).

const P2_DATA_SCRIPT := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_data.gd")
const P2_TORNADO_FX_SCRIPT := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/ashwing_p2_tornado_fx.gd")
const P2_PRISON_FX_SCRIPT := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/ashwing_p2_prison_fx.gd")
const P2_TRI_FX_SCRIPT := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/ashwing_p2_tri_laser_fx.gd")
const P2_SPIRIT_FX_SCRIPT := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/spirit/ashwing_p2_spirit_fx.gd")
const P2_TAIL_RIG_SCRIPT := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/tail/ashwing_p2_tail_rig.gd")
const P2_TAIL_FX_SCRIPT := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/tail/ashwing_p2_tail_fx.gd")

var boss: AshwingDrake
var wind_field: AshwingWindField
var data: P2_DATA_SCRIPT
var tornadoes: P2_TORNADO_FX_SCRIPT
var prison: P2_PRISON_FX_SCRIPT
var tri_laser: P2_TRI_FX_SCRIPT
var spirit: P2_SPIRIT_FX_SCRIPT
var tail_rig: P2_TAIL_RIG_SCRIPT
var tail_fx: P2_TAIL_FX_SCRIPT

var _auto_tail_enabled: bool = false
var _auto_tail_timer: float = 0.0


func setup(owner_boss: AshwingDrake, base_wind_field: AshwingWindField, phase2_data: P2_DATA_SCRIPT) -> void:
	boss = owner_boss
	wind_field = base_wind_field
	data = phase2_data if phase2_data != null else P2_DATA_SCRIPT.new()

	tornadoes = P2_TORNADO_FX_SCRIPT.new()
	tornadoes.name = &"P2MergingTornadoes"
	add_child(tornadoes)
	tornadoes.setup(wind_field, data)

	prison = P2_PRISON_FX_SCRIPT.new()
	prison.name = &"P2PortalPrison"
	add_child(prison)
	prison.setup(wind_field, data)

	tri_laser = P2_TRI_FX_SCRIPT.new()
	tri_laser.name = &"P2TriWingLaser"
	add_child(tri_laser)
	tri_laser.setup(wind_field, data)

	spirit = P2_SPIRIT_FX_SCRIPT.new()
	spirit.name = &"P2SpiritWeaponsFx"
	add_child(spirit)
	spirit.setup(wind_field, data)

	var skel := owner_boss.get_skeleton()
	if skel != null:
		tail_rig = P2_TAIL_RIG_SCRIPT.new()
		tail_rig.name = &"P2Tail360Rig"
		skel.add_child(tail_rig)

	tail_fx = P2_TAIL_FX_SCRIPT.new()
	tail_fx.name = &"P2TailShurikenFx"
	add_child(tail_fx)
	tail_fx.setup(wind_field, tail_rig, data)
	set_physics_process(false)


func set_autonomous_tail_enabled(enabled: bool) -> void:
	_auto_tail_enabled = enabled
	_auto_tail_timer = boss.phase2_data.p2_tail_auto_interval if (is_instance_valid(boss) and boss.phase2_data != null) else 10.0
	set_physics_process(enabled)


func is_autonomous_tail_enabled() -> bool:
	return _auto_tail_enabled


func _physics_process(delta: float) -> void:
	if not _auto_tail_enabled or not is_instance_valid(boss) or boss.is_dead():
		set_physics_process(false)
		return
	if boss.is_airborne() or not is_instance_valid(boss.target):
		if tail_rig != null and not tail_rig.is_idle() and tail_rig.get_mode() != P2_TAIL_RIG_SCRIPT.Mode.RETURNING:
			tail_rig.begin_return(0.5)
		return
	if boss.state_machine != null and boss.state_machine.current_state != null and boss.state_machine.current_state.name == &"AshwingP2TailShuriken":
		return
	_auto_tail_timer -= delta
	if _auto_tail_timer <= 0.0:
		if tail_fx != null and (tail_fx.is_aiming_or_charging() or not tail_fx.is_tail_idle()):
			return
		var p2 := boss.phase2_data
		_auto_tail_timer = maxf(p2.p2_tail_auto_interval, 0.4) if p2 != null else 10.0
		if tail_fx != null:
			tail_fx.fire_single_shot(p2, false)


func clear_all(reset_auto_tail: bool = false) -> void:
	if tornadoes != null:
		tornadoes.clear()
	if prison != null:
		prison.clear()
	if tri_laser != null:
		tri_laser.clear()
	if spirit != null:
		spirit.clear()
	if tail_fx != null:
		tail_fx.clear()
		if reset_auto_tail:
			tail_fx.reset_counters()
	if tail_rig != null:
		tail_rig.reset_immediately()
	if reset_auto_tail:
		_auto_tail_enabled = false
		_auto_tail_timer = 0.0
		set_physics_process(false)
