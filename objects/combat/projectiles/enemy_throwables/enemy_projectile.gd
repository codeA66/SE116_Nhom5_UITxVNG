class_name EnemyProjectile
extends Node3D
## Quét thể tích toàn quãng bay mỗi tick. Chuối hụt chuyển sang rơi, vỏ và VFX trong cùng pool.
signal finished(projectile: EnemyProjectile)
signal released_peel(projectile: EnemyProjectile)
signal struck_player(projectile: EnemyProjectile)

enum Phase { INACTIVE, FLIGHT, FALL, PEEL, BURST }
const BANANA_REFLECT_SFX: AudioStream = preload("res://assets/audio/sfx/enemies/wildlife/banana_parry_reflect.ogg")
@export var leaves_peel: bool = false
@export var peel_lifetime: float = 15.0
@export var tumble_speed: float = 14.0
@export var fall_gravity: float = 18.0
@export var persistent_peel: bool = false
@export_group("Wind Reflection")
@export var wind_catch_core_radius: float = 0.58
@export var wind_catch_radius: float = 0.90
@export var wind_catch_drop_height: float = 2.60
@export var reflect_speed_multiplier: float = 1.35
var phase: Phase = Phase.INACTIVE
var speed: float = 0.0
var age: float = 0.0
var source_instance_id: int = 0
var _flight_lifetime: float = 3.0
var _velocity: Vector3
var _attack: AttackData
var _source: WeakRef
var _target_ref: WeakRef
var _reflected: bool = false
var _return_target: WeakRef
var _wind: BananaWindReceiver
var _default_peel_lifetime: float
var _reflect_sfx: AudioStreamPlayer3D
@onready var visual: Node3D = $Visual
@onready var peel_visual: Node3D = $PeelVisual
@onready var _cast: ShapeCast3D = $Sweep
@onready var _peel_area: Area3D = $PeelArea
@onready var _burst: Node3D = $ContactBurst

func _ready() -> void:
	_default_peel_lifetime = peel_lifetime
	set_as_top_level(true)
	if leaves_peel:
		_wind = BananaWindReceiver.new()
		_wind.name = "BananaWindReceiver"; _wind.collision_layer = 128; _wind.collision_mask = 0; _wind.monitoring = false
		var collision: CollisionShape3D = CollisionShape3D.new()
		var sphere: SphereShape3D = SphereShape3D.new(); sphere.radius = wind_catch_core_radius; collision.shape = sphere
		_wind.add_child(collision)
		# Cột bắt gió kéo nhẹ xuống dưới giúp người chơi dùng E phản chuối ném từ chòi cao mượt hơn, không đổi hitbox sát thương.
		var drop_collision: CollisionShape3D = CollisionShape3D.new()
		var drop_cylinder: CylinderShape3D = CylinderShape3D.new()
		drop_cylinder.radius = wind_catch_radius
		drop_cylinder.height = wind_catch_drop_height
		drop_collision.shape = drop_cylinder
		drop_collision.position = Vector3(0.0, -wind_catch_drop_height * 0.42, 0.0)
		_wind.add_child(drop_collision)
		add_child(_wind)
		_reflect_sfx = AudioStreamPlayer3D.new()
		_reflect_sfx.name = &"ReflectSound"
		_reflect_sfx.stream = BANANA_REFLECT_SFX
		_reflect_sfx.bus = &"SFX"
		_reflect_sfx.unit_size = 26.0
		_reflect_sfx.attenuation_filter_cutoff_hz = 20500.0
		_reflect_sfx.attenuation_filter_db = 0.0
		add_child(_reflect_sfx)
	_peel_area.body_entered.connect(_stepped)
	pool_released()

func launch(skill: ProjectileSkillData, at: Vector3, direction: Vector3, source: WildEnemy, target: Node3D) -> void:
	peel_lifetime = _default_peel_lifetime
	persistent_peel = false
	_attack = skill
	_source = weakref(source)
	_target_ref = weakref(target) if is_instance_valid(target) else null
	source_instance_id = source.get_instance_id()
	_reflected = false; _return_target = null
	if _wind: _wind.enabled = true; _wind.set_deferred(&"monitorable", true)
	_flight_lifetime = maxf(skill.flight_lifetime, 0.05)
	var runner_speed: float = 6.0
	if target is Character: runner_speed = (target as Character).movement.max_speed
	speed = runner_speed * maxf(skill.projectile_speed_ratio, 0.1)
	_velocity = direction.normalized() * speed
	global_transform = Transform3D(Basis.IDENTITY, at)
	visual.rotation = Vector3.ZERO
	if not leaves_peel: visual.look_at(global_position + direction, Vector3.UP, true)
	_cast.clear_exceptions()
	_cast.add_exception(source)
	_cast.collision_mask = 259
	phase = Phase.FLIGHT
	age = 0.0
	visible = true
	visual.visible = true
	peel_visual.visible = false
	_burst.visible = false
	_burst.position = Vector3.UP * 0.04
	_peel_area.set_deferred(&"monitoring", false)
	reset_physics_interpolation()
	set_physics_process(true)

func pool_released() -> void:
	phase = Phase.INACTIVE
	visible = false
	set_physics_process(false)
	_peel_area.set_deferred(&"monitoring", false)
	_burst.set_process(false)
	if _wind: _wind.enabled = false; _wind.set_deferred(&"monitorable", false)
	_reflected = false; _return_target = null; _target_ref = null

func reflect(_impulse: Vector3) -> void:
	if phase != Phase.FLIGHT or not leaves_peel or _reflected: return
	_reflected = true; age = 0.0
	var thrower: Node3D = _source.get_ref() as Node3D if _source else null
	_cast.collision_mask = 261
	if is_instance_valid(thrower): _cast.remove_exception(thrower)
	var return_speed := maxf(speed * reflect_speed_multiplier, 0.1)
	if thrower is RoofBananaGrunt and not (thrower as RoofBananaGrunt).is_dead():
		_return_target = weakref(thrower)
		_velocity = (thrower.global_position+Vector3.UP-global_position).normalized()*return_speed
		_flight_lifetime = maxf(_flight_lifetime,global_position.distance_to(thrower.global_position+Vector3.UP)/return_speed+0.6)
	else:
		_velocity = -_velocity * reflect_speed_multiplier
	_wind.enabled = false; _wind.set_deferred(&"monitorable", false)
	if _reflect_sfx != null:
		_reflect_sfx.pitch_scale = randf_range(0.95, 1.06)
		_reflect_sfx.play()
	_burst.play(Color("8beaff"))

func ignore_collision(body: CollisionObject3D) -> void:
	_cast.add_exception(body)

func cancel() -> void:
	if phase != Phase.INACTIVE: _finish()

func _physics_process(delta: float) -> void:
	age += delta
	if phase == Phase.FLIGHT or phase == Phase.FALL:
		if _return_target:
			var target: Enemy = _return_target.get_ref() as Enemy
			if is_instance_valid(target) and not target.is_dead():
				var aim_point: Vector3 = target.global_position + Vector3.UP
				var to_target: Vector3 = aim_point - global_position
				var step_speed: float = maxf(speed * reflect_speed_multiplier, 0.1)
				_velocity = to_target.normalized() * step_speed if to_target.length_squared() > 0.0001 else Vector3.UP * step_speed
				if phase == Phase.FLIGHT and _reflected and to_target.length() <= maxf(step_speed * delta + 0.35, 0.55) and target.hurtbox != null:
					global_position = aim_point
					var hit_damage: int = maxi(1, target.hurtbox.health.max_health) if (target is RoofBananaGrunt and target.hurtbox.health != null) else DamageInfo.BASE_HIT
					var info: DamageInfo = DamageInfo.new(hit_damage, _attack.damage_type, _velocity.normalized() * _attack.knockback, null)
					info.attack = _attack
					target.hurtbox.receive_hit(info)
					struck_player.emit(self)
					_begin_burst(Color(0.8, 0.94, 1.0) if not leaves_peel else Color(1.0, 0.82, 0.2))
					return
		if leaves_peel: visual.rotate_z(tumble_speed * delta)
		if phase == Phase.FALL:
			_velocity.y -= fall_gravity * delta
		var motion: Vector3 = _velocity * delta
		_cast.target_position = motion
		_cast.force_shapecast_update()
		if _cast.is_colliding():
			global_position += motion * _cast.get_closest_collision_safe_fraction()
			var collider: Node = _cast.get_collider(0) as Node
			var hurtbox: HurtboxComponent = collider as HurtboxComponent
			if hurtbox == null and collider != null:
				hurtbox = collider.get_node_or_null(^"HurtboxComponent") as HurtboxComponent
			if phase == Phase.FLIGHT and hurtbox != null:
				var source: Node = _source.get_ref() as Node if _source else null
				var hit_damage: int = _attack.damage
				if _reflected:
					var hit_owner: Node = hurtbox.get_parent()
					hit_damage = maxi(1, hurtbox.health.max_health) if (hit_owner is RoofBananaGrunt and hurtbox.health != null) else DamageInfo.BASE_HIT
				var info: DamageInfo = DamageInfo.new(hit_damage, _attack.damage_type, _velocity.normalized() * _attack.knockback, null if _reflected else source)
				info.attack = _attack
				hurtbox.receive_hit(info)
				struck_player.emit(self)
				_begin_burst(Color(0.8, 0.94, 1.0) if not leaves_peel else Color(1.0, 0.82, 0.2))
			elif leaves_peel:
				if _cast.get_collision_normal(0).y > 0.55: _become_peel(_cast.get_collision_point(0))
				else: _begin_fall()
			else:
				_begin_burst(Color(0.65, 0.9, 1.0))
			return
		global_position += motion
		if phase == Phase.FLIGHT and age >= _flight_lifetime:
			if leaves_peel: _begin_fall()
			else: _begin_burst(Color(0.65, 0.9, 1.0))
		elif phase == Phase.FALL and age > 5.0: _finish()
	elif phase == Phase.PEEL:
		if not persistent_peel and age >= peel_lifetime: _finish()
	elif phase == Phase.BURST:
		if age >= 0.4: _finish()

func _begin_fall() -> void:
	if _wind: _wind.enabled = false; _wind.set_deferred(&"monitorable", false)
	# Không quét lại tường ngay từ điểm chạm; để quả rơi sát bên tường xuống sàn thật.
	if _cast.is_colliding(): global_position += _cast.get_collision_normal(0) * 0.04
	phase = Phase.FALL
	age = 0.0
	_velocity = Vector3.DOWN * 0.8
	_cast.collision_mask = 257

func _become_peel(at: Vector3) -> void:
	if _wind: _wind.enabled = false; _wind.set_deferred(&"monitorable", false)
	global_position = at + Vector3.UP * 0.015
	phase = Phase.PEEL
	age = 0.0
	visual.visible = false
	peel_visual.visible = true
	peel_visual.rotation.y = randf() * TAU
	_peel_area.set_deferred(&"monitoring", true)
	released_peel.emit(self)

func place_peel(at: Vector3) -> void:
	visible = true; persistent_peel = true; _become_peel(at); set_physics_process(true); reset_physics_interpolation()

func _stepped(body: Node3D) -> void:
	if phase != Phase.PEEL or not body is Character: return
	var actor: Character = body as Character
	var response: BananaPeelResponse = BananaPeelResponse.find_on(actor)
	if response and response.step_on_peel():
		_burst.global_position = actor.global_position+Vector3.UP*0.04
		_begin_burst(Color("54ff92")); return
	if actor.banana_slip == null or not actor.banana_slip.begin(): return
	# Một vỏ chỉ được giẫm một lần, kể cả nhiều body vào trong cùng physics tick.
	_burst.global_position = actor.global_position + Vector3.UP * 0.04
	_begin_burst(Color(1.0, 0.81, 0.22))

func _begin_burst(color: Color) -> void:
	if _wind: _wind.enabled = false; _wind.set_deferred(&"monitorable", false)
	phase = Phase.BURST
	age = 0.0
	visual.visible = false
	peel_visual.visible = false
	_peel_area.set_deferred(&"monitoring", false)
	_burst.play(color)

func _finish() -> void:
	pool_released()
	finished.emit(self)
