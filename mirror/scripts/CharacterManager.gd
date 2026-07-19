extends Node
## 角色管理器 - 招募/切换/属性计算/好感度（autoload）
## 管理主角和所有AI角色的数据

signal character_recruited(char_id: String)
signal character_removed(char_id: String)
signal active_character_changed(char_id: String)
signal affinity_changed(char_id: String, level: int, exp: int)

const Companion = preload("res://characters/companion/alan/Companion.gd")

var _char_defs: Dictionary = {}
var _affinity_levels: Array = []
var _recruited: Dictionary = {}  # char_id -> 运行时数据
var _active_char_id: String = "player"
var _companion_nodes: Dictionary = {}  # char_id -> Companion节点


func _ready() -> void:
	_load_data()
	DialogueManager.action_triggered.connect(_on_action_triggered)
	# 初始化主角
	_recruit_internal("player")


## 加载角色数据
func _load_data() -> void:
	var file := FileAccess.open("res://data/characters.json", FileAccess.READ)
	if file == null:
		push_error("[CharacterManager] 无法加载 characters.json")
		return
	var json := JSON.new()
	var err := json.parse(file.get_as_text())
	if err != OK:
		push_error("[CharacterManager] characters.json 解析失败: " + json.get_error_message())
		return
	_char_defs = json.data.get("characters", {})
	_affinity_levels = json.data.get("affinity_levels", [])
	print("[CharacterManager] 已加载角色: ", _char_defs.keys())


## 内部招募
func _recruit_internal(char_id: String) -> void:
	if not _char_defs.has(char_id):
		return
	if _recruited.has(char_id):
		return
	var def: Dictionary = _char_defs[char_id]
	var runtime: Dictionary = {
		"id": char_id,
		"def": def,
		"current_hp": def.get("base_stats", {}).get("max_hp", 100),
		"equipment": {},
		"skills": [],
		"affinity_level": def.get("affinity", {}).get("level", 0),
		"affinity_exp": def.get("affinity", {}).get("exp", 0),
	}
	_recruited[char_id] = runtime


## 招募角色（外部调用）
func recruit(char_id: String) -> bool:
	if not _char_defs.has(char_id):
		return false
	if _recruited.has(char_id):
		return false
	_recruit_internal(char_id)
	# 非主角角色生成 Companion 节点
	if char_id != "player":
		_spawn_companion(char_id)
	character_recruited.emit(char_id)
	print("[CharacterManager] 角色加入: ", _char_defs[char_id].get("name", char_id))
	return true


## 生成伙伴节点
func _spawn_companion(char_id: String) -> void:
	if _companion_nodes.has(char_id):
		return
	var companion := Companion.new()
	companion.char_id = char_id
	# 在玩家附近生成
	var player := GameManager.player_node
	if player:
		companion.global_position = player.global_position + Vector2(-60, 0)
	var scene := get_tree().current_scene
	if scene:
		scene.add_child(companion)
	_companion_nodes[char_id] = companion


## 获取伙伴节点
func get_companion_node(char_id: String) -> Node:
	return _companion_nodes.get(char_id, null)


## 移除角色（牺牲/叛变）
func remove_character(char_id: String) -> void:
	if char_id == "player":
		return
	if not _recruited.has(char_id):
		return
	_recruited.erase(char_id)
	if _active_char_id == char_id:
		switch_to("player")
	character_removed.emit(char_id)
	print("[CharacterManager] 角色离队: ", char_id)


## 切换操控角色
func switch_to(char_id: String) -> void:
	if not _recruited.has(char_id):
		return
	if char_id == _active_char_id:
		return
	var old_id := _active_char_id
	_active_char_id = char_id
	# 执行实际节点切换
	_apply_control_state(old_id, false)
	_apply_control_state(char_id, true)
	# 更新 GameManager.player_node
	_update_player_node()
	active_character_changed.emit(char_id)
	print("[CharacterManager] 切换操控: ", _char_defs[char_id].get("name", char_id))


## 应用操控状态到节点
func _apply_control_state(char_id: String, controlled: bool) -> void:
	if char_id == "player":
		var player := GameManager.player_node
		if player and player.has_method("_update_control_indicator"):
			player.is_controlled = controlled
			player._update_control_indicator()
	else:
		var companion: Node = _companion_nodes.get(char_id, null)
		if companion and companion.has_method("set_controlled"):
			companion.set_controlled(controlled)


## 更新当前操控节点引用
func _update_player_node() -> void:
	if _active_char_id == "player":
		# player_node 保持原主角
		return
	# 非主角操控时，需要让其他系统知道当前操控的是同伴
	# 但 GameManager.player_node 是主角固定引用，这里不改它
	# 而是让 Companion 自己判断 is_controlled 来响应输入
	pass


## 切换到下一个可控角色
func switch_next() -> void:
	var ids: Array = _recruited.keys()
	if ids.size() <= 1:
		return
	var current_idx: int = ids.find(_active_char_id)
	var next_idx: int = (current_idx + 1) % ids.size()
	switch_to(ids[next_idx])


## 获取当前操控角色ID
func get_active_id() -> String:
	return _active_char_id


## 获取角色运行时数据
func get_character(char_id: String) -> Dictionary:
	return _recruited.get(char_id, {})


## 获取所有已招募角色
func get_all_recruited() -> Array:
	var result: Array = []
	for char_id in _recruited:
		result.append(_recruited[char_id])
	return result


## 计算角色最终属性（基础+装备+词场）
func get_final_stats(char_id: String) -> Dictionary:
	if not _recruited.has(char_id):
		return {}
	var runtime: Dictionary = _recruited[char_id]
	var def: Dictionary = runtime.def
	var stats: Dictionary = def.get("base_stats", {}).duplicate()
	# 装备加成
	var equipment: Dictionary = runtime.get("equipment", {})
	for slot in equipment:
		var item_id: String = equipment[slot]
		var item_def: Dictionary = InventoryManager._item_defs.get(item_id, {})
		var item_stats: Dictionary = item_def.get("stats", {})
		for stat_id in item_stats:
			stats[stat_id] = stats.get(stat_id, 0) + item_stats[stat_id]
	# 词场加成（仅主角共享词场，AI角色也共享）
	var word_stats: Dictionary = WordField.get_stats()
	for stat_id in word_stats:
		stats[stat_id] = stats.get(stat_id, 0) + word_stats[stat_id]
	return stats


## 增加好感度经验
func add_affinity_exp(char_id: String, amount: int) -> void:
	if not _recruited.has(char_id):
		return
	if char_id == "player":
		return
	var runtime: Dictionary = _recruited[char_id]
	runtime.affinity_exp += amount
	# 检查升级
	for i in range(_affinity_levels.size() - 1, -1, -1):
		var level_def: Dictionary = _affinity_levels[i]
		if runtime.affinity_exp >= level_def.get("exp_min", 0):
			if runtime.affinity_level < level_def.level:
				runtime.affinity_level = level_def.level
				print("[CharacterManager] ", _char_defs[char_id].get("name", char_id), " 好感度升级: Lv.", level_def.level, " ", level_def.get("title", ""))
			break
	affinity_changed.emit(char_id, runtime.affinity_level, runtime.affinity_exp)


## 获取好感度等级信息
func get_affinity_info(char_id: String) -> Dictionary:
	if not _recruited.has(char_id):
		return {}
	var runtime: Dictionary = _recruited[char_id]
	var level: int = runtime.affinity_level
	if level < 0 or level >= _affinity_levels.size():
		return {}
	return _affinity_levels[level]


## 对话动作触发
func _on_action_triggered(action: String) -> void:
	if action == "recruit_alan":
		recruit("alan")
		return
	if action.begins_with("affinity_up:"):
		var params: PackedStringArray = action.substr("affinity_up:".length()).split(":")
		if params.size() >= 2:
			var char_id: String = params[0]
			var amount: int = params[1].to_int()
			add_affinity_exp(char_id, amount)
		return


## 存档：导出已招募角色和好感度
func get_save_data() -> Dictionary:
	var recruited_data := {}
	for char_id in _recruited:
		var rt: Dictionary = _recruited[char_id]
		recruited_data[char_id] = {
			"current_hp": rt.get("current_hp", 100),
			"affinity_level": rt.get("affinity_level", 0),
			"affinity_exp": rt.get("affinity_exp", 0),
		}
	return {
		"recruited": recruited_data,
		"active_char_id": _active_char_id,
	}


## 读档：还原已招募角色和好感度
func load_save_data(d: Dictionary) -> void:
	_recruited.clear()
	_recruit_internal("player")
	var recruited_data: Dictionary = d.get("recruited", {})
	for char_id in recruited_data:
		var saved: Dictionary = recruited_data[char_id]
		if char_id == "player":
			if _recruited.has("player"):
				var rt: Dictionary = _recruited["player"]
				rt["current_hp"] = saved.get("current_hp", 100)
				rt["affinity_level"] = saved.get("affinity_level", 0)
				rt["affinity_exp"] = saved.get("affinity_exp", 0)
		else:
			recruit(char_id)
			if _recruited.has(char_id):
				var rt2: Dictionary = _recruited[char_id]
				rt2["current_hp"] = saved.get("current_hp", 100)
				rt2["affinity_level"] = saved.get("affinity_level", 0)
				rt2["affinity_exp"] = saved.get("affinity_exp", 0)
	_active_char_id = d.get("active_char_id", "player")
