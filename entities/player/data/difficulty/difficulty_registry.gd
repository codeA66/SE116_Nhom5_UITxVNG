class_name DifficultyRegistry
extends Resource
## Danh sách mọi độ khó, theo thứ tự hiện trên menu. GameState giữ một bản; menu và ô hồ sơ hỏi qua GameState.

@export var difficulties: Array[DifficultyData] = []
## Độ khó cho hồ sơ chưa chọn (save cũ) hoặc id không còn tồn tại
@export var default_id: StringName = &"easy"


## Không thấy id thì trả độ khó mặc định: save sửa tay / bản game cũ hơn vẫn chơi được
func find(difficulty_id: StringName) -> DifficultyData:
	var fallback: DifficultyData = null
	for difficulty: DifficultyData in difficulties:
		if difficulty == null:
			continue
		if difficulty.id == difficulty_id:
			return difficulty
		if difficulty.id == default_id:
			fallback = difficulty
	return fallback


## Các chế độ hiện trên màn chọn (bỏ chế độ khoá), giữ thứ tự khai báo
func get_selectable() -> Array[DifficultyData]:
	var result: Array[DifficultyData] = []
	for difficulty: DifficultyData in difficulties:
		if difficulty != null and not difficulty.locked:
			result.append(difficulty)
	return result
