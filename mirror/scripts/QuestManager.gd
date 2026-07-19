extends Node
## 任务管理器 - 加载任务数据、接受/追踪/完成任务（autoload）
## 通过 DialogueManager 的 action_triggered 信号自动接受任务

signal quest_accepted(quest_id: String)
signal quest_progress_updated(quest_id: String, objective_id: String, current: int, target: int)
signal quest_completed(quest_id: String)

var _quests: Dictionary = {}
var _active_quests: Dictionary = {}
var _completed_quests: Array = []


func _ready() -> void:
	_load_data()
	# 对接对话系统的动作信号
	DialogueManager.action_triggered.connect(_on_action_triggered)


## 加载任务数据
func _load_data() -> void:
	var file := FileAccess.open("res://data/quests.json", FileAccess.READ)
	if file == null:
		push_error("[QuestManager] 无法加载 quests.json")
		return
	var json := JSON.new()
	var err := json.parse(file.get_as_text())
	if err != OK:
		push_error("[QuestManager] quests.json 解析失败: " + json.get_error_message())
		return
	_quests = json.data.get("quests", {})
	print("[QuestManager] 已加载任务: ", _quests.keys())


## 接受任务
func accept_quest(quest_id: String) -> void:
	if not _quests.has(quest_id):
		push_error("[QuestManager] 任务不存在: " + quest_id)
		return
	if _active_quests.has(quest_id):
		return
	if _completed_quests.has(quest_id):
		return
	# 深拷贝任务数据（避免修改原始数据）
	var quest: Dictionary = _quests[quest_id].duplicate(true)
	_active_quests[quest_id] = quest
	quest_accepted.emit(quest_id)
	print("[QuestManager] 任务接受: ", quest_id, " - ", quest.get("title", ""))


## 推进任务目标
func progress_objective(quest_id: String, objective_id: String, amount: int = 1) -> void:
	if not _active_quests.has(quest_id):
		return
	var quest: Dictionary = _active_quests[quest_id]
	var objectives: Array = quest.get("objectives", [])
	for obj in objectives:
		if obj.get("id") == objective_id:
			obj["current"] = min(obj.get("current", 0) + amount, obj.get("target", 1))
			quest_progress_updated.emit(quest_id, objective_id, obj["current"], obj["target"])
			_check_completion(quest_id)
			return


## 按 objective_id 推进所有匹配的活跃任务（触发点不需要知道 quest_id）
func progress_by_objective_id(objective_id: String, amount: int = 1) -> void:
	for quest_id in _active_quests:
		var quest: Dictionary = _active_quests[quest_id]
		var objectives: Array = quest.get("objectives", [])
		for obj in objectives:
			if obj.get("id") == objective_id:
				obj["current"] = min(obj.get("current", 0) + amount, obj.get("target", 1))
				quest_progress_updated.emit(quest_id, objective_id, obj["current"], obj["target"])
				_check_completion(quest_id)


## 检查任务是否完成
func _check_completion(quest_id: String) -> void:
	if not _active_quests.has(quest_id):
		return
	var quest: Dictionary = _active_quests[quest_id]
	var objectives: Array = quest.get("objectives", [])
	var all_done: bool = true
	for obj in objectives:
		if obj.get("current", 0) < obj.get("target", 1):
			all_done = false
			break
	if all_done:
		_complete_quest(quest_id)


## 完成任务
func _complete_quest(quest_id: String) -> void:
	if not _active_quests.has(quest_id):
		return
	var quest: Dictionary = _active_quests[quest_id]
	var rewards: Array = quest.get("rewards", [])
	# 触发奖励动作
	for reward in rewards:
		DialogueManager.action_triggered.emit(reward)
	# 移到已完成列表
	_active_quests.erase(quest_id)
	_completed_quests.append(quest_id)
	quest_completed.emit(quest_id)
	print("[QuestManager] 任务完成: ", quest_id)
	# 自动接受下一个任务
	var next: String = quest.get("next_quest", "")
	if next != "":
		accept_quest(next)


## 获取所有活跃任务（供UI显示）
func get_active_quests() -> Array:
	var result: Array = []
	for quest_id in _active_quests:
		result.append(_active_quests[quest_id])
	return result


## 获取任务状态
func get_quest_state(quest_id: String) -> String:
	if _active_quests.has(quest_id):
		return "active"
	if _completed_quests.has(quest_id):
		return "completed"
	if _quests.has(quest_id):
		return "available"
	return "unknown"


## 对话动作触发
func _on_action_triggered(action: String) -> void:
	# start_quest:xxx 格式
	if action.begins_with("start_quest:"):
		var quest_id: String = action.substr("start_quest:".length())
		accept_quest(quest_id)
		return
	# kill_monster 等战斗动作由战斗系统触发，这里不处理


## 存档：导出活跃任务和已完成任务
func get_save_data() -> Dictionary:
	return {
		"active_quests": _active_quests.duplicate(true),
		"completed_quests": _completed_quests.duplicate(),
	}


## 读档：还原任务状态
func load_save_data(d: Dictionary) -> void:
	_active_quests = d.get("active_quests", {}).duplicate(true)
	_completed_quests = d.get("completed_quests", []).duplicate()
