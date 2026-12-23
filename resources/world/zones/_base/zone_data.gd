class_name ZoneData
extends AreaData
## Một khu lớn của đảo (Gió, Lửa, Băng, Sét). Cổng ở khu trung tâm, dấu nguyên tố trên cửa đền
## và điều kiện "đã phá khu" đều đọc từ đây: thêm khu mới = thêm .tres, không sửa code.
## Tên, dòng phụ (chữ giới thiệu khu vực) kế thừa từ AreaData.

## Màu nguyên tố của khu (cổng, dấu trên cửa đền)
@export var color: Color = Color.WHITE
## Scene của khu; để trống = khu chưa làm, cổng luôn đóng
@export_file("*.tscn") var scene_path: String = ""
## Tên điểm xuất hiện trong khu đích khi đi qua cổng
@export var arrival_id: StringName = &"start"
## Cờ trong GameState bật khi phá đảo khu này
@export var cleared_flag: StringName
## Kiểu hình màn năng lượng ở cổng hub (GateVeilStyle); để trống = màn mặc định theo màu khu
@export var gate_style: Resource
## Tranh khu trên ô hồ sơ của menu chính. Chỉ lưu đường dẫn để không giữ ảnh lớn trong bộ nhớ lúc chơi; trống = nền trơn
@export_file("*.webp", "*.png") var menu_art_path: String = ""
## Scene khác cũng thuộc khu này (tier sau, đấu trường riêng...): menu hồ sơ, màn tải nhận ra là khu này
@export var extra_scene_paths: PackedStringArray = PackedStringArray()  # Không dùng []: bản export release làm mất giá trị đã lưu
## Scene cũ của khu đã tách / đổi chỗ: save còn lưu checkpoint ở scene cũ thì chuyển sang scene mới (ZoneRedirect)
@export var legacy_redirects: Array[ZoneRedirect] = []
## Vũ khí tặng khi vào khu lần đầu (ZoneRoot cấp sau khi màn sáng): cầm luôn, hiện banner "Nhận được", chết không mất
@export var arrival_weapons: Array[WeaponData] = []


## Gói web của khu còn đang tải cũng tính là có: cổng mở sẵn, bước vào thì chờ tải
func has_scene() -> bool:
	return SceneManager.zone_exists(scene_path)


## Scene này thuộc khu (scene chính hoặc một scene phụ)
func owns_scene(path: String) -> bool:
	return not path.is_empty() and (path == scene_path or extra_scene_paths.has(path))


## Scene đang chứa checkpoint của save: scene cũ thì trả scene mới theo legacy_redirects, không thì trả "" (không phải của khu)
func resolve_legacy_scene(path: String, spawn_id: StringName) -> String:
	var fallback := ""
	for redirect: ZoneRedirect in legacy_redirects:
		if redirect == null or redirect.from_scene != path:
			continue
		if redirect.spawn_ids.has(String(spawn_id)):
			return redirect.to_scene
		if redirect.spawn_ids.is_empty():
			fallback = redirect.to_scene
	return fallback


func is_cleared() -> bool:
	return not cleared_flag.is_empty() and GameState.has_flag(cleared_flag)


## Như is_cleared nhưng đọc một tiến trình bất kỳ (ô hồ sơ trên menu chưa nạp vào GameState)
func is_cleared_in(progress: PlayerProgress) -> bool:
	return progress != null and not cleared_flag.is_empty() and progress.flags.has(cleared_flag)
