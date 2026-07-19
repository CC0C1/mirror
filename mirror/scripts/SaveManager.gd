extends Node
## 存档管理器 - 收集/还原各autoload状态（autoload）
## 只持久化autoload状态，场景内节点在场景切换时自然重建

const SAVE_PATH: String = "user://save_slot1.json"


## 保存游戏
func save_game() -> bool:
	var data := {
		"version": 1,
		"timestamp": int(Time.get_unix_time_from_system()),
		"word_field": WordField.get_save_data(),
		"inventory": InventoryManager.get_save_data(),
		"characters": CharacterManager.get_save_data(),
		"quests": QuestManager.get_save_data(),
		"progress": GameProgress.get_save_data(),
		"player": _get_player_data(),
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("[SaveManager] 无法写入存档: " + SAVE_PATH)
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	print("[SaveManager] 存档已保存")
	return true


## 加载游戏
func load_game() -> bool:
	if not has_save():
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("[SaveManager] 无法读取存档")
		return false
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		push_error("[SaveManager] 存档解析失败: " + json.get_error_message())
		return false
	file.close()
	var data: Dictionary = json.data
	WordField.load_save_data(data.get("word_field", {}))
	InventoryManager.load_save_data(data.get("inventory", {}))
	CharacterManager.load_save_data(data.get("characters", {}))
	QuestManager.load_save_data(data.get("quests", {}))
	GameProgress.load_save_data(data.get("progress", {}))
	print("[SaveManager] 存档已加载")
	return true


## 是否存在存档
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


## 删除存档
func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(SAVE_PATH)


## 收集玩家状态（场景内节点，非autoload）
func _get_player_data() -> Dictionary:
	var player := GameManager.player_node
	if player == null or not is_instance_valid(player):
		return {}
	return {
		"hp": player.current_hp,
		"max_hp": player.max_hp,
	}
