extends Node
## 对话管理器 - 加载对话数据、控制播放流程（autoload）
## 暂停场景树实现对话期间禁止游戏输入

signal dialogue_started(id: String)
signal dialogue_ended(id: String)
signal node_changed(node: Dictionary)
signal action_triggered(action: String)

var _dialogues: Dictionary = {}
var _current_id: String = ""
var _current_nodes: Array = []
var _current_index: int = 0
var _is_active: bool = false

## 回忆存档：记录已完成的对话节点（跳过对话的代价机制基础）
var _seen_nodes: Dictionary = {}

const DialogueUI = preload("res://scripts/DialogueUI.gd")
var _ui: DialogueUI = null


func _ready() -> void:
	_load_data()


## 加载对话数据
func _load_data() -> void:
	var file := FileAccess.open("res://data/dialogues.json", FileAccess.READ)
	if file == null:
		push_error("[DialogueManager] 无法加载 dialogues.json")
		return
	var json := JSON.new()
	var err := json.parse(file.get_as_text())
	if err != OK:
		push_error("[DialogueManager] dialogues.json 解析失败: " + json.get_error_message())
		return
	_dialogues = json.data.get("dialogues", {})
	print("[DialogueManager] 已加载对话: ", _dialogues.keys())


## 注册UI节点
func register_ui(ui: Node) -> void:
	_ui = ui


## 是否对话中
func is_active() -> bool:
	return _is_active


## 开始对话
func start_dialogue(id: String) -> void:
	if not _dialogues.has(id):
		push_error("[DialogueManager] 对话不存在: " + id)
		return
	if _is_active:
		return
	_current_id = id
	_current_nodes = _dialogues[id].get("nodes", [])
	_current_index = 0
	_is_active = true
	get_tree().paused = true
	dialogue_started.emit(id)
	_show_current_node()


## 推进对话（空格/点击触发）
func advance() -> void:
	if not _is_active:
		return
	var node: Dictionary = _current_nodes[_current_index]
	# 选项节点不响应 advance
	if node.has("type") and node.type == "choice":
		return
	# 标记已读
	_mark_seen(_current_id, _current_index)
	# 执行动作
	if node.has("actions"):
		for action in node.actions:
			action_triggered.emit(action)
	# 前进
	var next: int = node.get("next", -1)
	if next < 0:
		end_dialogue()
	else:
		_current_index = next
		_show_current_node()


## 选择选项
func choose(index: int) -> void:
	if not _is_active:
		return
	var node: Dictionary = _current_nodes[_current_index]
	if not node.has("type") or node.type != "choice":
		return
	var options: Array = node.get("options", [])
	if index < 0 or index >= options.size():
		return
	_mark_seen(_current_id, _current_index)
	var next: int = options[index].get("next", -1)
	if next < 0:
		end_dialogue()
	else:
		_current_index = next
		_show_current_node()


## 结束对话
func end_dialogue() -> void:
	var finished_id := _current_id
	_is_active = false
	_current_id = ""
	_current_nodes = []
	_current_index = 0
	get_tree().paused = false
	dialogue_ended.emit(finished_id)
	if _ui:
		_ui._set_visible(false)


## 显示当前节点
func _show_current_node() -> void:
	if _current_index < 0 or _current_index >= _current_nodes.size():
		end_dialogue()
		return
	var node: Dictionary = _current_nodes[_current_index]
	node_changed.emit(node)
	if _ui:
		_ui.show_node(node)
	# 标记节点已读
	_mark_seen(_current_id, _current_index)


## 标记节点已读（回忆存档基础）
func _mark_seen(dialogue_id: String, node_index: int) -> void:
	if not _seen_nodes.has(dialogue_id):
		_seen_nodes[dialogue_id] = []
	if not _seen_nodes[dialogue_id].has(node_index):
		_seen_nodes[dialogue_id].append(node_index)


## 检查对话是否已完整阅读
func is_dialogue_seen(dialogue_id: String) -> bool:
	return _seen_nodes.has(dialogue_id)


## 获取已读节点列表（回忆存档用）
func get_seen_nodes(dialogue_id: String) -> Array:
	return _seen_nodes.get(dialogue_id, [])
