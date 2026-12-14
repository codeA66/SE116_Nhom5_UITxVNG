class_name BananaReflectGuideView
extends Control
## Diễn hoạt 2D lặp vô hạn minh họa: khỉ trên chòi ném chuối -> cáo bấm E phản lại tiêu diệt 1 hit.

const CYCLE := 3.4
var _elapsed: float = 0.0
var _last_ticks: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = Vector2(520.0, 210.0)
	_last_ticks = Time.get_ticks_msec()
	set_process(true)


func _process(_delta: float) -> void:
	# Tự đo thời gian thực để diễn hoạt mượt ngay cả khi Engine.time_scale thay đổi hoặc tree paused.
	var now := Time.get_ticks_msec()
	var dt := clampf(float(now - _last_ticks) / 1000.0, 0.0, 0.08)
	_last_ticks = now
	_elapsed = fmod(_elapsed + dt, CYCLE)
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 40.0 or h < 40.0:
		return

	var pad := 14.0
	var ground_y := h - 30.0
	var sky_rect := Rect2(0.0, 0.0, w, h)
	draw_rect(sky_rect, Color(0.09, 0.14, 0.17, 0.92), true)
	draw_rect(sky_rect, Color(0.75, 0.64, 0.34, 0.45), false, 2.0)

	# Mặt đất
	draw_rect(Rect2(0.0, ground_y, w, h - ground_y), Color(0.21, 0.17, 0.12, 1.0), true)
	draw_line(Vector2(pad, ground_y), Vector2(w - pad, ground_y), Color(0.45, 0.42, 0.30, 0.9), 2.0)

	# Chòi gỗ bên trái
	var tower_x := w * 0.20
	var roof_y := ground_y - 96.0
	draw_line(Vector2(tower_x - 26.0, ground_y), Vector2(tower_x - 22.0, roof_y), Color(0.38, 0.25, 0.15, 1.0), 6.0)
	draw_line(Vector2(tower_x + 26.0, ground_y), Vector2(tower_x + 22.0, roof_y), Color(0.38, 0.25, 0.15, 1.0), 6.0)
	draw_rect(Rect2(tower_x - 36.0, roof_y - 10.0, 72.0, 12.0), Color(0.16, 0.46, 0.44, 1.0), true)
	draw_rect(Rect2(tower_x - 36.0, roof_y - 10.0, 72.0, 12.0), Color(0.62, 0.88, 0.82, 0.55), false, 1.5)

	# Vị trí khỉ trên chòi & Cáo bên phải
	var monkey_pos := Vector2(tower_x, roof_y - 26.0)
	var fox_pos := Vector2(w * 0.78, ground_y - 20.0)
	var throw_start := monkey_pos + Vector2(14.0, -4.0)
	var parry_point := fox_pos + Vector2(-42.0, -16.0)

	var t := _elapsed
	var monkey_alive := t < 2.38
	var fade_in := clampf(t / 0.22, 0.0, 1.0)
	var reset_fade := 1.0 - smoothstep(3.10, CYCLE, t)
	var master_alpha := fade_in * reset_fade

	# Vẽ Khỉ trên chòi
	if monkey_alive:
		var windup := sin(clampf(t / 0.40, 0.0, 1.0) * PI) * 4.0
		_draw_monkey(monkey_pos + Vector2(-windup * 0.4, -absf(windup) * 0.3), master_alpha)

	# Vẽ Cáo bên phải
	var recoil := 0.0
	if t >= 1.35 and t < 1.75:
		recoil = sin(((t - 1.35) / 0.40) * PI) * 5.0
	_draw_fox(fox_pos + Vector2(recoil * 0.35, 0.0), master_alpha)

	# Chuối bay xuống (0.35 -> 1.38)
	if t >= 0.35 and t < 1.38:
		var u := (t - 0.35) / (1.38 - 0.35)
		var pos := throw_start.lerp(parry_point, u) + Vector2(0.0, -sin(u * PI) * 26.0)
		var near_parry := u >= 0.48
		if near_parry:
			var pulse := 0.5 + 0.5 * sin(t * 28.0)
			draw_circle(pos, 18.0 + pulse * 5.0, Color(0.30, 0.95, 1.0, (0.28 + 0.22 * pulse) * master_alpha))
			draw_arc(pos, 15.0 + pulse * 3.0, 0.0, TAU, 20, Color(0.55, 1.0, 1.0, 0.85 * master_alpha), 2.0)
		_draw_banana(pos, u * 10.0, Color(1.0, 0.86, 0.20, master_alpha))
		# Nhấp nháy phím [E] khi chuối vào tầm phản
		if u >= 0.42:
			var key_pos := fox_pos + Vector2(-6.0, -54.0)
			var kpulse := 0.5 + 0.5 * sin(t * 26.0)
			draw_rect(Rect2(key_pos - Vector2(16.0, 14.0), Vector2(32.0, 28.0)), Color(0.14, 0.45, 0.52, master_alpha), true)
			draw_rect(Rect2(key_pos - Vector2(16.0, 14.0), Vector2(32.0, 28.0)), Color(0.55, 1.0, 1.0, (0.6 + 0.4 * kpulse) * master_alpha), false, 2.2)
			draw_string(ThemeDB.fallback_font, key_pos + Vector2(-6.0, 6.0), "E", HORIZONTAL_ALIGNMENT_CENTER, -1, 18, Color(1.0, 1.0, 1.0, master_alpha))

	# Làn gió xanh chiêu E (1.35 -> 1.72)
	if t >= 1.35 and t < 1.72:
		var gu := (t - 1.35) / (1.72 - 1.35)
		var g_alpha := (1.0 - gu) * master_alpha
		for i in range(3):
			var rr := 22.0 + float(i) * 14.0 + gu * 24.0
			draw_arc(fox_pos + Vector2(-18.0, -10.0), rr, deg_to_rad(145.0), deg_to_rad(230.0), 16, Color(0.45, 0.98, 1.0, g_alpha), 3.0 - float(i) * 0.6)

	# Chuối phản ngược bay thẳng lên chòi (1.38 -> 2.38)
	if t >= 1.38 and t < 2.38:
		var ru := (t - 1.38) / (2.38 - 1.38)
		var pos := parry_point.lerp(monkey_pos, ru)
		var dir := (monkey_pos - parry_point).normalized()
		draw_line(pos - dir * 28.0, pos, Color(0.48, 0.98, 1.0, 0.78 * master_alpha), 5.0)
		draw_circle(pos, 14.0, Color(0.55, 1.0, 1.0, 0.35 * master_alpha))
		_draw_banana(pos, -ru * 18.0, Color(0.65, 1.0, 1.0, master_alpha))

	# Nổ tung KO 1-hit trên chòi (2.38 -> 3.10)
	if t >= 2.38 and t < 3.15:
		var ku := (t - 2.38) / (3.15 - 2.38)
		var k_alpha := (1.0 - smoothstep(0.45, 1.0, ku)) * reset_fade
		var star_r := lerpf(10.0, 34.0, ku)
		for i in range(8):
			var a := float(i) * TAU / 8.0 + ku * 1.4
			var p1 := monkey_pos + Vector2(cos(a), sin(a)) * (star_r * 0.35)
			var p2 := monkey_pos + Vector2(cos(a), sin(a)) * star_r
			draw_line(p1, p2, Color(1.0, 0.85, 0.32, k_alpha), 2.5)
		draw_circle(monkey_pos, lerpf(18.0, 4.0, ku), Color(0.60, 0.96, 1.0, 0.55 * k_alpha))
		draw_string(ThemeDB.fallback_font, monkey_pos + Vector2(-22.0, -star_r * 0.5 - 6.0), "1-HIT KO!", HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color(1.0, 0.92, 0.35, k_alpha))


func _draw_monkey(pos: Vector2, alpha: float) -> void:
	draw_circle(pos + Vector2(0.0, 6.0), 11.0, Color(0.36, 0.28, 0.24, alpha))
	draw_circle(pos + Vector2(0.0, -7.0), 8.5, Color(0.42, 0.33, 0.28, alpha))
	draw_circle(pos + Vector2(3.0, -7.0), 4.5, Color(0.76, 0.60, 0.46, alpha))


func _draw_fox(pos: Vector2, alpha: float) -> void:
	# Thân & đầu cáo màu cam ấm + khăn gió xanh
	draw_circle(pos + Vector2(0.0, 7.0), 11.5, Color(0.88, 0.42, 0.12, alpha))
	draw_circle(pos + Vector2(0.0, -7.0), 9.0, Color(0.95, 0.50, 0.16, alpha))
	# Tai cáo
	draw_colored_polygon(PackedVector2Array([pos + Vector2(-7.0, -13.0), pos + Vector2(-3.0, -23.0), pos + Vector2(0.0, -14.0)]), Color(0.95, 0.50, 0.16, alpha))
	draw_colored_polygon(PackedVector2Array([pos + Vector2(1.0, -14.0), pos + Vector2(6.0, -23.0), pos + Vector2(8.0, -12.0)]), Color(0.95, 0.50, 0.16, alpha))
	# Đuôi
	draw_circle(pos + Vector2(14.0, 10.0), 6.5, Color(0.98, 0.88, 0.72, alpha))


func _draw_banana(pos: Vector2, rot: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(6):
		var a := lerpf(-1.0, 1.0, float(i) / 5.0)
		var local := Vector2(a * 11.0, -cos(a * 1.4) * 5.0 + 3.0).rotated(rot)
		pts.append(pos + local)
	draw_polyline(pts, col, 4.5, true)
