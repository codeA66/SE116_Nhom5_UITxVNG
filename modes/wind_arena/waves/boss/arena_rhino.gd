class_name ArenaRhino
extends WindRhino
## Tê Giác Gió ở Đấu trường: cùng đòn với map Gió, nhưng đấu với cả đội nên máu theo số người,
## tiếng gầm đẩy lùi mọi con cáo, không cướp camera của ai. Chơi online thì chủ phòng quyết định đòn và pha.

## Dò tường sân ở độ cao này: đủ thấp để chạm lan can (m)
@export_range(0.1, 3.0, 0.05, "suffix:m") var wall_probe_height: float = 0.5
@export_flags_3d_physics var wall_mask: int = 1

## Sân này sáng hơn phòng trong cung: hạ độ sáng hiệu ứng gió để vòng gầm không loá trắng che mất cáo
@export_range(0.1, 1.0, 0.05) var effect_brightness: float = 0.4

## Chủ phòng nán lại tối đa chừng này trước khi lao, để máy có mạng chậm lao cùng lúc. 0 = lao ngay, máy bạn thấy trễ
@export_range(0.0, 1.0, 0.01, "suffix:s") var max_launch_delay: float = 0.25

## Máy người vào phòng: chỉ diễn lại, RhinoLink báo lúc nào húc, lúc nào sang pha
var is_follower: bool = false

var _launch_delay: float = 0.0


func _ready() -> void:
	_scale_phases()
	super()


func begin_charge_attack() -> bool:
	# Đang đợi lệnh húc của chủ phòng: nói "được rồi" để state gầm không tự chuyển sang đi bộ
	return true if is_follower else super()


func get_charge_launch_delay() -> float:
	return _launch_delay


## Tin báo húc mất chừng này mới tới máy bạn. Chỉ chủ phòng gọi, mỗi cú húc một lần
func wait_for_followers(seconds: float) -> void:
	_launch_delay = clampf(seconds, 0.0, max_launch_delay)


## Sân nhỏ hơn quãng húc: vệt báo dừng ở lan can chứ không vẽ ra ngoài trời
func get_lane_length(skill: WindBeastSkill, direction: Vector3) -> float:
	var from := global_position + Vector3.UP * wall_probe_height
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * skill.move_distance, wall_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	# Cột thì vẽ xuyên qua: tâm vệt chạm cột không có nghĩa là cả thân boss dừng ở đó
	while not hit.is_empty() and pillars.get_pillar_from_collider(hit.collider):
		query.exclude = query.exclude + [hit.rid]
		hit = get_world_3d().direct_space_state.intersect_ray(query)
	return skill.move_distance if hit.is_empty() else from.distance_to(hit.position)


## Cáo của máy khác thì máy đó tự đẩy
func push_player_away(radius: float, push_speed: float) -> bool:
	var pushed := false
	for fox: ArenaFox in _get_foxes():
		var offset := (fox.global_position - global_position).slide(Vector3.UP)
		if not fox.is_local or not fox.is_standing() or offset.length() > radius:
			continue
		var direction := forward_flat() if offset.is_zero_approx() else offset.normalized()
		fox.wind_receiver.clear_push()
		fox.wind_receiver.push(direction * push_speed)
		pushed = true
	return pushed


func _on_health_changed(current: int, maximum: int) -> void:
	if not is_follower:
		super(current, maximum)


## Ngưỡng sang pha viết theo máu gốc; máu tăng theo số người thì ngưỡng cũng tăng theo.
## Mảng và Resource mới: phases gốc dùng chung với boss của map Gió
func _scale_phases() -> void:
	var ratio := float(data.max_health) / maxf(phases[0].enter_hp_threshold, 1.0)
	var scaled: Array[WindRhinoPhaseData] = []
	for phase: WindRhinoPhaseData in phases:
		var copy := phase.duplicate() as WindRhinoPhaseData
		copy.enter_hp_threshold = roundi(phase.enter_hp_threshold * ratio)
		copy.vfx_primary = _dim(phase.vfx_primary)
		copy.vfx_core = _dim(phase.vfx_core)
		scaled.append(copy)
	phases = scaled


func _dim(color: Color) -> Color:
	return Color(color.r * effect_brightness, color.g * effect_brightness, color.b * effect_brightness, color.a)


func _get_foxes() -> Array[ArenaFox]:
	var fox := target as ArenaFox
	if fox == null:
		return []
	var all: Array[ArenaFox] = fox.teammates.duplicate()
	all.append(fox)
	return all
