extends Area2D
class_name DoorTrigger
## 门入口切换触发器 - 原地渐变模式
## 玩家站在门标识处按W/S，室内外元素组渐变切换（零加载）

@export var target_group_path: NodePath = ""
@export var current_group_path: NodePath = ""
@export var prompt_text: String = "[W] 外出探索"
@export var direction: String = "up"
@export var fade_duration: float = 0.5

var _player_in_range: bool = false
var _prompt_label: Label
var _marker: ColorRect  # 出入口标识色块
var _prev_key: bool = false
var _transitioning: bool = false


func _ready() -> void:
	add_to_group("door_triggers")
	# 出入口标识（小圆点，默认隐藏，玩家靠近时才显示）
	_marker = ColorRect.new()
	_marker.offset_left = -8.0
	_marker.offset_top = -8.0
	_marker.offset_right = 8.0
	_marker.offset_bottom = 8.0
	_marker.color = Color(0.4, 0.9, 1.0, 0.8)
	_marker.z_index = 10
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.visible = false
	add_child(_marker)
	# 提示标签（在标识正上方居中）
	_prompt_label = Label.new()
	_prompt_label.text = prompt_text
	_prompt_label.position = Vector2(-50, -40)
	_prompt_label.size = Vector2(100, 20)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 14)
	_prompt_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	_prompt_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_prompt_label.add_theme_constant_override("outline_size", 4)
	_prompt_label.z_index = 11
	_prompt_label.visible = false
	add_child(_prompt_label)
	collision_layer = 64
	collision_mask = 1
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _process(_delta: float) -> void:
	# 持续检测按键（不依赖body_entered，避免切换后卡住）
	if not _player_in_range or _transitioning:
		_prev_key = _is_key_pressed()
		return
	if DialogueManager.is_active():
		return
	var pressed: bool = _is_key_pressed()
	if pressed and not _prev_key:
		_do_transition()
	_prev_key = pressed


func _is_key_pressed() -> bool:
	if direction == "up":
		return Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)
	else:
		return Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") or body.name == "Player":
		_player_in_range = true
		_prompt_label.visible = true
		_marker.visible = true


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player") or body.name == "Player":
		_player_in_range = false
		_prompt_label.visible = false
		_marker.visible = false


## 执行渐变切换
func _do_transition() -> void:
	var target_group := get_node_or_null(target_group_path) as CanvasItem
	var current_group := get_node_or_null(current_group_path) as CanvasItem
	if target_group == null or current_group == null:
		return
	if not is_instance_valid(target_group) or not is_instance_valid(current_group):
		return
	_transitioning = true
	_prompt_label.visible = false
	target_group.visible = true
	target_group.modulate.a = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(current_group, "modulate:a", 0.0, fade_duration)
	tw.tween_property(target_group, "modulate:a", 1.0, fade_duration)
	# 用弱引用避免访问已释放对象
	var cur_ref: WeakRef = weakref(current_group)
	tw.chain().tween_callback(func():
		var cur: CanvasItem = cur_ref.get_ref() as CanvasItem
		if cur and is_instance_valid(cur):
			cur.visible = false
		_transitioning = false)
	# 同步切换相机zoom（室内/室外）
	var player := GameManager.player_node
	if player and is_instance_valid(player) and player.has_method("set_target_zoom"):
		if target_group.name == "IndoorGroup":
			player.set_target_zoom(GameConstants.ZOOM_INDOOR)
		else:
			player.set_target_zoom(GameConstants.ZOOM_OUTDOOR)
	# 切换门触发器激活状态
	_toggle_door_states()
	# 离开村舍时推进任务目标
	if target_group.name == "OutdoorGroup":
		QuestManager.progress_by_objective_id("leave_house", 1)
		QuestManager.progress_by_objective_id("explore_ruins", 1)
	# 回到村舍时自动存档
	if target_group.name == "IndoorGroup":
		SaveManager.save_game()


## 切换门触发器激活状态 + 重新检测玩家是否在新触发器范围内
func _toggle_door_states() -> void:
	var doors := get_tree().get_nodes_in_group("door_triggers")
	for door in doors:
		if door is DoorTrigger and is_instance_valid(door):
			var new_state: bool = not door.monitoring
			door.monitoring = new_state
			door._player_in_range = false
			if door._prompt_label and is_instance_valid(door._prompt_label):
				door._prompt_label.visible = false
	# 延迟一帧后重新检测当前玩家位置（让monitoring生效）
	await get_tree().process_frame
	_recheck_player_presence()


## 重新检测玩家是否在任意激活的门触发器范围内
func _recheck_player_presence() -> void:
	var player := GameManager.player_node
	if player == null or not is_instance_valid(player):
		return
	var doors := get_tree().get_nodes_in_group("door_triggers")
	for door in doors:
		if door is DoorTrigger and is_instance_valid(door) and door.monitoring:
			var dist: float = door.global_position.distance_to(player.global_position)
			if dist < 60.0:
				door._player_in_range = true
				if door._prompt_label and is_instance_valid(door._prompt_label):
					door._prompt_label.visible = true
				if door._marker and is_instance_valid(door._marker):
					door._marker.visible = true
			else:
				if door._marker and is_instance_valid(door._marker):
					door._marker.visible = false
