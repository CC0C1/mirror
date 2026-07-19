extends Node
## 游戏管理器 - 管理游戏状态和胜负条件（autoload）

enum State { PREPARE, BATTLE, VICTORY, DEFEAT }

signal state_changed(new_state: State)
signal player_died()
signal enemy_died()

var current_state: State = State.PREPARE
var player_node: CharacterBody2D = null
var enemy_node: CharacterBody2D = null


## 切换游戏状态
func change_state(new_state: State) -> void:
	current_state = new_state
	state_changed.emit(new_state)
	match new_state:
		State.VICTORY:
			print("[GameManager] 玩家胜利")
		State.DEFEAT:
			print("[GameManager] 玩家失败")
			player_died.emit()
		State.BATTLE:
			print("[GameManager] 战斗开始")
		State.PREPARE:
			print("[GameManager] 进入配置阶段")


## 注册玩家节点
func register_player(node: CharacterBody2D) -> void:
	player_node = node


## 注册敌人节点
func register_enemy(node: CharacterBody2D) -> void:
	enemy_node = node


## 敌人被击杀
func on_enemy_killed() -> void:
	enemy_died.emit()
	change_state(State.VICTORY)


## 玩家被击杀
func on_player_killed() -> void:
	change_state(State.DEFEAT)


## 重启游戏
func restart() -> void:
	WordField.reset_field()
	current_state = State.PREPARE
	player_node = null
	enemy_node = null
	get_tree().reload_current_scene()
