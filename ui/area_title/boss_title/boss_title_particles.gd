class_name BossTitleParticles
extends Control
## Hệ thống hạt 2D vẽ nhẹ cho Title Boss (luồng gió cuốn tan, vệt lửa + tro bay từ trên xuống, tinh thể băng vỡ).
## Dùng pool cố định, không cấp phát trong _process; tắt _process khi ẩn.

const POOL_SIZE: int = 96

class Particle:
	var active: bool = false
	var pos: Vector2 = Vector2.ZERO
	var vel: Vector2 = Vector2.ZERO
	var life: float = 0.0
	var max_life: float = 1.0
	var length: float = 18.0
	var thickness: float = 2.0
	var kind: int = 0 # 0: streak/spark, 1: ash/mote, 2: diamond/shard
	var color: Color = Color.WHITE

var _pool: Array[Particle] = []
var _ribbon_pts := PackedVector2Array()
var _rng := RandomNumberGenerator.new()
var _element: int = 0
var _accent: Color = Color.WHITE
var _core: Color = Color.WHITE
var _ash: Color = Color.DARK_GRAY
var _title_box: Rect2 = Rect2(0, 0, 400, 60)
var _spawn_accum: float = 0.0
var _mode: int = 0 # 0 = idle, 1 = reveal, 2 = hold, 3 = dissolve
var _phase_progress: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	_rng.randomize()
	_ribbon_pts.resize(5)
	_pool.resize(POOL_SIZE)
	for i: int in POOL_SIZE:
		_pool[i] = Particle.new()


func configure(element_kind: int, accent: Color, core: Color, ash: Color, box: Rect2) -> void:
	_element = element_kind
	_accent = accent
	_core = core
	_ash = ash
	_title_box = box
	_spawn_accum = 0.0
	for p: Particle in _pool:
		p.active = false


func set_stage(mode: int, progress: float, box: Rect2) -> void:
	_mode = mode
	_phase_progress = clampf(progress, 0.0, 1.0)
	_title_box = box
	if mode != 0 and not is_processing():
		set_process(true)


func clear_all() -> void:
	_mode = 0
	for p: Particle in _pool:
		p.active = false
	queue_redraw()
	set_process(false)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_emit_for_stage(dt)
	var any_alive := false
	for p: Particle in _pool:
		if not p.active:
			continue
		p.life += dt
		if p.life >= p.max_life:
			p.active = false
			continue
		any_alive = true
		p.pos += p.vel * dt
		if _element == 1 and p.kind == 1:
			# Tro cháy lắc nhẹ và rơi/cuốn lên theo dòng nhiệt đối lưu.
			p.vel.x += sin((p.life * 8.0) + p.length) * 32.0 * dt
			p.vel.y -= 14.0 * dt
		elif _element == 0:
			# Luồng gió lướt ngang hơi gợn sóng.
			p.vel.y += sin(p.life * 10.0) * 28.0 * dt
		elif _element == 2 and p.kind == 2:
			p.vel.y += 140.0 * dt
	queue_redraw()
	if _mode == 0 and not any_alive:
		set_process(false)


func _emit_for_stage(dt: float) -> void:
	if _mode == 0 or _title_box.size.x < 10.0:
		return
	var rate: float = 0.0
	match _mode:
		1: rate = 56.0
		2: rate = 14.0
		3: rate = 78.0 if _element == 1 else 64.0
	_spawn_accum += rate * dt
	while _spawn_accum >= 1.0:
		_spawn_accum -= 1.0
		_spawn_one()


func _spawn_one() -> void:
	var slot: Particle = null
	for p: Particle in _pool:
		if not p.active:
			slot = p
			break
	if slot == null:
		return

	slot.active = true
	slot.life = 0.0

	if _element == 0:
		# WIND: dải gió lướt tới lúc mở, thổi tạt từng mảnh sang phải khi tan (chỉ dùng dải gió mảnh và hạt bụi gió nhỏ).
		slot.kind = 0 if _rng.randf() < 0.72 else 1
		var edge_x := _title_box.position.x + _title_box.size.x * clampf(_phase_progress, 0.05, 0.98)
		var x_pos := edge_x if _mode == 1 else (
			_title_box.position.x + _title_box.size.x * clampf(_phase_progress + _rng.randf_range(-0.28, 0.22), 0.0, 1.0)
			if _mode == 3 else _rng.randf_range(_title_box.position.x, _title_box.end.x)
		)
		slot.pos = Vector2(x_pos, _rng.randf_range(_title_box.position.y - 8.0, _title_box.end.y + 8.0))
		slot.vel = Vector2(_rng.randf_range(260.0, 520.0), _rng.randf_range(-24.0, 24.0))
		slot.max_life = _rng.randf_range(0.26, 0.52)
		if slot.kind == 0:
			slot.length = _rng.randf_range(34.0, 78.0)
			slot.thickness = _rng.randf_range(1.2, 2.2)
		else:
			slot.length = 4.0
			slot.thickness = _rng.randf_range(1.8, 3.0)
		slot.color = _core if _rng.randf() < 0.45 else _accent
	elif _element == 1:
		# FIRE: vệt lửa quét tụ chữ -> tàn lửa & vảy tro rơi/bay dọc mặt cháy từ trên xuống.
		if _mode == 1:
			var edge_x := _title_box.position.x + _title_box.size.x * clampf(_phase_progress, 0.02, 0.98)
			slot.kind = 0
			slot.pos = Vector2(edge_x + _rng.randf_range(-14.0, 14.0), _rng.randf_range(_title_box.position.y - 6.0, _title_box.end.y + 6.0))
			slot.vel = Vector2(_rng.randf_range(120.0, 280.0), _rng.randf_range(-65.0, -15.0))
			slot.max_life = _rng.randf_range(0.24, 0.46)
			slot.length = _rng.randf_range(16.0, 40.0)
			slot.thickness = _rng.randf_range(1.6, 3.2)
			slot.color = _core if _rng.randf() < 0.5 else _accent
		elif _mode == 3:
			var burn_y := _title_box.position.y + _title_box.size.y * clampf(_phase_progress, 0.0, 1.0)
			var is_spark := _rng.randf() < 0.45
			slot.kind = 1
			slot.pos = Vector2(_rng.randf_range(_title_box.position.x, _title_box.end.x), burn_y + _rng.randf_range(-7.0, 6.0))
			slot.max_life = _rng.randf_range(0.45, 0.88)
			slot.length = _rng.randf_range(4.0, 9.0)
			if is_spark:
				slot.vel = Vector2(_rng.randf_range(-38.0, 38.0), _rng.randf_range(-68.0, -22.0))
				slot.thickness = _rng.randf_range(2.0, 3.6)
				slot.color = _core if _rng.randf() < 0.4 else _accent
			else:
				slot.vel = Vector2(_rng.randf_range(-28.0, 28.0), _rng.randf_range(-44.0, -14.0))
				slot.thickness = _rng.randf_range(2.4, 4.4)
				slot.color = Color(0.56, 0.50, 0.48).lerp(_ash, 0.25)
		else:
			slot.kind = 1
			slot.pos = Vector2(_rng.randf_range(_title_box.position.x, _title_box.end.x), _rng.randf_range(_title_box.position.y, _title_box.end.y))
			slot.vel = Vector2(_rng.randf_range(-20.0, 20.0), _rng.randf_range(-42.0, -18.0))
			slot.max_life = _rng.randf_range(0.35, 0.65)
			slot.length = 4.0
			slot.thickness = 2.0
			slot.color = _accent
	else:
		# ICE: tia tinh thể lóe ở mép kết tụ -> mảnh băng rạn rơi nhẹ xuống.
		slot.kind = 2
		slot.pos = Vector2(_rng.randf_range(_title_box.position.x, _title_box.end.x), _rng.randf_range(_title_box.position.y - 6.0, _title_box.end.y + 6.0))
		slot.vel = Vector2(_rng.randf_range(-40.0, 40.0), _rng.randf_range(15.0, 90.0) if _mode == 3 else _rng.randf_range(-22.0, 22.0))
		slot.max_life = _rng.randf_range(0.32, 0.64)
		slot.length = _rng.randf_range(5.0, 10.0)
		slot.thickness = _rng.randf_range(1.6, 3.0)
		slot.color = _core if _rng.randf() < 0.45 else _accent


func _draw() -> void:
	for p: Particle in _pool:
		if not p.active:
			continue
		var u := p.life / p.max_life
		var alpha := sin(u * PI) * 0.92
		var c := p.color
		c.a = alpha
		if p.kind == 0:
			var dir := p.vel.normalized() if p.vel.length_squared() > 0.1 else Vector2.RIGHT
			if _element == 0:
				var perp := Vector2(-dir.y, dir.x)
				var phase := p.life * 10.0 + p.length * 0.15
				for idx: int in 5:
					var f := (float(idx) / 4.0) - 0.5
					var wave := sin(f * PI * 2.0 + phase) * 3.5
					_ribbon_pts[idx] = p.pos + dir * (f * p.length) + perp * wave
				draw_polyline(_ribbon_pts, c, p.thickness, true)
			else:
				draw_line(p.pos - dir * p.length * 0.5, p.pos + dir * p.length * 0.5, c, p.thickness, true)
		elif p.kind == 1:
			if _element == 0:
				draw_circle(p.pos, p.thickness * 0.5, c)
			else:
				draw_rect(Rect2(p.pos - Vector2.ONE * (p.thickness * 0.5), Vector2(p.thickness, p.thickness * 1.35)), c)
		else:
			var s := p.length * 0.5
			draw_colored_polygon(PackedVector2Array([
				p.pos + Vector2(0.0, -s),
				p.pos + Vector2(s * 0.7, 0.0),
				p.pos + Vector2(0.0, s),
				p.pos + Vector2(-s * 0.7, 0.0),
			]), c)
