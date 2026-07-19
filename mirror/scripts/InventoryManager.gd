extends Node
## 背包管理器 - 物品添加/移除/装备/卸下（autoload）
## 通过 DialogueManager 的 action_triggered 信号自动接收物品

signal item_added(item_id: String, count: int)
signal item_removed(item_id: String, count: int)
signal equipment_changed(slot: String, item_id: String)
signal skill_word_added(word_id: String)

var _item_defs: Dictionary = {}
var _inventory: Dictionary = {}  # item_id -> count
var _equipped: Dictionary = {}   # slot -> item_id


func _ready() -> void:
	_load_data()
	DialogueManager.action_triggered.connect(_on_action_triggered)


## 加载物品数据
func _load_data() -> void:
	var file := FileAccess.open("res://data/items.json", FileAccess.READ)
	if file == null:
		push_error("[InventoryManager] 无法加载 items.json")
		return
	var json := JSON.new()
	var err := json.parse(file.get_as_text())
	if err != OK:
		push_error("[InventoryManager] items.json 解析失败: " + json.get_error_message())
		return
	_item_defs = json.data.get("items", {})
	print("[InventoryManager] 已加载物品: ", _item_defs.keys())


## 添加物品
func add_item(item_id: String, count: int = 1) -> void:
	if not _item_defs.has(item_id):
		push_error("[InventoryManager] 物品不存在: " + item_id)
		return
	var def: Dictionary = _item_defs[item_id]
	# 技能词特殊处理：直接加入词场
	if def.get("type") == "skill_word":
		var word_id: String = def.get("word_id", "")
		if word_id != "":
			WordField.add_word(word_id)
			skill_word_added.emit(word_id)
		item_added.emit(item_id, count)
		return
	# 可堆叠物品
	var current: int = _inventory.get(item_id, 0)
	var max_stack: int = def.get("max_stack", 1)
	current = min(current + count, max_stack)
	_inventory[item_id] = current
	item_added.emit(item_id, count)
	print("[InventoryManager] 获得物品: ", def.get("name", item_id), " x", count)


## 移除物品
func remove_item(item_id: String, count: int = 1) -> bool:
	var current: int = _inventory.get(item_id, 0)
	if current < count:
		return false
	current -= count
	if current <= 0:
		_inventory.erase(item_id)
	else:
		_inventory[item_id] = current
	item_removed.emit(item_id, count)
	return true


## 获取物品数量
func get_item_count(item_id: String) -> int:
	return _inventory.get(item_id, 0)


## 获取所有物品（供UI显示）
func get_all_items() -> Array:
	var result: Array = []
	for item_id in _inventory:
		var entry: Dictionary = {
			"id": item_id,
			"count": _inventory[item_id],
			"def": _item_defs.get(item_id, {}),
		}
		result.append(entry)
	return result


## 获取按类型分类的物品
func get_items_by_type(item_type: String) -> Array:
	var result: Array = []
	for item_id in _inventory:
		var def: Dictionary = _item_defs.get(item_id, {})
		if def.get("type") == item_type:
			result.append({
				"id": item_id,
				"count": _inventory[item_id],
				"def": def,
			})
	return result


## 装备物品
func equip_item(item_id: String) -> bool:
	if not _item_defs.has(item_id):
		return false
	var def: Dictionary = _item_defs[item_id]
	var slot: String = def.get("slot", "")
	if slot == "":
		return false
	# 卸下当前装备
	if _equipped.has(slot):
		unequip_slot(slot)
	_equipped[slot] = item_id
	equipment_changed.emit(slot, item_id)
	print("[InventoryManager] 装备: ", def.get("name", item_id), " -> 槽位 ", slot)
	return true


## 卸下槽位
func unequip_slot(slot: String) -> void:
	if _equipped.has(slot):
		var item_id: String = _equipped[slot]
		_equipped.erase(slot)
		equipment_changed.emit(slot, "")
		print("[InventoryManager] 卸下: ", item_id, " <- 槽位 ", slot)


## 获取已装备物品
func get_equipped() -> Dictionary:
	return _equipped.duplicate()


## 获取装备提供的属性加成
func get_equipment_stats() -> Dictionary:
	var stats: Dictionary = {}
	for slot in _equipped:
		var item_id: String = _equipped[slot]
		var def: Dictionary = _item_defs.get(item_id, {})
		var item_stats: Dictionary = def.get("stats", {})
		for stat_id in item_stats:
			stats[stat_id] = stats.get(stat_id, 0) + item_stats[stat_id]
	return stats


## 使用消耗品
func use_consumable(item_id: String) -> bool:
	if not _item_defs.has(item_id):
		return false
	var def: Dictionary = _item_defs[item_id]
	if def.get("type") != "consumable":
		return false
	# 执行效果
	var effect: Dictionary = def.get("effect", {})
	if effect.has("heal"):
		var player := GameManager.player_node
		if player and player.has_method("heal"):
			player.heal(effect["heal"])
	# 移除物品
	remove_item(item_id, 1)
	return true


## 对话动作触发
func _on_action_triggered(action: String) -> void:
	# give_item:xxx 或 give_item:xxx:数量
	if action.begins_with("give_item:"):
		var params: PackedStringArray = action.substr("give_item:".length()).split(":")
		var item_id: String = params[0]
		var count: int = 1
		if params.size() > 1:
			count = params[1].to_int()
		add_item(item_id, count)
		return
	# give_skill:xxx（技能词，转给 add_item 处理）
	if action.begins_with("give_skill:"):
		var skill_id: String = action.substr("give_skill:".length())
		add_item(skill_id, 1)
		return


## 存档：导出背包和装备
func get_save_data() -> Dictionary:
	return {
		"inventory": _inventory.duplicate(true),
		"equipped": _equipped.duplicate(true),
	}


## 读档：还原背包和装备
func load_save_data(d: Dictionary) -> void:
	_inventory = d.get("inventory", {}).duplicate(true)
	_equipped = d.get("equipped", {}).duplicate(true)
