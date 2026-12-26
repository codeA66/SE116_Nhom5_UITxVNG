class_name MainFoxInput
extends KeyboardFoxInput
## Bộ phím của game chính cho một người một máy: WASD, chuột trái / E theo kỹ năng của cáo, Shift lướt, Space ghì dây.
## Dùng lại Input Map có sẵn: đổi phím ở game chính thì ở đây đổi theo.

## State kỹ năng của cáo -> phím kỹ năng tương ứng trong game chính
@export var skill_actions: Dictionary[StringName, StringName] = {&"Strike": &"attack", &"Gust": &"skill"}
## Tắt = cáo của người ở máy kia: không nghe phím, chỉ mượn tên phím để hiện gợi ý trên đầu cáo
@export var listens: bool = true

var fox: TwoFox:
	set = _set_fox


func _ready() -> void:
	_left = &"move_left"
	_right = &"move_right"
	_up = &"move_forward"
	_down = &"move_back"
	_actions = {
		Command.BRACE: &"fox1_brace",
		Command.SKILL: skill_actions.get(fox.skill_state, &"attack"),
		Command.ROLL: &"dash",
	}


func get_move() -> Vector2:
	return super() if listens else Vector2.ZERO


func is_held(button: Command) -> bool:
	return listens and super(button)


## Chém và hất gió theo chuột như game chính
func get_aim_direction() -> Vector3:
	# Chạy headless không có chuột thật: vị trí chuột vô nghĩa
	if not listens or DisplayServer.get_name() == "headless":
		return Vector3.ZERO
	var viewport := fox.get_viewport()
	var camera := viewport.get_camera_3d()
	if camera == null:
		return Vector3.ZERO
	var cursor := viewport.get_mouse_position()
	var ground := Plane(Vector3.UP, fox.global_position.y)
	var hit: Variant = ground.intersects_ray(camera.project_ray_origin(cursor), camera.project_ray_normal(cursor))
	if hit == null:
		return Vector3.ZERO
	var offset := (hit as Vector3) - fox.global_position
	offset.y = 0.0
	return offset.normalized() if offset.length() > 0.05 else Vector3.ZERO


func get_key_label(button: Command) -> String:
	for event: InputEvent in InputMap.action_get_events(_actions[button]):
		var mouse := event as InputEventMouseButton
		if mouse and mouse.button_index == MOUSE_BUTTON_LEFT:
			return tr("Chuột trái")
	return super(button)


## Đổi sang con khác thì nút kỹ năng đổi theo con đó
func _set_fox(value: TwoFox) -> void:
	fox = value
	if is_node_ready():
		_actions[Command.SKILL] = skill_actions.get(fox.skill_state, &"attack")


func _is_just_pressed(button: Command) -> bool:
	return listens and super(button)
