class_name TrapGardenChallenge
extends Node3D
signal cleared
@export var reward: OfferingBanana
@export var seals: Array[GardenSwitch] = []
@export var hazards: Array[GardenTimedSpikes] = []
@export var guards: Array[RoofBananaGrunt] = []
@export var moving_seals: Array[ShiftingGardenSeal] = []
@export var wind_ambush: GardenWindAmbush
@export_group("Thời gian bệ cuối")
@export_range(1, 7, 1) var late_stage_remaining: int = 3
@export_range(1, 20, 1) var late_stage_interval: int = 3
@export_range(1, 7, 1) var compass_remaining_threshold: int = 3
var started: bool = false
var completed: bool = false
var _guard_ids: Array[int] = []
var _projectile_pools: Array[ObjectPool] = []
var _player: Player
var _compass: SealTargetCompass
var _tracked_seal: GardenSwitch

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	_resolve_moving_seals()
	for mover: ShiftingGardenSeal in moving_seals:
		mover.configure_clearance(seals,hazards)
	reward.set_available(false)
	for seal: GardenSwitch in seals:
		if is_instance_valid(seal): seal.activated.connect(_check); seal.interaction.enabled = false
	for guard: RoofBananaGrunt in guards:
		if not is_instance_valid(guard): continue
		guard.set_dormant(true); _guard_ids.append(guard.get_instance_id())
		for pool: ObjectPool in (guard.get_node("ProjectileEmitter") as EnemyProjectileEmitter).pools.values():
			if pool not in _projectile_pools: _projectile_pools.append(pool)

func is_cleared() -> bool:
	return completed

func begin(actor: Player) -> void:
	if started: return
	started = true
	_player = actor
	if _compass == null:
		_compass = SealTargetCompass.new()
		_compass.name = "SealTargetCompass"
		add_child(_compass)
	_compass.set_player(actor)
	for seal: GardenSwitch in seals:
		if is_instance_valid(seal): seal.interaction.enabled = true
	for hazard: GardenTimedSpikes in hazards:
		if is_instance_valid(hazard): hazard.set_enabled(true)
	for guard: RoofBananaGrunt in guards:
		if is_instance_valid(guard) and not guard.is_dead(): guard.set_dormant(false); guard.receive_rally(actor)
	for mover: ShiftingGardenSeal in moving_seals:
		if is_instance_valid(mover): mover.begin()
	if is_instance_valid(wind_ambush): wind_ambush.begin(actor)
	_refresh_compass()

func _check() -> void:
	if not started or completed or seals.is_empty(): return
	var remaining: int = 0
	for seal: GardenSwitch in seals:
		if not is_instance_valid(seal): return
		if not seal.is_active(): remaining += 1
	if remaining > 0:
		_update_remaining_intervals(remaining)
		_refresh_compass()
		return
	completed = true
	_refresh_compass()
	for mover: ShiftingGardenSeal in moving_seals:
		if is_instance_valid(mover): mover.stop()
	if is_instance_valid(wind_ambush): wind_ambush.stop()
	for pool: ObjectPool in _projectile_pools:
		for node: Node in pool.get_active():
			var projectile: EnemyProjectile = node as EnemyProjectile
			if projectile and projectile.source_instance_id in _guard_ids: projectile.cancel()
	for node: Node in get_parent().get_children():
		if node is EnemyProjectile: (node as EnemyProjectile).cancel()
	for hazard: GardenTimedSpikes in hazards:
		if is_instance_valid(hazard): hazard.set_enabled(false)
	for guard: RoofBananaGrunt in guards:
		if is_instance_valid(guard) and not guard.is_dead(): guard.disable()
	GardenRewards.offering(reward)
	get_tree().create_timer(2.2,false).timeout.connect(func() -> void: cleared.emit())

func _update_remaining_intervals(remaining: int) -> void:
	if remaining > late_stage_remaining: return
	for mover: ShiftingGardenSeal in moving_seals:
		if is_instance_valid(mover) and is_instance_valid(mover.seal) and not mover.seal.is_active():
			mover.set_interval_seconds(late_stage_interval)


func _refresh_compass() -> void:
	if _compass == null:
		return
	if not started or completed:
		_tracked_seal = null
		_compass.set_target(null)
		return
	var unactivated: Array[GardenSwitch] = []
	for seal: GardenSwitch in seals:
		if is_instance_valid(seal) and not seal.is_active():
			unactivated.append(seal)
	var remaining := unactivated.size()
	if remaining == 0 or remaining > compass_remaining_threshold:
		_tracked_seal = null
		_compass.set_target(null)
		return
	if not is_instance_valid(_tracked_seal) or _tracked_seal.is_active():
		_tracked_seal = _pick_closest_seal(unactivated)
	_compass.set_target(_tracked_seal)


func _pick_closest_seal(candidates: Array[GardenSwitch]) -> GardenSwitch:
	if candidates.is_empty():
		return null
	if not is_instance_valid(_player):
		return candidates[0]
	var best: GardenSwitch = candidates[0]
	var best_d2 := INF
	for seal: GardenSwitch in candidates:
		var d2 := _player.global_position.distance_squared_to(seal.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = seal
	return best

func _resolve_moving_seals() -> void:
	# Editor có thể làm mất tham chiếu khi reload script: khôi phục theo bia mà mỗi component quản lý.
	var candidates: Array[ShiftingGardenSeal] = []
	for mover: ShiftingGardenSeal in moving_seals:
		if is_instance_valid(mover) and mover not in candidates: candidates.append(mover)
	for child: Node in get_parent().get_children():
		var mover: ShiftingGardenSeal = child as ShiftingGardenSeal
		if is_instance_valid(mover) and mover not in candidates: candidates.append(mover)
	moving_seals.clear()
	for seal: GardenSwitch in seals:
		if not is_instance_valid(seal): continue
		for mover: ShiftingGardenSeal in candidates:
			if mover.seal == seal:
				moving_seals.append(mover)
				break
