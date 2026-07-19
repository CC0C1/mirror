extends Node
## 游戏进度管理器 - 追踪P0剧情进度状态（autoload）
## 各系统通过信号响应进度变化

signal progress_changed(key: String, value: bool)

var woke_up: bool = false
var died_once: bool = false
var got_quest: bool = false
var killed_monster: bool = false
var alan_recruited: bool = false


func _ready() -> void:
	DialogueManager.dialogue_ended.connect(_on_dialogue_ended)
	DialogueManager.action_triggered.connect(_on_action_triggered)


func set_progress(key: String, value: bool = true) -> void:
	if get(key) == value:
		return
	set(key, value)
	progress_changed.emit(key, value)
	print("[GameProgress] 进度更新: ", key, " = ", value)


func get_progress(key: String) -> bool:
	return get(key)


## 对话动作触发进度
func _on_action_triggered(action: String) -> void:
	match action:
		"give_item:shard":
			set_progress("woke_up")
		"start_quest:revenge_blade":
			set_progress("got_quest")
		"recruit_alan":
			set_progress("alan_recruited")


## 对话结束触发进度
func _on_dialogue_ended(dialogue_id: String) -> void:
	match dialogue_id:
		"revive":
			set_progress("died_once")


## 怪物击杀
func on_monster_killed() -> void:
	set_progress("killed_monster")


## 存档：导出所有剧情标志
func get_save_data() -> Dictionary:
	return {
		"woke_up": woke_up,
		"died_once": died_once,
		"got_quest": got_quest,
		"killed_monster": killed_monster,
		"alan_recruited": alan_recruited,
	}


## 读档：还原剧情标志
func load_save_data(d: Dictionary) -> void:
	woke_up = d.get("woke_up", false)
	died_once = d.get("died_once", false)
	got_quest = d.get("got_quest", false)
	killed_monster = d.get("killed_monster", false)
	alan_recruited = d.get("alan_recruited", false)
